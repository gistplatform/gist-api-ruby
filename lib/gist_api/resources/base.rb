# frozen_string_literal: true

module GistAPI
  module Resources
    class Base
      def initialize(transport)
        @transport = transport
      end

      private

      # expect: the key a successful body must have (Transport#request); defaults to the envelope.
      def http_get(path, query = nil, envelope: nil, expect: envelope)
        unwrap(@transport.request(:get, path, query: query, expect: expect), envelope)
      end

      def http_post(path, body, envelope: nil, expect: envelope)
        unwrap(@transport.request(:post, path, body: body, expect: expect), envelope)
      end

      def http_patch(path, body, envelope: nil, expect: envelope)
        unwrap(@transport.request(:patch, path, body: body, expect: expect), envelope)
      end

      def http_delete(path, query: nil, body: nil, envelope: nil, expect: envelope)
        unwrap(@transport.request(:delete, path, query: query, body: body, expect: expect), envelope)
      end

      def list_at(path, query, records_key)
        body = @transport.request(:get, path, query: query, expect: records_key)
        GistAPI::List.new(@transport, body, records_key)
      end

      # Dots are encoded too: the API's router reads everything from a dot in a
      # path segment as a format, so "a.b" would otherwise reach it as "a".
      def path(*segments)
        encoded = segments.map do |segment|
          URI.encode_www_form_component(segment.to_s).gsub("+", "%20").gsub(".", "%2E")
        end
        "/#{encoded.join("/")}"
      end

      def require_id!(value, name = "id")
        raise ArgumentError, "#{name} is required" if value.nil? || value.to_s.strip.empty?

        text = value.to_s
        raise ArgumentError, "#{name} is invalid" if [".", ".."].include?(text)

        value
      end

      def reject_lookup_params!(params, names, instead)
        given = params.keys.map(&:to_s) & names
        return if given.empty?

        raise ArgumentError, "#{given.join(" and ")} looks up one record; use #{instead}"
      end

      def require_present!(name, value)
        raise ArgumentError, "#{name} must not be blank" if value.nil? || value.to_s.strip.empty?

        value
      end

      def attributes(hash, kwargs)
        raise ArgumentError, "attributes must be a Hash" unless hash.nil? || hash.is_a?(Hash)

        result = (hash || {}).each_with_object({}) do |(key, value), stringified|
          stringified[key.to_s] = value
        end
        (kwargs || {}).each do |key, value|
          result[key.to_s] = value
        end
        result
      end

      def unwrap(body, envelope)
        return body unless body.is_a?(Hash) && !envelope.nil? && body.key?(envelope)

        body[envelope]
      end
    end
  end
end
