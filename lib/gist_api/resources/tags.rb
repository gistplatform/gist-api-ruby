# frozen_string_literal: true

module GistAPI
  module Resources
    class Tags < Base
      def list(**params)
        list_at("/tags", params, "tags")
      end

      def create(name:)
        validated_name = require_name!(name)
        http_post("/tags", { "name" => validated_name }, envelope: "tag")
      end

      def update(id, name:)
        validated_id = require_id!(id)
        validated_name = require_name!(name)
        http_post("/tags", { "id" => validated_id, "name" => validated_name }, envelope: "tag")
      end

      def tag_contacts(name:, contacts:, id: nil)
        validated_name = require_name!(name)
        validated_contacts = require_contacts!(contacts)
        body = { "name" => validated_name, "contacts" => validated_contacts }
        body["id"] = id unless id.nil?
        http_post("/tags", body, envelope: "tag")
      end

      def untag_contacts(name:, contacts:, id: nil)
        validated_name = require_name!(name)
        validated_contacts = require_contacts!(contacts)
        untagging = validated_contacts.map do |contact|
          contact.each_with_object({}) { |(key, value), result| result[key.to_s] = value }.merge("untag" => true)
        end
        body = { "name" => validated_name, "contacts" => untagging }
        body["id"] = id unless id.nil?
        http_post("/tags", body, envelope: "tag")
      end

      def delete(id)
        http_delete(path("tags", require_id!(id)), envelope: "tag")
      end

      private

      def require_name!(name)
        raise ArgumentError, "name is required" if name.nil? || name.to_s.strip.empty?

        name
      end

      def require_contacts!(contacts)
        raise ArgumentError, "contacts must be a non-empty Array" unless contacts.is_a?(Array) && !contacts.empty?
        raise ArgumentError, "each contact must be a Hash" unless contacts.all?(Hash)

        contacts
      end
    end
  end
end
