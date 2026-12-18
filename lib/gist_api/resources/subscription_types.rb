# frozen_string_literal: true

module GistAPI
  module Resources
    class SubscriptionTypes < Base
      def list
        list_at("/subscription_types", nil, "subscription_types")
      end

      def find(id)
        http_get(path("subscription_types", require_id!(id)), envelope: "subscription_type")
      end

      def subscribe(id, attrs = nil, **kwargs)
        target = path("subscription_types", require_id!(id))
        http_post(target, attributes(attrs, kwargs).merge("subscribed_status" => true))
      end

      def unsubscribe(id, attrs = nil, **kwargs)
        target = path("subscription_types", require_id!(id))
        http_post(target, attributes(attrs, kwargs).merge("subscribed_status" => false))
      end
    end
  end
end
