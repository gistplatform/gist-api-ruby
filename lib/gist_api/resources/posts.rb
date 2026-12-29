# frozen_string_literal: true

module GistAPI
  module Resources
    class Posts < Base
      def list(**params)
        list_at("/posts", params, "posts")
      end

      def find(id)
        http_get(path("posts", require_id!(id)), envelope: "post")
      end

      def create(attrs = nil, **kwargs)
        http_post("/posts", attributes(attrs, kwargs), envelope: "post")
      end

      def update(id, attrs = nil, **kwargs)
        http_patch(path("posts", require_id!(id)), attributes(attrs, kwargs), envelope: "post")
      end

      def preview(id, attrs = nil, **kwargs)
        http_post(
          path("posts", require_id!(id), "preview"),
          attributes(attrs, kwargs),
          envelope: "preview"
        )
      end

      def publish(id, attrs = nil, **kwargs)
        http_post(
          path("posts", require_id!(id), "publish"),
          attributes(attrs, kwargs),
          envelope: "post"
        )
      end

      def unpublish(id, attrs = nil, **kwargs)
        http_post(
          path("posts", require_id!(id), "unpublish"),
          attributes(attrs, kwargs),
          envelope: "post"
        )
      end

      def status_preview(id, attrs = nil, **kwargs)
        http_post(
          path("posts", require_id!(id), "status_preview"),
          attributes(attrs, kwargs),
          envelope: "preview"
        )
      end

      def change_status(id, attrs = nil, **kwargs)
        http_post(
          path("posts", require_id!(id), "change_status"),
          attributes(attrs, kwargs),
          envelope: "post"
        )
      end
    end
  end
end
