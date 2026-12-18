# frozen_string_literal: true

module GistAPI
  module Resources
    class Teams < Base
      def list
        list_at("/teams", nil, "teams")
      end

      def find(id)
        get(path("teams", require_id!(id)), envelope: "team")
      end
    end
  end
end
