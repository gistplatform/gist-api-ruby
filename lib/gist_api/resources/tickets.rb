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

      def create(attrs = nil, **kwargs)
        http_post("/tickets", attributes(attrs, kwargs), envelope: "ticket")
      end

      def update(id, attrs = nil, **kwargs)
        http_patch(path("tickets", require_id!(id)), attributes(attrs, kwargs), envelope: "ticket")
      end

      def messages(ticket_id, **params)
        list_at(path("tickets", require_id!(ticket_id, "ticket_id"), "messages"), params, "messages")
      end

      def add_note(ticket_id, attrs = nil, **kwargs)
        http_post(
          path("tickets", require_id!(ticket_id, "ticket_id"), "messages"),
          attributes(attrs, kwargs),
          envelope: "message"
        )
      end

      def assign(ticket_id, attrs = nil, **kwargs)
        http_patch(
          path("tickets", require_id!(ticket_id, "ticket_id"), "assign"),
          attributes(attrs, kwargs),
          envelope: "ticket"
        )
      end

      def change_status(ticket_id, attrs = nil, **kwargs)
        http_patch(
          path("tickets", require_id!(ticket_id, "ticket_id"), "status"),
          attributes(attrs, kwargs),
          envelope: "ticket"
        )
      end

      def link(ticket_id, attrs = nil, **kwargs)
        http_post(
          path("tickets", require_id!(ticket_id, "ticket_id"), "link"),
          attributes(attrs, kwargs),
          envelope: "ticket"
        )
      end

      def unlink(ticket_id, attrs = nil, **kwargs)
        http_delete(
          path("tickets", require_id!(ticket_id, "ticket_id"), "link"),
          body: attributes(attrs, kwargs),
          envelope: "ticket"
        )
      end

      def share(ticket_id, attrs = nil, **kwargs)
        http_post(
          path("tickets", require_id!(ticket_id, "ticket_id"), "share"),
          attributes(attrs, kwargs),
          envelope: "ticket"
        )
      end

      def delete(id, attrs = nil, **kwargs)
        body = attributes(attrs, kwargs)
        http_delete(path("tickets", require_id!(id)), body: body.empty? ? nil : body, envelope: "ticket")
      end
    end
  end
end
