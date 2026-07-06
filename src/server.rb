require "socket"

require_relative "cms/layout"
require_relative "cms/api_client"
require_relative "cms/views/blog_posting/list_view"
require_relative "cms/views/blog_posting/detail_view"
require_relative "cms/views/person/list_view"
require_relative "cms/views/person/detail_view"
require_relative "cms/views/organization/list_view"
require_relative "cms/views/organization/detail_view"
require_relative "cms/views/web_page/list_view"
require_relative "cms/views/web_page/detail_view"
require_relative "cms/views/image_object/list_view"
require_relative "cms/views/image_object/detail_view"
require_relative "cms/views/video_object/list_view"
require_relative "cms/views/video_object/detail_view"
require_relative "cms/views/audio_object/list_view"
require_relative "cms/views/audio_object/detail_view"
require_relative "cms/views/category_code/list_view"
require_relative "cms/views/category_code/detail_view"
require_relative "cms/views/category_code_set/list_view"
require_relative "cms/views/category_code_set/detail_view"
require_relative "cms/views/defined_term/list_view"
require_relative "cms/views/defined_term/detail_view"
require_relative "cms/views/defined_term_set/list_view"
require_relative "cms/views/defined_term_set/detail_view"
require_relative "cms/views/comment/list_view"
require_relative "cms/views/comment/detail_view"
require_relative "cms/views/web_site/list_view"
require_relative "cms/views/web_site/detail_view"
require_relative "cms/views/site_navigation_element/list_view"
require_relative "cms/views/site_navigation_element/detail_view"

