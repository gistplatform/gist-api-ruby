# frozen_string_literal: true

module GistAPI
  module Resources
    class NewsCenters < Base
      def list
        list_at("/news_centers", nil, "news_centers")
      end

      def find(id)
        http_get(path("news_centers", require_id!(id)), envelope: "news_center")
      end
    end
  end
end
