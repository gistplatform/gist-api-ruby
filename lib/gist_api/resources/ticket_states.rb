# frozen_string_literal: true

module GistAPI
  module Resources
    class TicketStates < Base
      def list
        list_at("/ticket_states", nil, "ticket_states")
      end
    end
  end
end
