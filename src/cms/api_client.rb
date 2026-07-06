require "json"
require "net/http"
require "uri"
require "cgi"

module Cms
  module ApiClient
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

    DEFAULT_PORT = 3016

    def self.base_url
      (ENV["API_BASE_URL"] || "http://localhost:#{DEFAULT_PORT}").sub(%r{/+\z}, "")
    end

    def self.plural_of(entity)
      raise "Unknown entity for plural lookup: #{entity}" unless PLURALS.key?(entity)
      PLURALS[entity]
    end

    def self.request(path)
      uri = URI(base_url + path)
      req = Net::HTTP::Get.new(uri)
      req["Accept"] = "application/json"
      res = Net::HTTP.start(uri.hostname, uri.port, open_timeout: 10, read_timeout: 10) { |http| http.request(req) }
      raw = res.body
      parsed = nil
      if raw && !raw.empty?
        begin
          parsed = JSON.parse(raw)
        rescue JSON::ParserError
          parsed = nil
        end
      end
      { "status" => res.code.to_i, "body" => parsed, "etag" => res["ETag"] }
    rescue StandardError => e
      { "status" => 0, "body" => { "message" => "ApiClient request failed: #{e}" }, "etag" => nil }
    end

    def self.list(entity, query = nil)
      cleaned = (query || {}).reject { |_, v| v.nil? || v == "" }
      qs = cleaned.map { |k, v| "#{CGI.escape(k.to_s)}=#{CGI.escape(v.to_s)}" }.join("&")
      path = "/" + plural_of(entity) + (qs.empty? ? "" : "?" + qs)
      request(path)
    end

    def self.get(entity, id)
      request("/" + plural_of(entity) + "/" + CGI.escape(id))
    end
  end
end
