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
    end
  end
end
