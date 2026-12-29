# frozen_string_literal: true

module GistAPI
  module Resources
    class NewsItems < Base
      def list(news_center_id, **params)
        list_at(news_items_path(news_center_id), params, "news_items")
      end

      def find(news_center_id, id)
        http_get(news_item_path(news_center_id, id), envelope: "news_item")
      end

      def create(news_center_id, attrs = nil, **kwargs)
        http_post(news_items_path(news_center_id), attributes(attrs, kwargs), envelope: "news_item")
      end

      def update(news_center_id, id, attrs = nil, **kwargs)
        http_patch(news_item_path(news_center_id, id), attributes(attrs, kwargs), envelope: "news_item")
      end

      def delete(news_center_id, id)
        http_delete(news_item_path(news_center_id, id), expect: "message")
      end

      def shipping_preview(news_center_id, attrs = nil, **kwargs)
        url = "#{news_items_path(news_center_id)}/shipping_preview"
        body = attributes(attrs, kwargs)
        raise ArgumentError, "shipping_review is not accepted" if body.key?("shipping_review")

        http_post(url, body, envelope: "preview")
      end

      private

      def news_items_path(news_center_id)
        path("news_centers", require_id!(news_center_id, "news_center_id"), "news_items")
      end

      def news_item_path(news_center_id, id)
        path("news_centers", require_id!(news_center_id, "news_center_id"), "news_items", require_id!(id))
      end
    end
  end
end
