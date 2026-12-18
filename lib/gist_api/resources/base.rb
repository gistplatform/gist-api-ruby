# frozen_string_literal: true

module GistAPI
  module Resources
    class Base
      def initialize(transport)
        @transport = transport
      end

      private

      def http_get(path, query = nil, envelope: nil)
        unwrap(@transport.request(:get, path, query: query), envelope)
      end

      def http_post(path, body, envelope: nil)
        unwrap(@transport.request(:post, path, body: body), envelope)
      end

      def http_patch(path, body, envelope: nil)
        unwrap(@transport.request(:patch, path, body: body), envelope)
      end

      def http_delete(path, query: nil, body: nil, envelope: nil)
        unwrap(@transport.request(:delete, path, query: query, body: body), envelope)
      end

      def list_at(path, query, records_key)
        body = @transport.request(:get, path, query: query)
        GistAPI::List.new(@transport, body, records_key)
      end

      def path(*segments)
        encoded = segments.map do |segment|
          URI.encode_www_form_component(segment.to_s).gsub("+", "%20")
        end
        "/#{encoded.join("/")}"
      end

      def require_id!(value, name = "id")
        raise ArgumentError, "#{name} is required" if value.nil? || value.to_s.strip.empty?

        text = value.to_s
        raise ArgumentError, "#{name} is invalid" if [".", ".."].include?(text)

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
