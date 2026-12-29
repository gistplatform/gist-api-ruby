# frozen_string_literal: true

module GistAPI
  module Resources
    class IdeaIssues < Base
      def list(idea_id)
        http_get(issues_path(idea_id), expect: "issues")
      end

      def search(idea_id, attrs = nil, **kwargs)
        http_post("#{issues_path(idea_id)}/search", attributes(attrs, kwargs), expect: "issues")
      end

      def create(idea_id, attrs = nil, **kwargs)
        http_post(issues_path(idea_id), attributes(attrs, kwargs), expect: "issues")
      end

      private

      def issues_path(idea_id)
        path("ideas", require_id!(idea_id, "idea_id"), "issues")
      end
    end
  end
end
