# frozen_string_literal: true

module GistAPI
  module Resources
    class Roadmap < Base
      def list(**params)
        list_at("/roadmap", params, "roadmap")
      end

      def find(post_id)
        http_get(path("roadmap", require_id!(post_id, "post_id")), envelope: "post")
      end
    end
  end
end
