# frozen_string_literal: true

module GistAPI
  module Resources
    class Tickets < Base
      def list(**params)
        list_at("/tickets", params, "tickets")
      end

      def search(filter_query = nil, **params)
        body = { "filter_query" => filter_query.nil? ? [] : filter_query }
        body = JSON.parse(JSON.generate(body))
        response = @transport.request(
          :post, "/tickets/search", query: params, body: body, expect: "tickets"
        )
        GistAPI::List.new(@transport, response, "tickets", method: :post, request_body: body)
      end

      def find(id)
        http_get(path("tickets", require_id!(id)), envelope: "ticket")
      end
    end
  end
end
