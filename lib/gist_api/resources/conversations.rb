# frozen_string_literal: true

module GistAPI
  module Resources
    class Conversations < Base
      def list(**params)
        list_at("/conversations", params, "conversations")
      end

      def search(filter_query = nil, **params)
        body = { "filter_query" => filter_query.nil? ? [] : filter_query }
        response = @transport.request(
          :post, "/conversations/search", query: params, body: body, expect: "conversations"
        )
        GistAPI::List.new(@transport, response, "conversations", method: :post, request_body: body)
      end

      def find(id)
        http_get(path("conversations", require_id!(id)), envelope: "conversation")
      end

      def create(attrs = nil, **kwargs)
        http_post("/conversations", attributes(attrs, kwargs), envelope: "conversation")
      end

      def convert_to_ticket(conversation_id, attrs = nil, **kwargs)
        http_post(
          path("conversations", require_id!(conversation_id, "conversation_id"), "convert"),
          attributes(attrs, kwargs),
          envelope: "ticket"
        )
      end

      def update(id, attrs = nil, **kwargs)
        http_patch(path("conversations", require_id!(id)), attributes(attrs, kwargs), envelope: "conversation")
      end

      def delete(id)
        http_delete(path("conversations", require_id!(id)), envelope: "conversation")
      end

      def messages(id, **params)
        list_at(path("conversations", require_id!(id), "messages"), params, "messages")
      end

      def reply(id, attrs = nil, **kwargs)
        http_post(path("conversations", require_id!(id), "messages"), attributes(attrs, kwargs), envelope: "message")
      end

      def assign(id, attrs = nil, **kwargs)
        http_patch(
          path("conversations", require_id!(id), "assign"),
          attributes(attrs, kwargs),
          envelope: "conversation"
        )
      end

      def unassign(id, attrs = nil, **kwargs)
        body = attributes(attrs, kwargs).merge("assignee_id" => nil)
        http_patch(path("conversations", require_id!(id), "assign"), body, envelope: "conversation")
      end

      def prioritize(id, attrs = nil, **kwargs)
        http_patch(
          path("conversations", require_id!(id), "priority"),
          attributes(attrs, kwargs),
          envelope: "conversation"
        )
      end

      def counts
        http_get("/conversations/count", envelope: "conversation_count")
      end

      def team_counts
        http_get("/conversations/count/teams", envelope: "conversation_count")
      end

      def teammate_counts
        http_get("/conversations/count/teammates", envelope: "conversation_count")
      end

      def tag(id, attrs = nil, **kwargs)
        http_post(path("conversations", require_id!(id), "tags"), attributes(attrs, kwargs), envelope: "conversation")
      end

      def untag(id, attrs = nil, **kwargs)
        http_delete(
          path("conversations", require_id!(id), "tags"),
          body: attributes(attrs, kwargs),
          envelope: "conversation"
        )
      end
    end
  end
end