module Cms
  module Frontend
    UUID_PATTERN = %r{\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z}i
    PUBLIC_DIR = File.expand_path("../public", __dir__)

    ENTITY_ROUTES = [
      { "entity" => "BlogPosting", "plural" => "blog-postings", "list" => Cms::Views::BlogPosting::ListView, "detail" => Cms::Views::BlogPosting::DetailView },
      { "entity" => "Person", "plural" => "persons", "list" => Cms::Views::Person::ListView, "detail" => Cms::Views::Person::DetailView },
      { "entity" => "Organization", "plural" => "organizations", "list" => Cms::Views::Organization::ListView, "detail" => Cms::Views::Organization::DetailView },
      { "entity" => "WebPage", "plural" => "web-pages", "list" => Cms::Views::WebPage::ListView, "detail" => Cms::Views::WebPage::DetailView },
      { "entity" => "ImageObject", "plural" => "image-objects", "list" => Cms::Views::ImageObject::ListView, "detail" => Cms::Views::ImageObject::DetailView },
      { "entity" => "VideoObject", "plural" => "video-objects", "list" => Cms::Views::VideoObject::ListView, "detail" => Cms::Views::VideoObject::DetailView },
      { "entity" => "AudioObject", "plural" => "audio-objects", "list" => Cms::Views::AudioObject::ListView, "detail" => Cms::Views::AudioObject::DetailView },
      { "entity" => "CategoryCode", "plural" => "category-codes", "list" => Cms::Views::CategoryCode::ListView, "detail" => Cms::Views::CategoryCode::DetailView },
      { "entity" => "CategoryCodeSet", "plural" => "category-code-sets", "list" => Cms::Views::CategoryCodeSet::ListView, "detail" => Cms::Views::CategoryCodeSet::DetailView },
      { "entity" => "DefinedTerm", "plural" => "defined-terms", "list" => Cms::Views::DefinedTerm::ListView, "detail" => Cms::Views::DefinedTerm::DetailView },
      { "entity" => "DefinedTermSet", "plural" => "defined-term-sets", "list" => Cms::Views::DefinedTermSet::ListView, "detail" => Cms::Views::DefinedTermSet::DetailView },
      { "entity" => "Comment", "plural" => "comments", "list" => Cms::Views::Comment::ListView, "detail" => Cms::Views::Comment::DetailView },
      { "entity" => "WebSite", "plural" => "web-sites", "list" => Cms::Views::WebSite::ListView, "detail" => Cms::Views::WebSite::DetailView },
      { "entity" => "SiteNavigationElement", "plural" => "site-navigation-elements", "list" => Cms::Views::SiteNavigationElement::ListView, "detail" => Cms::Views::SiteNavigationElement::DetailView },
    ].freeze

    STATIC_TYPES = {
      ".css" => "text/css; charset=utf-8",
      ".js" => "application/javascript; charset=utf-8",
      ".svg" => "image/svg+xml",
      ".png" => "image/png",
      ".ico" => "image/x-icon",
    }.freeze

    STATUS_TEXT = { 200 => "OK", 400 => "Bad Request", 404 => "Not Found", 500 => "Internal Server Error" }.freeze

    def self.index_page
      items = ENTITY_ROUTES.map { |r| %(<li><a href="/#{r["plural"]}">#{Cms::Layout.escape_html(r["entity"])}</a></li>) }.join
      Cms::Layout.layout(title: "CMS", body: %(<p>Schema.org-aligned CMS frontend.</p><ul>#{items}</ul>))
    end

    def self.html_response(status, html)
      headers = {
        "Content-Type" => "text/html; charset=utf-8",
        "Content-Length" => html.bytesize.to_s,
        "Cache-Control" => "no-store",
        "X-Content-Type-Options" => "nosniff",
        "X-Frame-Options" => "DENY",
        "Referrer-Policy" => "no-referrer",
      }
      [status, headers, html]
    end

    def self.not_found
      html_response(404, Cms::Layout.layout(title: "Not Found", body: %(<p role="alert">Page not found.</p>)))
    end

    def self.send_static(rel_path)
      full = File.expand_path(rel_path, PUBLIC_DIR)
      return not_found unless full.start_with?(PUBLIC_DIR + File::SEPARATOR) && File.file?(full)
      ctype = STATIC_TYPES[File.extname(full).downcase] || "application/octet-stream"
      body = File.binread(full)
      [200, { "Content-Type" => ctype, "Content-Length" => body.bytesize.to_s, "Cache-Control" => "public, max-age=300" }, body]
    end

    def self.match_entity_route(path)
      ENTITY_ROUTES.each do |r|
        base = "/" + r["plural"]
        return [r, "list", nil] if path == base
        if path.start_with?(base + "/")
          rest = path[(base.length + 1)..-1]
          next if rest.include?("/")
          return [r, "detail", rest]
        end
      end
      nil
    end

    def self.route(method, path, full_target)
      return not_found unless method == "GET" || method == "HEAD"
      if path == "/health"
        body = %({"status":"ok"})
        return [200, { "Content-Type" => "application/json", "Content-Length" => body.bytesize.to_s }, body]
      end
      return send_static("style.css") if path.start_with?("/style.css")
      return html_response(200, index_page) if path == "/"

      match = match_entity_route(path)
      return not_found if match.nil?
      route_def, kind, item_id = match
      if kind == "list"
        resp = route_def["list"].render({ "url" => full_target })
        return html_response(resp["status"] || 200, resp["html"])
      end
      unless UUID_PATTERN.match?(item_id)
        return html_response(400, Cms::Layout.layout(title: "Invalid ID", body: %(<p role="alert">ID must be a valid UUID.</p>)))
      end
      resp = route_def["detail"].render({ "id" => item_id })
      html_response(resp["status"] || 200, resp["html"])
    end

    def self.write_response(socket, status, headers, body)
      reason = STATUS_TEXT[status] || "OK"
      lines = ["HTTP/1.1 #{status} #{reason}"]
      headers.each { |k, v| lines << "#{k}: #{v}" }
      lines << "Connection: close"
      data = (lines.join("\r\n") + "\r\n\r\n").b
      data << body.b if body
      socket.write(data)
    end

    def self.handle_connection(socket)
      socket.binmode
      request_line = socket.gets("\r\n")
      return if request_line.nil?
      request_line = request_line.chomp
      return if request_line.empty?
      parts = request_line.split(" ")
      return if parts.length < 2
      method = parts[0]
      target = parts[1]

      content_length = 0
      loop do
        line = socket.gets("\r\n")
        break if line.nil?
        line = line.chomp
        break if line.empty?
        content_length = line.split(":", 2)[1].to_s.strip.to_i if line.downcase.start_with?("content-length:")
      end
      socket.read(content_length) if content_length > 0

      mark = target.index("?")
      path = mark ? target[0...mark] : target
      begin
        status, headers, body = route(method, path, target)
      rescue StandardError => e
        warn "[#{method} #{path}] #{e.class}: #{e.message}"
        status, headers, body = html_response(500, Cms::Layout.layout(title: "Error", body: %(<p role="alert">Internal server error.</p>)))
      end
      write_response(socket, status, headers, body)
    rescue Errno::EPIPE, Errno::ECONNRESET, IOError
      nil
    ensure
      begin
        socket.close
      rescue StandardError
        nil
      end
    end

    def self.main
      port = (ENV["PORT"] || "4016").to_i
      host = ENV["HOST"] || "0.0.0.0"
      server = TCPServer.new(host, port)
      warn "CMS frontend running at http://#{host}:#{port}"
      begin
        loop do
          client = server.accept
          Thread.new(client) { |sock| handle_connection(sock) }
        end
      rescue Interrupt
        nil
      ensure
        server.close
        warn "Server closed."
      end
    end
  end
end

Cms::Frontend.main if $PROGRAM_NAME == __FILE__
