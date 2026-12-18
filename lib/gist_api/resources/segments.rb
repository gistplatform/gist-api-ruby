# frozen_string_literal: true

module GistAPI
  module Resources
    class Segments < Base
      def list(**params)
        list_at("/segments", params, "segments")
      end

      def find(id, **params)
        http_get(path("segments", require_id!(id)), params, envelope: "segment")
      end
    end
  end
end
