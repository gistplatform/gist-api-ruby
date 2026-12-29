# frozen_string_literal: true

module GistAPI
  module Resources
    class Insights < Base
      def list(**params)
        list_at("/insights", params, "insights")
      end

      def find(id)
        http_get(path("insights", require_id!(id)), envelope: "insight")
      end

      def create(attrs = nil, **kwargs)
        http_post("/insights", attributes(attrs, kwargs), envelope: "insight")
      end

      def update(id, attrs = nil, **kwargs)
        http_patch(path("insights", require_id!(id)), attributes(attrs, kwargs), envelope: "insight")
      end

      def extract(attrs = nil, **kwargs)
        http_post("/insights/extractions", attributes(attrs, kwargs), envelope: "extraction")
      rescue JSON::GeneratorError
        raise ArgumentError, "attributes contain text that cannot be encoded as UTF-8", cause: nil
      end

      def extraction(request_id)
        http_get(
          path("insights", "extractions", require_id!(request_id, "request_id")),
          envelope: "extraction"
        )
      end
    end
  end
end
