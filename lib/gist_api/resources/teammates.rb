# frozen_string_literal: true

module GistAPI
  module Resources
    class Teammates < Base
      def list
        list_at("/teammates", nil, "teammates")
      end

      def find(id)
        http_get(path("teammates", require_id!(id)), envelope: "teammate")
      end

      def find_by(email:)
        require_present!("email", email)
        http_get("/teammates", { "email" => email }, envelope: "teammate")
      end
    end
  end
end
