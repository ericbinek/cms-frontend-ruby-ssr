require "json"

module Cms
  module Layout
    ENTITIES = ["BlogPosting", "Person", "Organization", "WebPage", "ImageObject", "VideoObject", "AudioObject", "CategoryCode", "CategoryCodeSet", "DefinedTerm", "DefinedTermSet", "Comment", "WebSite", "SiteNavigationElement"].freeze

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

    DISPLAY_KEYS = {
      "BlogPosting" => ["headline", "alternativeHeadline"],
      "Person" => ["name", "givenName", "familyName"],
      "Organization" => ["name", "legalName"],
      "WebPage" => ["headline"],
      "ImageObject" => ["name", "caption", "contentUrl"],
      "VideoObject" => ["name", "caption", "contentUrl"],
      "AudioObject" => ["name", "contentUrl"],
      "CategoryCode" => ["name", "codeValue"],
      "CategoryCodeSet" => ["name"],
      "DefinedTerm" => ["name", "termCode"],
      "DefinedTermSet" => ["name"],
      "Comment" => ["text"],
      "WebSite" => ["name"],
      "SiteNavigationElement" => ["name"],
    }.freeze

    HTML_ESCAPE = { "&" => "&amp;", "<" => "&lt;", ">" => "&gt;", '"' => "&quot;", "'" => "&#39;" }.freeze

    def self.plural_of(entity)
      PLURALS[entity] || (entity.downcase + "s")
    end

    def self.escape_html(value)
      return "" if value.nil? || value == ""
      value.to_s.gsub(/[&<>"']/) { |c| HTML_ESCAPE[c] }
    end

    def self.layout(title: "CMS", body: "", current_entity: nil, flash: nil)
      nav = ENTITIES.map do |e|
        current = e == current_entity ? %( aria-current="page") : ""
        %(<li><a href="/#{PLURALS[e]}"#{current}>#{escape_html(e)}</a></li>)
      end.join
      flash_el = flash ? %(<p role="status">#{escape_html(flash)}</p>) : ""
      %(<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>#{escape_html(title)} — CMS</title>
<link rel="stylesheet" href="/style.css">
</head>
<body>
<header>
<nav aria-label="Primary">
<ul>#{nav}</ul>
</nav>
</header>
<main>
<h1>#{escape_html(title)}</h1>
#{flash_el}
#{body}
</main>
</body>
</html>
)
    end

    def self.display_name(item, entity)
      return "" if item.nil? || item.empty?
      keys = DISPLAY_KEYS[entity] || ["name", "headline"]
      keys.each do |k|
        v = item[k]
        return v if v.is_a?(String) && !v.empty?
      end
      item["id"] || ""
    end

    def self.error_page(status, message)
      {
        "status" => status,
        "html" => layout(title: status == 404 ? "Not Found" : "Error",
                         body: %(<p role="alert">#{escape_html(message)}</p>)),
      }
    end

    # Only http(s), mailto and site-relative values may become clickable links. A
    # stored "javascript:" or "data:" URL is rendered as inert escaped text, so a
    # bad value in the data store cannot turn into stored XSS when a user clicks.
    def self.safe_href?(value)
      return false unless value.is_a?(String)
      v = value.strip.downcase
      v.start_with?("http://", "https://", "mailto:", "/")
    end

    def self.format_scalar(value, use)
      if use == "URL"
        return escape_html(value) unless safe_href?(value)
        v = escape_html(value)
        return %(<a href="#{v}" rel="noopener noreferrer">#{v}</a>)
      end
      if ["DateTime", "Date", "Time"].include?(use)
        v = escape_html(value)
        return %(<time datetime="#{v}">#{v}</time>)
      end
      return (value ? "Yes" : "No") if use == "Boolean"
      escape_html(value.to_s)
    end

    def self.format_value(value, prop)
      return "<em>—</em>" if value.nil? || value == ""
      if value.is_a?(Array)
        return "<em>—</em>" if value.empty?
        single = prop.merge("cardinality" => "one")
        items = value.map { |v| %(<li>#{format_value(v, single)}</li>) }.join
        return %(<ul>#{items}</ul>)
      end
      case prop["kind"]
      when "Ref"
        target = prop["targets"][0]
        plural = PLURALS[target] || (target.downcase + "s")
        return %(<a href="/#{plural}/#{escape_html(value)}">#{escape_html(target)}: #{escape_html(value)}</a>)
      when "Embed"
        if prop["use"] == "Language" && value.is_a?(Hash)
          code = value["alternateName"] || value["name"] || ""
          return %(<span lang="#{escape_html(code)}">#{escape_html(code)}</span>)
        end
        return %(<code>#{escape_html(JSON.generate(value))}</code>)
      when "Enum"
        return escape_html(value.to_s)
      end
      format_scalar(value, prop["use"])
    end
  end
end
