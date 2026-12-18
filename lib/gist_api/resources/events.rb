# frozen_string_literal: true

module GistAPI
  module Resources
    class Events < Base
      def list(**params)
        list_at("/events", params, "events")
      end

      def track(attrs = nil, **kwargs)
        http_post("/events", attributes(attrs, kwargs), envelope: "event")
      end
    end
  end
end
