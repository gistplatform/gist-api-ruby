# frozen_string_literal: true

module GistAPI
  module Resources
    class Articles < Base
      def list(**params)
        list_at("/articles", params, "articles")
      end

      def find(id)
        http_get(path("articles", require_id!(id)), envelope: "article")
      end

      def create(attrs = nil, **kwargs)
        http_post("/articles", attributes(attrs, kwargs), envelope: "article")
      end

      def update(id, attrs = nil, **kwargs)
        http_patch(path("articles", require_id!(id)), attributes(attrs, kwargs), envelope: "article")
      end

      def delete(id)
        http_delete(path("articles", require_id!(id)), expect: "message")
      end

      def search(**params)
        list_at("/articles/search", params, "articles")
      end

      def settings
        http_get("/articles/settings", envelope: "knowledgebase_setting")
      end
    end
  end
end
