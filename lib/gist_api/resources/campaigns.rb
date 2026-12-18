# frozen_string_literal: true

module GistAPI
  module Resources
    class Campaigns < Base
      def list(**params)
        list_at("/campaigns", params, "campaigns")
      end

      def find(id)
        http_get(path("campaigns", require_id!(id)), envelope: "campaign")
      end

      def subscribe(id, attrs = nil, **kwargs)
        campaign_id = require_id!(id)
        http_post("/campaigns", attributes(attrs, kwargs).merge("id" => campaign_id))
      end

      def unsubscribe(id, attrs = nil, **kwargs)
        campaign_id = require_id!(id)
        body = attributes(attrs, kwargs).merge("id" => campaign_id, "unsubscribed" => true)
        http_post("/campaigns", body)
      end
    end
  end
end
