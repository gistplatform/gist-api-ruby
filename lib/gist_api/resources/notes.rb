# frozen_string_literal: true

module GistAPI
  module Resources
    # Notes on a contact or a company; parent is "contacts" or "companies".
    class Notes < Base
      def initialize(transport, parent)
        super(transport)
        @parent = parent
      end

      def list(parent_id, **params)
        list_at(parent_path(parent_id, "notes"), params, "notes")
      end

      def find(parent_id, id)
        http_get(note_path(parent_id, id), envelope: "note")
      end

      def create(parent_id, attrs = nil, **kwargs)
        http_post(parent_path(parent_id, "notes"), attributes(attrs, kwargs), envelope: "note")
      end

      def update(parent_id, id, attrs = nil, **kwargs)
        http_patch(note_path(parent_id, id), attributes(attrs, kwargs), envelope: "note")
      end

      def delete(parent_id, id)
        http_delete(note_path(parent_id, id), envelope: "note")
      end

      private

      def parent_path(parent_id, *segments)
        path(@parent, require_id!(parent_id, parent_name), *segments)
      end

      def note_path(parent_id, id)
        path(@parent, require_id!(parent_id, parent_name), "notes", require_id!(id))
      end

      def parent_name
        @parent == "contacts" ? "contact_id" : "company_id"
      end
    end
  end
end
