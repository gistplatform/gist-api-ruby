# frozen_string_literal: true

module GistAPI
  module Resources
    class Companies < Base
      def list(**params)
        reject_lookup_params!(params, %w[external_id domain], "companies.find_by")
        list_at("/companies", params, "companies")
      end

      def find(id)
        http_get(path("companies", require_id!(id)), envelope: "company")
      end

      def find_by(external_id: nil, domain: nil)
        http_get("/companies", identifier_query!(external_id: external_id, domain: domain), envelope: "company")
      end

      def create(attrs = nil, **kwargs)
        http_post("/companies", attributes(attrs, kwargs), envelope: "company")
      end

      def update(id, attrs = nil, **kwargs)
        http_patch(path("companies", require_id!(id)), attributes(attrs, kwargs), envelope: "company")
      end

      def delete(id)
        http_delete(path("companies", require_id!(id)), envelope: "company")
      end

      def contacts(id, **params)
        list_at(path("companies", require_id!(id), "contacts"), params, "contacts")
      end

      private

      def identifier_query!(external_id:, domain:)
        require_identifier!("external_id", external_id)
        require_identifier!("domain", domain)
        provided = [external_id, domain].compact
        raise ArgumentError, "pass exactly one of external_id or domain" unless provided.size == 1

        external_id.nil? ? { "domain" => domain } : { "external_id" => external_id }
      end

      def require_identifier!(name, value)
        return if value.nil?
        return unless value.to_s.strip.empty?

        raise ArgumentError, "#{name} must not be blank"
      end
    end
  end
end
