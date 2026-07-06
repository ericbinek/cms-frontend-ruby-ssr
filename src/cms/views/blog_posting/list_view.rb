require "uri"
require "cgi"

require_relative "../../api_client"
require_relative "../../layout"

module Cms
  module Views
    module BlogPosting
      module ListView
        ENTITY = "BlogPosting"
        BASE = "/blog-postings"
        PROPERTIES = [
        { "name" => "headline", "kind" => "InlineScalar", "use" => "Text", "cardinality" => "one", "required" => true },
        { "name" => "alternativeHeadline", "kind" => "InlineScalar", "use" => "Text", "cardinality" => "one", "required" => false },
        { "name" => "description", "kind" => "InlineScalar", "use" => "Text", "cardinality" => "one", "required" => false },
        { "name" => "articleBody", "kind" => "InlineScalar", "use" => "Text", "cardinality" => "one", "required" => true },
        { "name" => "author", "kind" => "Ref", "targets" => ["Person"], "cardinality" => "one", "required" => true },
        { "name" => "publisher", "kind" => "Ref", "targets" => ["Organization"], "cardinality" => "one", "required" => false },
        { "name" => "image", "kind" => "Ref", "targets" => ["ImageObject"], "cardinality" => "many", "required" => false },
        { "name" => "video", "kind" => "Ref", "targets" => ["VideoObject"], "cardinality" => "many", "required" => false },
        { "name" => "audio", "kind" => "Ref", "targets" => ["AudioObject"], "cardinality" => "many", "required" => false },
        { "name" => "keywords", "kind" => "Ref", "targets" => ["DefinedTerm"], "cardinality" => "many", "required" => false },
        { "name" => "about", "kind" => "Ref", "targets" => ["CategoryCode"], "cardinality" => "many", "required" => false },
        { "name" => "datePublished", "kind" => "InlineScalar", "use" => "DateTime", "cardinality" => "one", "required" => false },
        { "name" => "dateModified", "kind" => "InlineScalar", "use" => "DateTime", "cardinality" => "one", "required" => false },
        { "name" => "dateCreated", "kind" => "InlineScalar", "use" => "DateTime", "cardinality" => "one", "required" => false },
        { "name" => "url", "kind" => "InlineScalar", "use" => "URL", "cardinality" => "one", "required" => false },
        { "name" => "inLanguage", "kind" => "Embed", "use" => "Language", "cardinality" => "one", "required" => false },
        { "name" => "isAccessibleForFree", "kind" => "InlineScalar", "use" => "Boolean", "cardinality" => "one", "required" => false },
        { "name" => "wordCount", "kind" => "InlineScalar", "use" => "Integer", "cardinality" => "one", "required" => false },
        { "name" => "creativeWorkStatus", "kind" => "Enum", "values" => ["Draft", "Pending", "Published", "Archived"], "cardinality" => "one", "required" => false },
      ].freeze
        EXTRA_COLS = ["datePublished"].freeze

        def self.page_int(raw, default, minimum)
          value = Integer(raw, 10)
          value >= minimum ? value : minimum
        rescue ArgumentError, TypeError
          default
        end

        def self.page_href(parsed, next_offset)
          params = {}
          parsed.each { |k, v| params[k] = v.dup }
          params["offset"] = [next_offset.to_s]
          qs = params.map { |k, vs| vs.map { |v| "#{CGI.escape(k)}=#{CGI.escape(v)}" }.join("&") }.join("&")
          "#{BASE}?#{qs}"
        end

        def self.render(opts)
          url = opts["url"] || BASE
          parsed = CGI.parse(URI(url).query || "")
          query = {}
          ["limit", "offset", "sort", "order"].each do |k|
            query[k] = parsed[k][0] if parsed.key?(k) && !parsed[k].empty?
          end
          r = Cms::ApiClient.list(ENTITY, query)
          unless r["status"] == 200
            msg = r["body"].is_a?(Hash) ? (r["body"]["message"] || "unknown error") : "unknown error"
            return {
              "status" => r["status"],
              "html" => Cms::Layout.layout(title: ENTITY + "s", current_entity: ENTITY,
                                           body: %(<p role="alert">Failed to load: #{Cms::Layout.escape_html(msg)}</p>)),
            }
          end
          headers = (["Name", "Created"] + EXTRA_COLS).map { |h| %(<th scope="col">#{Cms::Layout.escape_html(h)}</th>) }.join
          prop_by_name = {}
          PROPERTIES.each { |p| prop_by_name[p["name"]] = p }
          rows = r["body"]["items"].map do |item|
            extras = EXTRA_COLS.map do |c|
              cell = prop_by_name.key?(c) ? Cms::Layout.format_value(item[c], prop_by_name[c]) : Cms::Layout.escape_html(item[c].to_s)
              %(<td>#{cell}</td>)
            end.join
            name_cell = Cms::Layout.escape_html(Cms::Layout.display_name(item, ENTITY))
            created = Cms::Layout.escape_html(item["dateCreated"])
            %(<tr>
<td><a href="#{BASE}/#{Cms::Layout.escape_html(item["id"])}">#{name_cell}</a></td>
<td><time datetime="#{created}">#{created}</time></td>
#{extras}
</tr>)
          end
          if rows.empty?
            cols = 2 + EXTRA_COLS.length
            body_rows = %(<tr><td colspan="#{cols}"><em>No items.</em></td></tr>)
          else
            body_rows = rows.join
          end
          limit = page_int(parsed.key?("limit") ? parsed["limit"][0] : "20", 20, 1)
          offset = page_int(parsed.key?("offset") ? parsed["offset"][0] : "0", 0, 0)
          prev_link = ""
          if offset > 0
            prev_link = %(<a href="#{Cms::Layout.escape_html(page_href(parsed, [0, offset - limit].max))}" rel="prev">Previous</a>)
          end
          next_link = ""
          if offset + limit < r["body"]["total"]
            next_link = %(<a href="#{Cms::Layout.escape_html(page_href(parsed, offset + limit))}" rel="next">Next</a>)
          end
          pagination = ""
          pagination = %(<nav aria-label="Pagination">#{prev_link}#{next_link}</nav>) unless prev_link.empty? && next_link.empty?
          body = %(<p>Showing #{r["body"]["items"].length} of #{r["body"]["total"]}.</p>
<table>
<caption>#{Cms::Layout.escape_html(ENTITY)} list</caption>
<thead><tr>#{headers}</tr></thead>
<tbody>#{body_rows}</tbody>
</table>
#{pagination})
          { "status" => 200, "html" => Cms::Layout.layout(title: ENTITY + "s", current_entity: ENTITY, body: body) }
        end
      end
    end
  end
end
