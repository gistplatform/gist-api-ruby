# frozen_string_literal: true

module GistAPI
  class Error < StandardError; end

  class ConnectionError < Error; end

  class ApiError < Error
    attr_reader :status, :headers, :body, :errors, :code

    def self.from_response(status:, headers:, body:)
      data = parse_json(body)
      errors = []
      code = nil
      message = nil

      if data.is_a?(Hash)
        raw_errors = data["errors"]
        if raw_errors.is_a?(Array)
          errors = raw_errors
          first = errors.first
          if first.is_a?(Hash)
            code = first["code"]
            message = first["message"]
          end
        elsif raw_errors.is_a?(String) && !raw_errors.strip.empty?
          message = raw_errors
        end

        message = data["message"] if blank_message?(message) && non_empty_string?(data["message"])
        message = data["error"] if blank_message?(message) && non_empty_string?(data["error"])
      end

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
      @errors = errors || []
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
        return nil if body.strip.empty?

        JSON.parse(body)
      rescue JSON::ParserError
        nil
      end

      def blank_message?(message)
        !non_empty_string?(message)
      end

      def non_empty_string?(value)
        value.is_a?(String) && !value.strip.empty?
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
