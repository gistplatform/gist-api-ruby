# frozen_string_literal: true

RSpec.describe GistAPI::Transport do
  let(:base_url) { "https://api.getgist.com" }
  let(:max_retries) { 2 }
  let(:pauses) { [] }
  let(:transport) do
    described_class.new(
      access_token: "tok",
      base_url: base_url,
      open_timeout: 5,
      read_timeout: 30,
      max_retries: max_retries
    )
  end

  before do
    allow_any_instance_of(described_class).to receive(:pause) do |_instance, seconds|
      pauses << seconds
    end
  end

  describe "#inspect" do
    it "does not include the access token" do
      expect(transport.inspect).to eq("#<GistAPI::Transport base_url=\"https://api.getgist.com\">")
      expect(transport.inspect).not_to include("tok")
    end
  end

  describe "#request" do
    it "sends standard headers and no Content-Type on GET" do
      url = "https://api.getgist.com/teams"
      stub_request(:get, url).to_return(status: 200, body: JSON.generate("teams" => []))

      result = transport.request(:get, "/teams")

      expect(result).to eq("teams" => [])
      headers = {
        "Authorization" => "Bearer tok",
        "Accept" => "application/json",
        "User-Agent" => "gist_api/#{GistAPI::VERSION} ruby/#{RUBY_VERSION}"
      }
      expect(a_request(:get, url).with(headers: headers)).to have_been_made.once
      expect(
        a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
      ).to have_been_made.once
    end

    it "drops nil query values" do
      url = "https://api.getgist.com/contacts?page=2&per_page=10"
      stub_request(:get, url).to_return(status: 200, body: "{}")

      result = transport.request(:get, "/contacts", query: { page: 2, per_page: 10, skip: nil })

      expect(result).to eq({})
      expect(a_request(:get, url)).to have_been_made.once
    end

    it "form-encodes special characters in query values" do
      url = "https://api.getgist.com/contacts?email=a%2Bb%40example.com"
      stub_request(:get, url).to_return(status: 200, body: "{}")

      result = transport.request(:get, "/contacts", query: { email: "a+b@example.com" })

      expect(result).to eq({})
      expect(a_request(:get, url)).to have_been_made.once
    end

    it "merges new query parameters with a query already in the path" do
      url = "https://api.getgist.com/contacts?status=active&page=2"
      stub_request(:get, url).to_return(status: 200, body: "{}")

      result = transport.request(:get, "/contacts?status=active", query: { page: 2, q: nil })

      expect(result).to eq({})
      expect(a_request(:get, url)).to have_been_made.once
    end

    it "sends a JSON body with Content-Type on POST and parses the response" do
      url = "https://api.getgist.com/contacts"
      stub_request(:post, url).to_return(status: 201, body: JSON.generate("contact" => { "id" => 7 }))

      result = transport.request(:post, "/contacts", body: { email: "a@example.com" })

      expect(result).to eq("contact" => { "id" => 7 })
      expect(
        a_request(:post, url)
          .with(
            body: JSON.generate(email: "a@example.com"),
            headers: { "Content-Type" => "application/json" }
          )
      ).to have_been_made.once
    end

    it "sends a JSON body on PATCH" do
      url = "https://api.getgist.com/contacts/7"
      stub_request(:patch, url).to_return(status: 200, body: JSON.generate("contact" => { "id" => 7 }))

      result = transport.request(:patch, "/contacts/7", body: { name: "Ada" })

      expect(result).to eq("contact" => { "id" => 7 })
      expect(
        a_request(:patch, url).with(
          body: JSON.generate(name: "Ada"),
          headers: { "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
    end

    it "sends a JSON body on DELETE" do
      url = "https://api.getgist.com/contacts"
      stub_request(:delete, url).to_return(status: 200, body: "")

      result = transport.request(:delete, "/contacts", body: { ids: [1, 2] })

      expect(result).to be_nil
      expect(
        a_request(:delete, url).with(
          body: JSON.generate(ids: [1, 2]),
          headers: { "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
    end

    it "returns nil for empty or whitespace-only 2xx bodies" do
      stub_request(:get, "https://api.getgist.com/empty").to_return(status: 200, body: "")
      stub_request(:get, "https://api.getgist.com/blank").to_return(status: 204, body: " \n ")

      expect(transport.request(:get, "/empty")).to be_nil
      expect(transport.request(:get, "/blank")).to be_nil
    end

    it "raises ApiError for invalid JSON in a 2xx response" do
      url = "https://api.getgist.com/html"
      stub_request(:get, url).to_return(status: 200, body: "<html>", headers: { "X-Trace" => "abc" })

      expect { transport.request(:get, "/html") }.to raise_error(GistAPI::ApiError) do |error|
        expect(error).to be_instance_of(GistAPI::ApiError)
        expect(error.message).to eq("Invalid JSON in response (HTTP 200)")
        expect(error.status).to eq(200)
        expect(error.headers).to include("x-trace" => "abc")
        expect(error.body).to eq("<html>")
        expect(error.errors).to eq([])
        expect(error.code).to be_nil
      end
      expect(a_request(:get, url)).to have_been_made.once
      expect(pauses).to eq([])
    end

    it "raises the mapped error for a non-2xx response" do
      body = JSON.generate(
        "errors" => [{ "code" => "not_found", "message" => "Team not found", "field" => nil, "value" => nil }]
      )
      stub_request(:get, "https://api.getgist.com/teams/9").to_return(status: 404, body: body)

      expect { transport.request(:get, "/teams/9") }.to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Team not found")
        expect(error.errors).to eq(
          [{ "code" => "not_found", "message" => "Team not found", "field" => nil, "value" => nil }]
        )
      end
      expect(pauses).to eq([])
    end
  end

  describe "#get_link" do
    it "requests another host's link against base_url and never contacts the link host" do
      stub_request(:get, "https://api.getgist.com/teams?page=2").to_return(
        status: 200,
        body: JSON.generate("teams" => [{ "id" => 2 }])
      )

      result = transport.get_link("https://evil.example/teams?page=2")

      expect(result).to eq("teams" => [{ "id" => 2 }])
      expect(a_request(:get, "https://api.getgist.com/teams?page=2")).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://evil\.example/})).not_to have_been_made
    end

    context "when base_url has a path prefix" do
      let(:base_url) { "https://x.test/api" }

      it "strips the base path prefix from the link path" do
        stub_request(:get, "https://x.test/api/teams?page=2").to_return(
          status: 200,
          body: JSON.generate("teams" => [{ "id" => 2 }])
        )

        result = transport.get_link("https://x.test/api/teams?page=2")

        expect(result).to eq("teams" => [{ "id" => 2 }])
        expect(a_request(:get, "https://x.test/api/teams?page=2")).to have_been_made.once
      end
    end
  end

  describe "retries" do
    it "retries a 429 on POST after one pause" do
      url = "https://api.getgist.com/contacts"
      stub_request(:post, url)
        .to_return(status: 429, body: JSON.generate("message" => "Slow down"))
        .then.to_return(status: 200, body: JSON.generate("ok" => true))

      result = transport.request(:post, "/contacts", body: { email: "a@example.com" })

      expect(result).to eq("ok" => true)
      expect(pauses).to eq([1])
      expect(
        a_request(:post, url).with(body: JSON.generate(email: "a@example.com"))
      ).to have_been_made.twice
    end

    it "waits until reset_at for a 429 with x-ratelimit-reset" do
      url = "https://api.getgist.com/contacts"
      reset_epoch = (Time.now + 5).to_i
      stub_request(:get, url)
        .to_return(
          status: 429,
          body: JSON.generate("message" => "Slow down"),
          headers: { "X-RateLimit-Reset" => reset_epoch.to_s }
        )
        .then.to_return(status: 200, body: "{}")

      transport.request(:get, "/contacts")

      expect(pauses.length).to eq(1)
      expect(pauses.first).to be_within(1.0).of(5.0)
    end

    it "clamps a 429 reset wait to at most 10 seconds" do
      url = "https://api.getgist.com/contacts"
      reset_epoch = (Time.now + 60).to_i
      stub_request(:get, url)
        .to_return(
          status: 429,
          body: JSON.generate("message" => "Slow down"),
          headers: { "X-RateLimit-Reset" => reset_epoch.to_s }
        )
        .then.to_return(status: 200, body: "{}")

      transport.request(:get, "/contacts")

      expect(pauses).to eq([10])
    end

    it "clamps a 429 reset wait in the past to zero" do
      url = "https://api.getgist.com/contacts"
      reset_epoch = (Time.now - 30).to_i
      stub_request(:get, url)
        .to_return(
          status: 429,
          body: JSON.generate("message" => "Slow down"),
          headers: { "X-RateLimit-Reset" => reset_epoch.to_s }
        )
        .then.to_return(status: 200, body: "{}")

      transport.request(:get, "/contacts")

      expect(pauses).to eq([0])
    end

    it "uses exponential backoff for a 429 without x-ratelimit-reset" do
      url = "https://api.getgist.com/contacts"
      stub_request(:get, url)
        .to_return(status: 429, body: JSON.generate("message" => "Slow down"))
        .then.to_return(status: 429, body: JSON.generate("message" => "Slow down"))
        .then.to_return(status: 200, body: "{}")

      transport.request(:get, "/contacts")

      expect(pauses).to eq([1, 2])
      expect(a_request(:get, url)).to have_been_made.times(3)
    end

    it "retries a 503 on GET and succeeds" do
      url = "https://api.getgist.com/teams"
      stub_request(:get, url)
        .to_return(status: 503, body: JSON.generate("status" => "error", "errors" => "Unavailable"))
        .then.to_return(status: 200, body: JSON.generate("teams" => []))

      result = transport.request(:get, "/teams")

      expect(result).to eq("teams" => [])
      expect(pauses.length).to eq(1)
      expect(pauses.first).to be_between(0.5, 0.625)
      expect(a_request(:get, url)).to have_been_made.twice
    end

    it "retries 502, 503 and 504 on GET with the same backoff" do
      [502, 503, 504].each do |status|
        url = "https://api.getgist.com/retry-#{status}"
        stub_request(:get, url)
          .to_return(status: status, body: "")
          .then.to_return(status: 200, body: "{}")

        expect(transport.request(:get, "/retry-#{status}")).to eq({})
      end

      expect(pauses.length).to eq(3)
      expect(pauses).to all(be_between(0.5, 0.625))
    end

    it "does not retry a 503 on POST" do
      url = "https://api.getgist.com/contacts"
      stub_request(:post, url).to_return(
        status: 503,
        body: JSON.generate("status" => "error", "errors" => "Unavailable")
      )

      expect { transport.request(:post, "/contacts", body: {}) }.to raise_error(GistAPI::ServerError) do |error|
        expect(error.status).to eq(503)
        expect(error.message).to eq("Unavailable")
      end
      expect(pauses).to eq([])
      expect(a_request(:post, url)).to have_been_made.once
    end

    it "retries Net::ReadTimeout on GET and succeeds" do
      url = "https://api.getgist.com/teams"
      stub_request(:get, url)
        .to_raise(Net::ReadTimeout)
        .then.to_return(status: 200, body: JSON.generate("teams" => []))

      result = transport.request(:get, "/teams")

      expect(result).to eq("teams" => [])
      expect(pauses.length).to eq(1)
      expect(pauses.first).to be_between(0.5, 0.625)
      expect(a_request(:get, url)).to have_been_made.twice
    end

    it "raises ConnectionError immediately for Net::ReadTimeout on POST" do
      url = "https://api.getgist.com/contacts"
      stub_request(:post, url).to_raise(Net::ReadTimeout)

      expect { transport.request(:post, "/contacts", body: {}) }.to raise_error(GistAPI::ConnectionError) do |error|
        expect(error.cause).to be_a(Net::ReadTimeout)
        expect(error.message).to eq("#{error.cause.class}: #{error.cause.message}")
        expect(error.message).to start_with("Net::ReadTimeout: ")
      end
      expect(pauses).to eq([])
      expect(a_request(:post, url)).to have_been_made.once
    end

    it "retries Net::OpenTimeout on POST" do
      url = "https://api.getgist.com/contacts"
      stub_request(:post, url)
        .to_raise(Net::OpenTimeout)
        .then.to_return(status: 200, body: JSON.generate("ok" => true))

      result = transport.request(:post, "/contacts", body: {})

      expect(result).to eq("ok" => true)
      expect(pauses.length).to eq(1)
      expect(pauses.first).to be_between(0.5, 0.625)
      expect(a_request(:post, url)).to have_been_made.twice
    end

    it "does not retry OpenSSL::SSL::SSLError and wraps it as ConnectionError" do
      url = "https://api.getgist.com/teams"
      stub_request(:get, url).to_raise(OpenSSL::SSL::SSLError.new("certificate verify failed"))

      expect { transport.request(:get, "/teams") }.to raise_error(GistAPI::ConnectionError) do |error|
        expect(error.cause).to be_a(OpenSSL::SSL::SSLError)
        expect(error.message).to eq("OpenSSL::SSL::SSLError: certificate verify failed")
      end
      expect(pauses).to eq([])
      expect(a_request(:get, url)).to have_been_made.once
    end

    it "never pauses when max_retries is 0" do
      transport = described_class.new(
        access_token: "tok",
        base_url: base_url,
        open_timeout: 5,
        read_timeout: 30,
        max_retries: 0
      )
      url = "https://api.getgist.com/teams"
      stub_request(:get, url).to_return(status: 503, body: "")

      expect { transport.request(:get, "/teams") }.to raise_error(GistAPI::ServerError)
      expect(pauses).to eq([])
      expect(a_request(:get, url)).to have_been_made.once
    end

    it "raises the last error after exhausting retries and makes max_retries + 1 requests" do
      url = "https://api.getgist.com/teams"
      stub_request(:get, url).to_return(
        status: 503,
        body: JSON.generate("status" => "error", "errors" => "Still unavailable")
      )

      expect { transport.request(:get, "/teams") }.to raise_error(GistAPI::ServerError) do |error|
        expect(error.message).to eq("Still unavailable")
      end
      expect(pauses.length).to eq(2)
      expect(a_request(:get, url)).to have_been_made.times(3)
    end

    it "wraps the last network error after exhausting retries" do
      url = "https://api.getgist.com/teams"
      stub_request(:get, url).to_raise(Net::ReadTimeout)

      expect { transport.request(:get, "/teams") }.to raise_error(GistAPI::ConnectionError) do |error|
        expect(error.cause).to be_a(Net::ReadTimeout)
      end
      expect(pauses.length).to eq(2)
      expect(a_request(:get, url)).to have_been_made.times(3)
    end

    it "does not retry a 500 on GET" do
      url = "https://api.getgist.com/teams"
      stub_request(:get, url).to_return(status: 500, body: JSON.generate("error" => "Something went wrong"))

      expect { transport.request(:get, "/teams") }.to raise_error(GistAPI::ServerError) do |error|
        expect(error.message).to eq("Something went wrong")
      end
      expect(pauses).to eq([])
      expect(a_request(:get, url)).to have_been_made.once
    end

    it "wraps a timeout with its cause as ConnectionError" do
      url = "https://api.getgist.com/teams"
      stub_request(:get, url).to_timeout

      expect { transport.request(:get, "/teams") }.to raise_error(GistAPI::ConnectionError) do |error|
        expect(error.cause).to be_a(Net::OpenTimeout)
      end
      expect(pauses.length).to eq(2)
      expect(a_request(:get, url)).to have_been_made.times(3)
    end
  end
end
