require_relative "../../api_client"
require_relative "../../layout"

module Cms
  module Views
    module Organization
      module DetailView
        ENTITY = "Organization"
        BASE = "/organizations"
        PROPERTIES = [
        { "name" => "name", "kind" => "InlineScalar", "use" => "Text", "cardinality" => "one", "required" => true },
        { "name" => "legalName", "kind" => "InlineScalar", "use" => "Text", "cardinality" => "one", "required" => false },
        { "name" => "description", "kind" => "InlineScalar", "use" => "Text", "cardinality" => "one", "required" => false },
        { "name" => "url", "kind" => "InlineScalar", "use" => "URL", "cardinality" => "one", "required" => false },
        { "name" => "email", "kind" => "InlineScalar", "use" => "Text", "cardinality" => "one", "required" => false },
        { "name" => "telephone", "kind" => "InlineScalar", "use" => "Text", "cardinality" => "one", "required" => false },
        { "name" => "logo", "kind" => "Ref", "targets" => ["ImageObject"], "cardinality" => "one", "required" => false },
        { "name" => "foundingDate", "kind" => "InlineScalar", "use" => "Date", "cardinality" => "one", "required" => false },
        { "name" => "sameAs", "kind" => "InlineScalar", "use" => "URL", "cardinality" => "many", "required" => false },
        { "name" => "parentOrganization", "kind" => "Ref", "targets" => ["Organization"], "cardinality" => "one", "required" => false },
      ].freeze

        def self.render(opts)
          item_id = opts["id"]
          r = Cms::ApiClient.get(ENTITY, item_id)
          return Cms::Layout.error_page(404, ENTITY + " not found.") if r["status"] == 404
          unless r["status"] == 200
            msg = r["body"].is_a?(Hash) ? (r["body"]["message"] || "Failed to load.") : "Failed to load."
            return Cms::Layout.error_page(r["status"], msg)
          end
          item = r["body"]
          rows = PROPERTIES.map do |p|
            %(<dt>#{Cms::Layout.escape_html(p["name"])}</dt><dd>#{Cms::Layout.format_value(item[p["name"]], p)}</dd>)
          end.join
          created = Cms::Layout.escape_html(item["dateCreated"])
          modified = Cms::Layout.escape_html(item["dateModified"])
          meta = %(<dt>id</dt><dd><code>#{Cms::Layout.escape_html(item["id"])}</code></dd><dt>dateCreated</dt><dd><time datetime="#{created}">#{created}</time></dd><dt>dateModified</dt><dd><time datetime="#{modified}">#{modified}</time></dd>)
          body = %(<article>
<dl>#{rows}#{meta}</dl>
<p><a href="#{BASE}">Back to list</a></p>
</article>)
          { "status" => 200, "html" => Cms::Layout.layout(title: Cms::Layout.display_name(item, ENTITY), current_entity: ENTITY, body: body) }
        end
      end
    end
  end
end
