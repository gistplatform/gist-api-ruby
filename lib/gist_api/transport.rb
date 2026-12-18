# frozen_string_literal: true

module GistAPI
  # @api private
  class Transport
    OPEN_TIMEOUT_ERRORS = [
      Net::OpenTimeout,
      Errno::ECONNREFUSED,
      Errno::EHOSTUNREACH,
      Errno::ENETUNREACH,
      SocketError
    ].freeze

    GET_RETRY_ERRORS = [
      Net::ReadTimeout,
      Net::WriteTimeout,
      Errno::ECONNRESET,
      Errno::EPIPE,
      EOFError
    ].freeze

    RETRYABLE_SERVER_STATUSES = [502, 503, 504].freeze

    def initialize(access_token:, base_url:, open_timeout:, read_timeout:, max_retries:)
      @access_token = access_token
      @base_url = base_url
      @open_timeout = open_timeout
      @read_timeout = read_timeout
      @max_retries = max_retries
    end

    def request(method, path, query: nil, body: nil)
      full_path = build_path(path, query)
      attempt = 0
      begin
        perform_request(method, full_path, body)
      rescue ApiError => e
        raise unless retryable_api_error?(method, e) && attempt < @max_retries

        pause(api_retry_delay(e, attempt))
        attempt += 1
        retry
      rescue OpenSSL::SSL::SSLError => e
        raise ConnectionError, format_error(e)
      rescue *OPEN_TIMEOUT_ERRORS => e
        raise ConnectionError, format_error(e) unless attempt < @max_retries

        pause(connection_retry_delay(attempt))
        attempt += 1
        retry
      rescue *GET_RETRY_ERRORS => e
        if method == :get && attempt < @max_retries
          pause(connection_retry_delay(attempt))
          attempt += 1
          retry
        end
        raise ConnectionError, format_error(e)
      end
    end

    def get_link(url)
      uri = URI.parse(url)
      link_path = strip_base_path(uri.path.to_s)
      link_path = "/" if link_path.empty?
      link_path = "#{link_path}?#{uri.query}" if uri.query && !uri.query.empty?
      request(:get, link_path)
    end

    def inspect
      "#<#{self.class} base_url=#{@base_url.inspect}>"
    end

    private

    def perform_request(method, path, body)
      uri = URI.parse(@base_url + path)
      http = Net::HTTP.new(uri.host, uri.port)
      http.use_ssl = uri.scheme == "https"
      http.open_timeout = @open_timeout
      http.read_timeout = @read_timeout
      request = build_request(method, uri.request_uri, body)
      response = http.request(request)
      handle_response(response)
    end

    def build_request(method, request_uri, body)
      headers = {
        "Authorization" => "Bearer #{@access_token}",
        "Accept" => "application/json",
        "User-Agent" => "gist_api/#{GistAPI::VERSION} ruby/#{RUBY_VERSION}"
      }
      headers["Content-Type"] = "application/json" unless body.nil?
      request = net_request_class(method).new(request_uri, headers)
      request.body = JSON.generate(body) unless body.nil?
      request
    end

    def net_request_class(method)
      case method
      when :get then Net::HTTP::Get
      when :post then Net::HTTP::Post
      when :patch then Net::HTTP::Patch
      when :delete then Net::HTTP::Delete
      else
        raise ArgumentError, "unsupported HTTP method: #{method.inspect}"
      end
    end

    def handle_response(response)
      status = response.code.to_i
      headers = response_headers(response)
      raw_body = response.body
      raise ApiError.from_response(status: status, headers: headers, body: raw_body) unless status.between?(200, 299)

      parse_success_body(status, headers, raw_body)
    end

    def parse_success_body(status, headers, body)
      return nil if body.nil? || body.to_s.strip.empty?

      JSON.parse(body)
    rescue JSON::ParserError
      raise ApiError.new(
        "Invalid JSON in response (HTTP #{status})",
        status: status,
        headers: headers,
        body: body
      )
    end

    def response_headers(response)
      response.each_header.with_object({}) do |(key, value), result|
        result[key.downcase] = value
      end
    end

    def build_path(path, query)
      encoded = encode_query(query)
      return path if encoded.nil?

      separator = path.include?("?") ? "&" : "?"
      "#{path}#{separator}#{encoded}"
    end

    def encode_query(query)
      return nil if query.nil?

      pairs = query.compact
      return nil if pairs.empty?

      URI.encode_www_form(pairs)
    end

    def strip_base_path(link_path)
      base_path = URI.parse(@base_url).path.to_s
      base_prefix = base_path.chomp("/")
      return link_path if base_prefix.empty?

      if link_path.start_with?("#{base_prefix}/")
        link_path[base_prefix.length..]
      elsif link_path == base_prefix
        "/"
      else
        link_path
      end
    end

    def retryable_api_error?(method, error)
      return true if error.status == 429
      return false unless method == :get

      RETRYABLE_SERVER_STATUSES.include?(error.status)
    end

    def api_retry_delay(error, attempt)
      if error.status == 429
        rate_limit_delay(error, attempt)
      else
        connection_retry_delay(attempt)
      end
    end

    def rate_limit_delay(error, attempt)
      return [2**attempt, 10].min if error.reset_at.nil?

      delay = error.reset_at - Time.now
      delay.clamp(0, 10)
    end

    def connection_retry_delay(attempt)
      0.5 * (2**attempt) * (1 + (rand * 0.25))
    end

    def pause(seconds)
      sleep(seconds)
    end

    def format_error(error)
      "#{error.class}: #{error.message}"
    end
  end
end
