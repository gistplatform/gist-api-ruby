# frozen_string_literal: true

module GistAPI
  module Resources
    class Collections < Base
      def list(**params)
        list_at("/collections", params, "collections")
      end

      def find(id)
        http_get(path("collections", require_id!(id)), envelope: "collection")
      end

      def create(attrs = nil, **kwargs)
        http_post("/collections", attributes(attrs, kwargs), envelope: "collection")
      end

      def update(id, attrs = nil, **kwargs)
        http_patch(path("collections", require_id!(id)), attributes(attrs, kwargs), envelope: "collection")
      end

      def delete(id)
        http_delete(path("collections", require_id!(id)), expect: "message")
      end
    end
  end
end
