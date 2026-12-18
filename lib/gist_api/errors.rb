# frozen_string_literal: true

module GistAPI
  class Error < StandardError; end

  class ConnectionError < Error; end

  class ApiError < Error
    attr_reader :status, :headers, :body, :errors, :code

    def self.from_response(status:, headers:, body:)
      data = parse_json(body)
      errors, code, message = extract_error_details(data)
      message = "HTTP #{status}" if blank_message?(message)

      error_class_for(status).new(
        message,
        status: status,
        headers: headers,
        body: body,
        errors: errors,
        code: code
      )
    end

    def initialize(message = nil, status: nil, headers: {}, body: nil, errors: [], code: nil)
      @status = status
      @headers = normalize_headers(headers)
      @body = body
      @errors = (errors || []).grep(Hash)
      @code = code
      super(message)
    end

    private

    def normalize_headers(values)
      (values || {}).each_with_object({}) do |(key, value), result|
        result[key.to_s.downcase] = value
      end
    end

    class << self
      private

      def error_class_for(status)
        case status
        when 400 then BadRequestError
        when 401 then AuthenticationError
        when 403 then PermissionError
        when 404 then NotFoundError
        when 422 then UnprocessableEntityError
        when 429 then RateLimitError
        else
          status.is_a?(Integer) && status >= 500 && status <= 599 ? ServerError : ApiError
        end
      end

      def parse_json(body)
        return nil unless body.is_a?(String)

        text = body.dup.force_encoding(Encoding::UTF_8).scrub
        return nil if text.strip.empty?

        JSON.parse(text)
      rescue JSON::ParserError
        nil
      end

      def extract_error_details(data)
        return [[], nil, nil] unless data.is_a?(Hash)

        raw_errors = data["errors"]
        errors, code, message = extract_errors(raw_errors)
        message = extract_message(data, message)
        [errors, code, message]
      end

      def extract_errors(raw_errors)
        if raw_errors.is_a?(Array)
          errors = raw_errors.grep(Hash)
          first = errors.first
          first ? [errors, scrub_string(first["code"]), scrub_string(first["message"])] : [errors, nil, nil]
        elsif raw_errors.is_a?(String) && non_empty_string?(raw_errors)
          [[], nil, scrub_string(raw_errors)]
        else
          [[], nil, nil]
        end
      end

      def extract_message(data, message)
        if blank_message?(message) && non_empty_string?(data["message"])
          scrub_string(data["message"])
        elsif blank_message?(message) && non_empty_string?(data["error"])
          scrub_string(data["error"])
        else
          message
        end
      end

      def blank_message?(message)
        !non_empty_string?(message)
      end

      def non_empty_string?(value)
        value.is_a?(String) && !value.scrub.strip.empty?
      end

      def scrub_string(value)
        value.is_a?(String) ? value.scrub : value
      end
    end
  end

  class BadRequestError < ApiError; end
  class AuthenticationError < ApiError; end
  class PermissionError < ApiError; end
  class NotFoundError < ApiError; end
  class UnprocessableEntityError < ApiError; end

  class RateLimitError < ApiError
    attr_reader :limit, :reset_at

    def initialize(message = nil, status: nil, headers: {}, body: nil, errors: [], code: nil)
      super
      @limit = parse_integer_header("x-ratelimit-limit")
      @reset_at = parse_reset_at_header("x-ratelimit-reset")
    end

    private

    def parse_integer_header(name)
      value = headers[name]
      return nil if value.nil?

      Integer(value.to_s, 10)
    rescue ArgumentError, TypeError
      nil
    end

    def parse_reset_at_header(name)
      epoch = parse_integer_header(name)
      return nil if epoch.nil?

      Time.at(epoch)
    rescue ArgumentError, RangeError, TypeError
      nil
    end
  end

  class ServerError < ApiError; end
end
