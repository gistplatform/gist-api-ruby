# frozen_string_literal: true

module GistAPI
  module Resources
    class ArticleRedirects < Base
      def list(**params)
        list_at("/article_redirects", params, "redirects")
      end

      def find(id)
        http_get(path("article_redirects", require_id!(id)), envelope: "redirect")
      end

      def create(attrs = nil, **kwargs)
        http_post("/article_redirects", attributes(attrs, kwargs), envelope: "redirect")
      end

      def update(id, attrs = nil, **kwargs)
        http_patch(path("article_redirects", require_id!(id)), attributes(attrs, kwargs), envelope: "redirect")
      end

      def delete(id)
        http_delete(path("article_redirects", require_id!(id)), expect: "deleted")
      end
    end
  end
end
