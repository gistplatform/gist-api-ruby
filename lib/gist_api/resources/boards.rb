# frozen_string_literal: true

module GistAPI
  module Resources
    class Boards < Base
      def list(**params)
        list_at("/boards", params, "boards")
      end

      def find(id)
        http_get(path("boards", require_id!(id)), envelope: "board")
      end
    end
  end
end
