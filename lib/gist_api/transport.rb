# frozen_string_literal: true

module GistAPI
  # @api private
  module RequestSupport
    private

    def build_request(method, request_uri, body, multipart)
      headers = base_headers
      if multipart
        boundary = "GistAPI-#{SecureRandom.hex(16)}"
        headers["Content-Type"] = "multipart/form-data; boundary=#{boundary}"
        request = net_request_class(method).new(request_uri, headers)
        request.body = multipart_body(multipart, boundary)
        request["Content-Length"] = request.body.bytesize.to_s
        return request
      end
      # Net::HTTP::Post adds a form Content-Type when no body is set.
      return Net::HTTPGenericRequest.new("POST", false, true, request_uri, headers) if method == :post && body.nil?

      headers["Content-Type"] = "application/json" unless body.nil?
      request = net_request_class(method).new(request_uri, headers)
      request.body = JSON.generate(body) unless body.nil?
      request
    end

    def base_headers
      {
        "Authorization" => "Bearer #{@access_token}",
        "Accept" => "application/json",
        "User-Agent" => "gist_api/#{GistAPI::VERSION} ruby/#{RUBY_VERSION}"
      }
    end

    def multipart_body(multipart, boundary)
      filename = sanitize_filename(multipart[:filename])
      body = String.new(encoding: Encoding::BINARY)
      body << "--#{boundary}\r\n".b
      body << "Content-Disposition: form-data; name=\"#{multipart[:field]}\"; " \
              "filename=\"#{filename}\"\r\n".b
      body << "Content-Type: #{multipart[:content_type].to_s.delete("\r\n")}\r\n\r\n".b
      body << multipart[:data].to_s.b
      body << "\r\n--#{boundary}--\r\n".b
      body
    end

    def sanitize_filename(filename)
      filename.to_s.delete("\r\n").gsub('"', "%22").gsub("\\", "%5C")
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
  end
  private_constant :RequestSupport

  # @api private
  class Transport
    include RequestSupport

    RETRYABLE_SERVER_STATUSES = [502, 503, 504].freeze

    class PhaseError < StandardError
      attr_reader :original, :phase

      def initialize(original, phase)
        super(original.message)
        @original = original
        @phase = phase
      end
    end
    private_constant :PhaseError

    def initialize(access_token:, base_url:, open_timeout:, read_timeout:, max_retries:)
      @access_token = access_token
      @base_url = base_url
      base_uri = URI.parse(base_url)
      @base_scheme = base_uri.scheme
      @base_hostname = base_uri.hostname
      @base_port = base_uri.port
      @base_path = base_uri.path.to_s.chomp("/")
      @open_timeout = open_timeout
      @read_timeout = read_timeout
      @max_retries = max_retries
    end

    # expect: the key a successful body must have. A 2xx body without it that has
    # a non-empty "errors" raises UnprocessableEntityError (the API sends some
    # failures with HTTP 200).
    def request(method, path, query: nil, body: nil, expect: nil, multipart: nil)
      raise ArgumentError, "body must be nil when multipart is given" unless multipart.nil? || body.nil?

      full_path = build_path(path, query)
      request_uri = "#{@base_path}#{full_path}"
      attempt = 0
      begin
        perform_request(method, request_uri, body, expect, multipart)
      rescue ApiError => e
        raise unless retryable_api_error?(method, e) && attempt < @max_retries

        pause(api_retry_delay(e, attempt))
        attempt += 1
        retry
      rescue PhaseError => e
        if retryable_phase_error?(method, e) && attempt < @max_retries
          pause(connection_retry_delay(attempt))
          attempt += 1
          retry
        end
        raise ConnectionError, format_error(e.original), cause: e.original
      end
    end

    def get_link(url, expect: nil)
      follow_link(url, expect: expect)
    end

    def follow_link(url, method: :get, body: nil, expect: nil)
      uri = URI.parse(url)
      raise Error, "Invalid pagination link: #{url}" unless http_link?(uri)

      link_path = strip_base_path(uri.path.to_s)
      link_path = "/" if link_path.empty?
      link_path = "/#{link_path}" unless link_path.start_with?("/")
      link_path = "#{link_path}?#{uri.query}" if uri.query && !uri.query.empty?
      request(method, link_path, body: body, expect: expect)
    rescue URI::Error => e
      raise Error, "Invalid pagination link: #{e.message}"
    end

    def inspect
      "#<#{self.class} base_url=#{@base_url.inspect}>"
    end

    private

    def perform_request(method, request_uri, body, expect, multipart)
      http = Net::HTTP.new(@base_hostname, @base_port)
      http.use_ssl = @base_scheme == "https"
      http.open_timeout = @open_timeout
      http.read_timeout = @read_timeout
      http.max_retries = 0
      request = build_request(method, request_uri, body, multipart)
      started = false
      begin
        begin
          http.start
        rescue OpenSSL::SSL::SSLError => e
          raise PhaseError.new(e, :connect_ssl)
        rescue StandardError => e
          raise PhaseError.new(e, :connect)
        end
        started = true
        begin
          response = http.request(request)
        rescue StandardError => e
          raise PhaseError.new(e, :request)
        end
        handle_response(response, expect)
      ensure
        finish_quietly(http) if started
      end
    end

    def finish_quietly(http)
      http.finish if http.started?
    rescue StandardError
      nil
    end

    def http_link?(uri)
      return false if uri.opaque

      uri.scheme.nil? || %w[http https].include?(uri.scheme.downcase)
    end

    def handle_response(response, expect)
      status = response.code.to_i
      headers = response_headers(response)
      raw_body = response.body
      raise ApiError.from_response(status: status, headers: headers, body: raw_body) unless status.between?(200, 299)

      data = parse_success_body(status, headers, raw_body)
      raise ApiError.from_error_body(status: status, headers: headers, body: raw_body) if error_body?(data, expect)

      data
    end

    def error_body?(data, expect)
      return false if expect.nil? || !data.is_a?(Hash) || data.key?(expect)

      errors = data["errors"]
      case errors
      when String then !errors.strip.empty?
      when Array, Hash then !errors.empty?
      else false
      end
    end

    def parse_success_body(status, headers, body)
      return nil if body.nil?

      text = body.to_s.dup.force_encoding(Encoding::UTF_8).scrub
      return nil if text.strip.empty?

      JSON.parse(text)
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
      return link_path if @base_path.empty?

      if link_path.start_with?("#{@base_path}/")
        link_path[@base_path.length..]
      elsif link_path == @base_path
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

    def retryable_phase_error?(method, error)
      case error.phase
      when :connect then true
      when :request then method == :get
      else false
      end
    end

    def api_retry_delay(error, attempt)
      if error.status == 429
        rate_limit_delay(error, attempt)
      else
        connection_retry_delay(attempt)
      end
    end

    def rate_limit_delay(error, attempt)
      fallback = [2**attempt, 10].min
      return fallback if error.reset_at.nil?

      delay = error.reset_at - Time.now
      delay <= 0 ? fallback : [delay, 10].min
    end

    def connection_retry_delay(attempt)
      base = [0.5 * (2**attempt), 10].min
      [base * (1 + (rand * 0.25)), 10].min
    end

    def pause(seconds)
      sleep(seconds)
    end

    def format_error(error)
      "#{error.class}: #{error.message}"
    end
  end
end
