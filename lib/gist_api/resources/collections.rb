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

      def contents(collection_id, **params)
        list_at(contents_path(collection_id), params, "items")
      end

      def update_contents(collection_id, attrs = nil, **kwargs)
        http_patch(contents_path(collection_id), attributes(attrs, kwargs), expect: "success")
      end

      private

      def contents_path(collection_id)
        path("collections", require_id!(collection_id, "collection_id"), "contents")
      end
    end
  end
end
