# frozen_string_literal: true

module GistAPI
  module Resources
    class TicketTypes < Base
      def list(**params)
        list_at("/ticket_types", params, "ticket_types")
      end

      def find(id, **params)
        http_get(path("ticket_types", require_id!(id)), params, envelope: "ticket_type")
      end
    end
  end
end
