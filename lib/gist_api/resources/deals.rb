# frozen_string_literal: true

module GistAPI
  module Resources
    class Deals < Base
      def list(**params)
        reject_lookup_params!(params, %w[external_id], "deals.find_by")
        list_at("/deals", params, "deals")
      end

      def find(id)
        http_get(path("deals", require_id!(id)), envelope: "deal")
      end

      def find_by(external_id:)
        query = { "external_id" => require_present!("external_id", external_id) }
        http_get("/deals", query, envelope: "deal")
      end

      def create(attrs = nil, **kwargs)
        http_post("/deals", attributes(attrs, kwargs), envelope: "deal")
      end

      def update(id, attrs = nil, **kwargs)
        http_patch(path("deals", require_id!(id)), attributes(attrs, kwargs), envelope: "deal")
      end

      def delete(id)
        http_delete(path("deals", require_id!(id)), envelope: "deal")
      end
    end
  end
end
