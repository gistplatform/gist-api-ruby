# frozen_string_literal: true

module GistAPI
  module Resources
    class Contacts < Base
      def list(**params)
        list_at("/contacts", params, "contacts")
      end

      def find(id)
        http_get(path("contacts", require_id!(id)), envelope: "contact")
      end

      def find_by(email: nil, user_id: nil)
        query = identifier_query!(email: email, user_id: user_id)
        http_get("/contacts", query, envelope: "contact")
      end

      def create(attrs = nil, **kwargs)
        http_post("/contacts", attributes(attrs, kwargs), envelope: "contact")
      end

      def delete(id)
        http_delete(path("contacts", require_id!(id)), envelope: "contact")
      end

      def delete_by(email: nil, user_id: nil)
        http_delete("/contacts", query: identifier_query!(email: email, user_id: user_id), envelope: "contact")
      end

      def batch_create(contacts:)
        raise ArgumentError, "contacts must be an Array" unless contacts.is_a?(Array)

        http_post("/contacts/batch", { "contacts" => contacts })
      end

      def batch_status(batch_id)
        http_get(path("contacts", "batch", require_id!(batch_id, "batch_id")))
      end

      private

      def identifier_query!(email:, user_id:)
        identifiers = [email, user_id].reject { |value| value.nil? || value.to_s.strip.empty? }
        raise ArgumentError, "pass exactly one of email or user_id" unless identifiers.size == 1

        email.nil? || email.to_s.strip.empty? ? { "user_id" => user_id } : { "email" => email }
      end
    end
  end
end
