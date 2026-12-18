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

        http_post("/contacts/batch", { "contacts" => contacts }, expect: "batch_id")
      end

      def batch_status(batch_id)
        http_get(path("contacts", "batch", require_id!(batch_id, "batch_id")))
      end

      def companies(contact_id)
        list_at(path("contacts", require_id!(contact_id, "contact_id"), "companies"), nil, "companies")
      end

      def add_company(contact_id, attrs = nil, **kwargs)
        http_post(
          path("contacts", require_id!(contact_id, "contact_id"), "companies"),
          attributes(attrs, kwargs),
          envelope: "company"
        )
      end

      def remove_company(contact_id, company_id)
        http_delete(
          path(
            "contacts", require_id!(contact_id, "contact_id"),
            "companies", require_id!(company_id, "company_id")
          ),
          envelope: "company"
        )
      end

      private

      def identifier_query!(email:, user_id:)
        require_identifier!("email", email)
        require_identifier!("user_id", user_id)
        provided = [email, user_id].compact
        raise ArgumentError, "pass exactly one of email or user_id" unless provided.size == 1

        email.nil? ? { "user_id" => user_id } : { "email" => email }
      end

      def require_identifier!(name, value)
        return if value.nil?
        return unless value.to_s.strip.empty?

        raise ArgumentError, "#{name} must not be blank"
      end
    end
  end
end
