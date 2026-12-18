# frozen_string_literal: true

module GistAPI
  module Resources
    class Forms < Base
      def list(**params)
        list_at("/forms", params, "forms")
      end

      def find(id)
        http_get("/forms", { "form_id" => require_id!(id) }, envelope: "form")
      end

      def submissions(id, **params)
        list_at(path("forms", require_id!(id), "submissions"), params, "form_subscriptions")
      end

      def subscribe(id, attrs = nil, **kwargs)
        target = path("forms", require_id!(id), "subscribe")
        http_post(target, attributes(attrs, kwargs))
      end
    end
  end
end
