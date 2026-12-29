# frozen_string_literal: true

module GistAPI
  module Resources
    class Tickets < Base
      def list(**params)
        list_at("/tickets", params, "tickets")
      end

      def find(id)
        http_get(path("tickets", require_id!(id)), envelope: "ticket")
      end
    end
  end
end
