require "minitest/autorun"
require "json"
require "net/http"
require "uri"
require "socket"
require "tmpdir"
require "fileutils"
require "rbconfig"

# Shared frontend test harness. Spawns a mock API plus the frontend server against
# it, seeds entities through the mock, then drives the frontend over HTTP.
module FT
  SRC = File.expand_path("../src", __dir__)
  SERVER_PATH = File.join(SRC, "server.rb")
  MOCK_PATH = File.expand_path("mock_api.rb", __dir__)

  PLURALS = {
    "BlogPosting" => "blog-postings",
    "Person" => "persons",
    "Organization" => "organizations",
    "WebPage" => "web-pages",
    "ImageObject" => "image-objects",
    "VideoObject" => "video-objects",
    "AudioObject" => "audio-objects",
    "CategoryCode" => "category-codes",
    "CategoryCodeSet" => "category-code-sets",
    "DefinedTerm" => "defined-terms",
    "DefinedTermSet" => "defined-term-sets",
    "Comment" => "comments",
    "WebSite" => "web-sites",
    "SiteNavigationElement" => "site-navigation-elements",
  }.freeze

  SAMPLES = {
    "BlogPosting" => {
      "headline" => "sample",
      "articleBody" => "sample",
      "author" => { "__ref" => "Person" },
    },
    "Person" => {
      "name" => "sample",
    },
    "Organization" => {
      "name" => "sample",
    },
    "WebPage" => {
      "headline" => "sample",
    },
    "ImageObject" => {
      "contentUrl" => "https://example.com/x",
    },
    "VideoObject" => {
      "contentUrl" => "https://example.com/x",
    },
    "AudioObject" => {
      "contentUrl" => "https://example.com/x",
    },
    "CategoryCode" => {
      "name" => "sample",
      "codeValue" => "sample",
      "inCodeSet" => { "__ref" => "CategoryCodeSet" },
    },
    "CategoryCodeSet" => {
      "name" => "sample",
    },
    "DefinedTerm" => {
      "name" => "sample",
      "termCode" => "sample",
      "inDefinedTermSet" => { "__ref" => "DefinedTermSet" },
    },
    "DefinedTermSet" => {
      "name" => "sample",
    },
    "Comment" => {
      "text" => "sample",
      "author" => { "__ref" => "Person" },
      "about" => { "__ref" => "BlogPosting" },
    },
    "WebSite" => {
      "name" => "sample",
      "url" => "https://example.com/x",
    },
    "SiteNavigationElement" => {
      "name" => "sample",
      "url" => "https://example.com/x",
    },
  }.freeze

  ENTITIES = ["BlogPosting", "Person", "Organization", "WebPage", "ImageObject", "VideoObject", "AudioObject", "CategoryCode", "CategoryCodeSet", "DefinedTerm", "DefinedTermSet", "Comment", "WebSite", "SiteNavigationElement"].freeze

  @seeded = {}
  @stack = nil

  def self.free_port
    s = TCPServer.new("127.0.0.1", 0)
    port = s.addr[1]
    s.close
    port
  end

  def self.wait_for_health(base_url, timeout = 10)
    deadline = Time.now + timeout
    while Time.now < deadline
      begin
        res = Net::HTTP.get_response(URI(base_url + "/health"))
        return true if res.code.to_i == 200
      rescue StandardError
        nil
      end
      sleep 0.05
    end
    false
  end

  class Stack
    attr_reader :api_base_url, :frontend_base_url

    def initialize
      mock_port = FT.free_port
      front_port = FT.free_port
      @mock_data_dir = Dir.mktmpdir("cms-mock-rb-")
      @mock_pid = Process.spawn({ "PORT" => mock_port.to_s, "MOCK_DATA_DIR" => @mock_data_dir },
                                RbConfig.ruby, FT::MOCK_PATH, out: File::NULL, err: File::NULL)
      @api_base_url = "http://127.0.0.1:#{mock_port}"
      raise "Mock API did not become healthy" unless FT.wait_for_health(@api_base_url)
      @front_pid = Process.spawn({ "PORT" => front_port.to_s, "API_BASE_URL" => @api_base_url },
                                 RbConfig.ruby, FT::SERVER_PATH, out: File::NULL, err: File::NULL)
      @frontend_base_url = "http://127.0.0.1:#{front_port}"
      raise "Frontend did not become healthy" unless FT.wait_for_health(@frontend_base_url)
    end

    def stop
      [@front_pid, @mock_pid].each do |pid|
        next unless pid
        begin
          Process.kill("TERM", pid)
          Process.wait(pid)
        rescue StandardError
          nil
        end
      end
      FileUtils.remove_entry(@mock_data_dir, true) if @mock_data_dir
    end
  end

  def self.get_stack
    if @stack.nil?
      @stack = Stack.new
      stack = @stack
      Minitest.after_run { stack.stop }
    end
    @stack
  end

  def self.reset_seed_cache
    @seeded = {}
  end

  def self.post_json(url, payload)
    uri = URI(url)
    req = Net::HTTP::Post.new(uri)
    req["Content-Type"] = "application/json"
    req.body = JSON.generate(payload)
    res = Net::HTTP.start(uri.hostname, uri.port, open_timeout: 10, read_timeout: 10) { |http| http.request(req) }
    [res.code.to_i, res.body]
  end

  def self.resolve_refs(stack, sample)
    resolved = {}
    sample.each do |key, value|
      if value.is_a?(Array)
        resolved[key] = value.map { |v| v.is_a?(Hash) && v.key?("__ref") ? ensure_entity(stack, v["__ref"]) : v }
      elsif value.is_a?(Hash) && value.key?("__ref")
        resolved[key] = ensure_entity(stack, value["__ref"])
      else
        resolved[key] = value
      end
    end
    resolved
  end

  def self.ensure_entity(stack, entity)
    return @seeded[entity] if @seeded.key?(entity)
    sample = resolve_refs(stack, SAMPLES[entity])
    code, body = post_json(stack.api_base_url + "/" + PLURALS[entity], sample)
    raise "ensure_entity(#{entity}) failed: #{code} #{body}" unless code == 201
    @seeded[entity] = JSON.parse(body)["id"]
  end

  # Seed one fresh entity with chosen field overrides, bypassing the seed cache.
  # Used to plant a hostile field value and check how the frontend renders it back.
  def self.seed_with(stack, entity, overrides)
    sample = resolve_refs(stack, SAMPLES[entity])
    sample.merge!(overrides)
    code, body = post_json(stack.api_base_url + "/" + PLURALS[entity], sample)
    raise "seed_with(#{entity}) failed: #{code} #{body}" unless code == 201
    JSON.parse(body)["id"]
  end

  def self.frontend_get(stack, path)
    uri = URI(stack.frontend_base_url + path)
    req = Net::HTTP::Get.new(uri)
    res = Net::HTTP.start(uri.hostname, uri.port, open_timeout: 10, read_timeout: 10) { |http| http.request(req) }
    headers = {}
    res.each_header { |k, v| headers[k.downcase] = v }
    { "status" => res.code.to_i, "headers" => headers, "body" => res.body || "" }
  end
end
