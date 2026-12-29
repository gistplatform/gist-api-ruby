# frozen_string_literal: true

module GistAPI
  module Resources
    class Ideas < Base
      def list(**params)
        list_at("/ideas", params, "ideas")
      end

      def find(id)
        http_get(path("ideas", require_id!(id)), envelope: "idea")
      end

      def create(attrs = nil, **kwargs)
        http_post("/ideas", attributes(attrs, kwargs), envelope: "idea")
      end

      def update(id, attrs = nil, **kwargs)
        http_patch(path("ideas", require_id!(id)), attributes(attrs, kwargs), envelope: "idea")
      end

      def status_preview(id, attrs = nil, **kwargs)
        http_post(
          path("ideas", require_id!(id), "status_preview"),
          attributes(attrs, kwargs),
          envelope: "preview"
        )
      end

      def change_status(id, attrs = nil, **kwargs)
        http_post(
          path("ideas", require_id!(id), "change_status"),
          attributes(attrs, kwargs),
          envelope: "idea"
        )
      end
    end
  end
end
