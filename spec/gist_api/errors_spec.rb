# frozen_string_literal: true

RSpec.describe GistAPI::ApiError do
  describe "class hierarchy" do
    it "defines Error and ConnectionError under GistAPI::Error" do
      expect(GistAPI::Error).to be < StandardError
      expect(GistAPI::ConnectionError).to be < GistAPI::Error
    end

    it "maps each documented status to its error subclass" do
      mappings = {
        400 => GistAPI::BadRequestError,
        401 => GistAPI::AuthenticationError,
        403 => GistAPI::PermissionError,
        404 => GistAPI::NotFoundError,
        422 => GistAPI::UnprocessableEntityError,
        429 => GistAPI::RateLimitError,
        500 => GistAPI::ServerError,
        502 => GistAPI::ServerError,
        503 => GistAPI::ServerError
      }
      mappings.each do |status, klass|
        error = described_class.from_response(status: status, headers: {}, body: "")
        expect(error).to be_instance_of(klass)
        expect(error).to be_a(described_class)
        expect(error.status).to eq(status)
      end
    end

    it "returns a plain ApiError for any other non-2xx status" do
      error = described_class.from_response(status: 409, headers: {}, body: "")

      expect(error).to be_instance_of(described_class)
      expect(error.status).to eq(409)
    end
  end

  describe ".from_response" do
    it "parses the errors array, code, message and lowercase headers" do
      body = JSON.generate(
        "errors" => [
          {
            "code" => "validation_error",
            "message" => "Email is invalid",
            "field" => "email",
            "value" => "bad"
          }
        ]
      )
      headers = { "X-Request-Id" => "req-123" }

      error = described_class.from_response(status: 400, headers: headers, body: body)

      expect(error).to be_instance_of(GistAPI::BadRequestError)
      expect(error.status).to eq(400)
      expect(error.headers).to eq("x-request-id" => "req-123")
      expect(error.body).to eq(body)
      expect(error.code).to eq("validation_error")
      expect(error.message).to eq("Email is invalid")
      expect(error.errors).to eq(
        [
          {
            "code" => "validation_error",
            "message" => "Email is invalid",
            "field" => "email",
            "value" => "bad"
          }
        ]
      )
    end

    it "uses the message field for a 429 message body" do
      body = JSON.generate("message" => "Too many requests. Retry later.")

      error = described_class.from_response(status: 429, headers: {}, body: body)

      expect(error).to be_instance_of(GistAPI::RateLimitError)
      expect(error.message).to eq("Too many requests. Retry later.")
      expect(error.errors).to eq([])
      expect(error.code).to be_nil
    end

    it "uses the error field for a 500 error body" do
      body = JSON.generate("error" => "Something went wrong")

      error = described_class.from_response(status: 500, headers: {}, body: body)

      expect(error).to be_instance_of(GistAPI::ServerError)
      expect(error.message).to eq("Something went wrong")
      expect(error.errors).to eq([])
    end

    it "uses a string errors field for a 503 body" do
      body = JSON.generate("status" => "error", "errors" => "Service temporarily unavailable")

      error = described_class.from_response(status: 503, headers: {}, body: body)

      expect(error).to be_instance_of(GistAPI::ServerError)
      expect(error.message).to eq("Service temporarily unavailable")
      expect(error.errors).to eq([])
    end

    it "falls back to HTTP status for an empty body and keeps the raw body" do
      error = described_class.from_response(status: 401, headers: {}, body: "")

      expect(error).to be_instance_of(GistAPI::AuthenticationError)
      expect(error.message).to eq("HTTP 401")
      expect(error.errors).to eq([])
      expect(error.code).to be_nil
      expect(error.body).to eq("")
    end

    it "falls back to HTTP status for a non-JSON body and keeps the raw body" do
      html = "<html><body>Bad gateway</body></html>"

      error = described_class.from_response(status: 502, headers: {}, body: html)

      expect(error).to be_instance_of(GistAPI::ServerError)
      expect(error.message).to eq("HTTP 502")
      expect(error.errors).to eq([])
      expect(error.body).to eq(html)
    end

    it "falls back to HTTP status when parsed JSON has no usable message" do
      body = JSON.generate("errors" => [{ "code" => "bad", "message" => "" }])

      error = described_class.from_response(status: 422, headers: {}, body: body)

      expect(error.message).to eq("HTTP 422")
      expect(error.code).to eq("bad")
      expect(error.errors).to eq([{ "code" => "bad", "message" => "" }])
    end

    it "scrubs invalid UTF-8 in an error message body" do
      body = "{\"message\":\"\xff\xfe\"}"

      error = described_class.from_response(status: 400, headers: {}, body: body)

      expect(error).to be_instance_of(GistAPI::BadRequestError)
      expect(error.message).to be_a(String)
      expect(error.message.valid_encoding?).to be(true)
    end

    it "scrubs invalid UTF-8 in a binary body, as Net::HTTP returns it" do
      body = "{\"errors\":[{\"code\":\"x\",\"message\":\"bad \xff\"}]}".b

      error = described_class.from_response(status: 422, headers: {}, body: body)

      expect(error.message.encoding).to eq(Encoding::UTF_8)
      expect(error.message.valid_encoding?).to be(true)
      expect(error.errors.first["message"].valid_encoding?).to be(true)
    end

    it "scrubs invalid UTF-8 in a string errors field" do
      body = "{\"errors\":\"\xff \"}"

      error = described_class.from_response(status: 503, headers: {}, body: body)

      expect(error).to be_instance_of(GistAPI::ServerError)
      expect(error.message).to be_a(String)
      expect(error.message.valid_encoding?).to be(true)
    end

    it "keeps only Hash entries in errors and reads code and message from the first Hash" do
      body = JSON.generate("errors" => [nil, 5, { "code" => "x", "message" => "Bad input" }])

      error = described_class.from_response(status: 400, headers: {}, body: body)

      expect(error.errors).to eq([{ "code" => "x", "message" => "Bad input" }])
      expect(error.code).to eq("x")
      expect(error.message).to eq("Bad input")
    end

    it "stores only Hash entries when errors are passed directly" do
      error = GistAPI::ApiError.new("failed", errors: [nil, 5, { "code" => "x" }])

      expect(error.errors).to eq([{ "code" => "x" }])
    end
  end

  describe ".from_error_body" do
    it "builds an UnprocessableEntityError that keeps the real status" do
      body = JSON.generate("errors" => ["Failed to create article for en locale."])

      error = described_class.from_error_body(status: 200, headers: { "X-Id" => "1" }, body: body)

      expect(error).to be_instance_of(GistAPI::UnprocessableEntityError)
      expect(error.status).to eq(200)
      expect(error.message).to eq("Failed to create article for en locale.")
      expect(error.headers).to eq("x-id" => "1")
    end

    it "falls back to a generic message when no entry has text" do
      error = described_class.from_error_body(status: 200, headers: {}, body: JSON.generate("errors" => [422, ""]))

      expect(error.message).to eq("The API returned errors with HTTP 200")
    end
  end

  describe "String entries in errors" do
    it "uses the first non-empty String as the message when there are no Hash entries" do
      body = JSON.generate("errors" => ["", "Invalid email"])

      error = described_class.from_response(status: 422, headers: {}, body: body)

      expect(error.message).to eq("Invalid email")
      expect(error.errors).to eq([])
    end
  end

  describe GistAPI::RateLimitError do
    it "exposes limit and reset_at parsed from headers" do
      reset_epoch = 1_800_000_000
      headers = {
        "x-ratelimit-limit" => "100",
        "x-ratelimit-reset" => reset_epoch.to_s
      }

      error = described_class.from_response(status: 429, headers: headers, body: "")

      expect(error.limit).to eq(100)
      expect(error.reset_at).to eq(Time.at(reset_epoch))
    end

    it "leaves limit and reset_at nil when headers are missing or unparseable" do
      error = described_class.from_response(
        status: 429,
        headers: { "x-ratelimit-limit" => "nope", "x-ratelimit-reset" => "soon" },
        body: ""
      )

      expect(error.limit).to be_nil
      expect(error.reset_at).to be_nil
    end
  end
end
