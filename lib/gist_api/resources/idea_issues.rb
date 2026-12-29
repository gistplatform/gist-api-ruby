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

      def update(idea_id, issue_id, attrs = nil, **kwargs)
        http_patch(issue_path(idea_id, issue_id), attributes(attrs, kwargs), expect: "issues")
      end

      def refresh(idea_id, issue_id)
        http_post("#{issue_path(idea_id, issue_id)}/refresh", nil, expect: "issues")
      end

      def status_event(idea_id, issue_id, attrs = nil, **kwargs)
        http_post(
          "#{issue_path(idea_id, issue_id)}/status",
          attributes(attrs, kwargs),
          expect: "accepted"
        )
      end

      def unlink(idea_id, issue_id, attrs = nil, **kwargs)
        http_delete(issue_path(idea_id, issue_id), body: attributes(attrs, kwargs), expect: "issues")
      end

      private

      def issues_path(idea_id)
        path("ideas", require_id!(idea_id, "idea_id"), "issues")
      end

      def issue_path(idea_id, issue_id)
        path(
          "ideas",
          require_id!(idea_id, "idea_id"),
          "issues",
          require_id!(issue_id, "issue_id")
        )
      end
    end
  end
end
