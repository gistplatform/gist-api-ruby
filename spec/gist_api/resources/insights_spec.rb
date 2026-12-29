# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Insights do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:insight) do
    {
      "id" => 42,
      "origin" => "external",
      "quote" => "Export all results",
      "kind" => "asked",
      "said_at" => "2026-12-01T09:00:00.000Z",
      "source_name" => "Requests",
      "source_url" => "https://example.org/cases/12",
      "external_id" => "case-12",
      "conversation_id" => nil,
      "message_id" => nil,
      "quote_start" => nil,
      "quote_length" => nil,
      "idea_id" => 7,
      "contact_id" => 9,
      "found_by_ai" => false
    }
  end
  let(:native_insight) do
    {
      "id" => 43,
      "origin" => "gist",
      "quote" => "Export",
      "kind" => "asked",
      "said_at" => "2026-12-02T10:00:00.000Z",
      "source_name" => nil,
      "source_url" => nil,
      "external_id" => nil,
      "conversation_id" => 42,
      "message_id" => 7,
      "quote_start" => 0,
      "quote_length" => 6,
      "idea_id" => 7,
      "contact_id" => 9,
      "found_by_ai" => false
    }
  end
  let(:second_insight) do
    insight.merge("id" => 44, "quote" => "Export selected rows")
  end

  describe "#list" do
    it "sends filters and paging and returns an insights List" do
      url = "https://api.getgist.com/insights?q=Export+report&origin=external" \
            "&source_name=Support+call&kind=asked&idea_id=7&page=2&per_page=20"
      page = { "first" => url, "last" => url }
      stub_request(:get, url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(
          status: 200,
          body: JSON.generate("insights" => [insight], "total_count" => 1, "pages" => page)
        )

      list = client.insights.list(
        q: "Export report", origin: "external", source_name: "Support call",
        kind: "asked", idea_id: 7, page: 2, per_page: 20
      )

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([insight])
      expect(list.pages).to eq(page)
      expect(list.next_page?).to be(false)
      expect(
        a_request(:get, url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.once
      expect(
        a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
    end

    it "applies date filters across next_page and keeps total_count on the wire" do
      first_url = "https://api.getgist.com/insights?from=2026-01-01&to=2026-02-01&page=1&per_page=1"
      next_url = "https://api.getgist.com/insights?from=2026-01-01&to=2026-02-01&page=2&per_page=1"
      pages = { "first" => first_url, "next" => next_url, "last" => next_url }
      stub_request(:get, first_url).to_return(
        status: 200,
        body: JSON.generate("insights" => [insight], "total_count" => 2, "pages" => pages)
      )
      stub_request(:get, next_url).to_return(
        status: 200,
        body: JSON.generate("insights" => [second_insight], "total_count" => 2, "pages" => {})
      )

      first_page = client.insights.list(
        from: "2026-01-01", to: "2026-02-01", page: 1, per_page: 1
      )

      expect(first_page.to_a).to eq([insight])
      expect(first_page.pages).to eq(pages)
      expect(first_page.next_page?).to be(true)
      expect(first_page).not_to respond_to(:total_count)
      expect(a_request(:get, next_url)).not_to have_been_made

      last_page = first_page.next_page

      expect(last_page).to be_a(GistAPI::List)
      expect(last_page.to_a).to eq([second_insight])
      expect(last_page.pages).to eq({})
      expect(last_page.next_page?).to be(false)
      expect(last_page.next_page).to be_nil
      expect(a_request(:get, first_url)).to have_been_made.once
      expect(a_request(:get, next_url)).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.twice
    end
  end

  describe "#find" do
    it "fetches an insight by id and unwraps the insight envelope" do
      url = "https://api.getgist.com/insights/42"
      stub_request(:get, url).to_return(
        status: 200,
        body: JSON.generate("insight" => insight, "extra" => "ignored")
      )

      result = client.insights.find(42)

      expect(result).to eq(insight)
      expect(result["idea_id"]).to eq(7)
      expect(result["contact_id"]).to eq(9)
      expect(result["found_by_ai"]).to be(false)
      expect(result["source_url"]).to eq("https://example.org/cases/12")
      expect(
        a_request(:get, url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.once
      expect(
        a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
    end

    it "allows read-only keys and surfaces permission denial" do
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      oauth = GistAPI::Client.new(access_token: "oauth-no-insights")
      readonly_url = "https://api.getgist.com/insights/42"
      denied_url = "https://api.getgist.com/insights/43"
      forbidden = {
        "errors" => [{ "code" => "action_forbidden", "message" => "Feedback access denied" }]
      }
      stub_request(:get, readonly_url)
        .with(headers: { "Authorization" => "Bearer sk-gist-read-only" })
        .to_return(status: 200, body: JSON.generate("insight" => insight))
      stub_request(:get, denied_url)
        .with(headers: { "Authorization" => "Bearer oauth-no-insights" })
        .to_return(status: 403, body: JSON.generate(forbidden))

      expect(readonly.insights.find(42)).to eq(insight)
      expect { oauth.insights.find(43) }.to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("Feedback access denied")
      end

      expect(
        a_request(:get, readonly_url)
          .with(headers: { "Authorization" => "Bearer sk-gist-read-only" })
      ).to have_been_made.once
      expect(
        a_request(:get, denied_url)
          .with(headers: { "Authorization" => "Bearer oauth-no-insights" })
      ).to have_been_made.once
      [readonly_url, denied_url].each do |url|
        expect(
          a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
        ).to have_been_made.once
      end
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.twice
    end
  end

  describe "#create" do
    it "captures external evidence and unwraps the insight envelope" do
      url = "https://api.getgist.com/insights"
      attrs = {
        "origin" => "external",
        "kind" => "asked",
        "quote" => "Export all results",
        "said_at" => "2026-12-01T09:00:00Z",
        "source_name" => "Requests",
        "source_url" => "https://example.org/cases/12",
        "external_id" => "case-12",
        "idea_id" => 7,
        "contact_id" => 9,
        "request_id" => "case-12"
      }
      stub_request(:post, url)
        .with(
          body: JSON.generate(attrs),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate("insight" => insight))

      result = client.insights.create(attrs)

      expect(result).to eq(insight)
      expect(attrs).to eq(
        "origin" => "external", "kind" => "asked", "quote" => "Export all results",
        "said_at" => "2026-12-01T09:00:00Z", "source_name" => "Requests",
        "source_url" => "https://example.org/cases/12", "external_id" => "case-12",
        "idea_id" => 7, "contact_id" => 9, "request_id" => "case-12"
      )
      expect(
        a_request(:post, url).with(
          body: JSON.generate(attrs),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/insights\?})).not_to have_been_made
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end

    it "captures a Gist quote with zero offsets and surfaces disabled external capture and request_id conflicts" do
      url = "https://api.getgist.com/insights"
      headers = { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
      gist_attrs = {
        "origin" => "gist",
        "conversation_id" => 42,
        "message_id" => 7,
        "quote" => "Export",
        "quote_start" => 0,
        "quote_length" => 6,
        "kind" => "asked",
        "idea_id" => 7,
        "request_id" => "gist-1"
      }
      conflict_attrs = gist_attrs.merge("kind" => "struggled")
      disabled_attrs = {
        "origin" => "external",
        "kind" => "asked",
        "quote" => "Export",
        "said_at" => "2026-12-01T09:00:00Z",
        "request_id" => "disabled-1"
      }
      conflict = {
        "errors" => [
          {
            "code" => "not_unique", "field" => "request_id", "value" => nil,
            "message" => "Request already used"
          }
        ]
      }
      disabled = {
        "errors" => [
          { "code" => "not_found", "field" => nil, "value" => nil, "message" => "Couldn't find Insight" }
        ]
      }
      stub_request(:post, url)
        .with(body: JSON.generate(gist_attrs), headers: headers)
        .to_return(status: 200, body: JSON.generate("insight" => native_insight))
      stub_request(:post, url)
        .with(body: JSON.generate(conflict_attrs), headers: headers)
        .to_return(status: 409, body: JSON.generate(conflict))
      stub_request(:post, url)
        .with(body: JSON.generate(disabled_attrs), headers: headers)
        .to_return(status: 404, body: JSON.generate(disabled))
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)

      result = client.insights.create(gist_attrs)

      expect(result).to eq(native_insight)
      expect(result["quote"]).to eq("Export")
      expect(result["quote_start"]).to eq(0)
      expect(result["quote_length"]).to eq(6)
      expect(gist_attrs).to eq(
        "origin" => "gist", "conversation_id" => 42, "message_id" => 7, "quote" => "Export",
        "quote_start" => 0, "quote_length" => 6, "kind" => "asked", "idea_id" => 7,
        "request_id" => "gist-1"
      )
      expect { retrying.insights.create(conflict_attrs) }
        .to raise_error(GistAPI::ApiError) do |error|
        expect(error.class).to eq(GistAPI::ApiError)
        expect(error.status).to eq(409)
        expect(error.code).to eq("not_unique")
        expect(error.message).to eq("Request already used")
        expect(error.errors).to eq(conflict["errors"])
      end
      expect(conflict_attrs).to eq(gist_attrs.merge("kind" => "struggled"))
      expect { client.insights.create(disabled_attrs) }
        .to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Insight")
      end
      expect(disabled_attrs).to eq(
        "origin" => "external", "kind" => "asked", "quote" => "Export",
        "said_at" => "2026-12-01T09:00:00Z", "request_id" => "disabled-1"
      )
      expect(
        a_request(:post, url).with do |request|
          request.body == JSON.generate(gist_attrs) &&
            JSON.parse(request.body).values_at("quote", "quote_start", "quote_length", "request_id") ==
              ["Export", 0, 6, "gist-1"] &&
            request.headers["Authorization"] == "Bearer tok" &&
            request.headers["Content-Type"] == "application/json"
        end
      ).to have_been_made.once
      [conflict_attrs, disabled_attrs].each do |payload|
        expect(
          a_request(:post, url).with(body: JSON.generate(payload), headers: headers)
        ).to have_been_made.once
      end
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(3)
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end
  end

  describe "#update" do
    it "patches external insight fields and unwraps the insight envelope" do
      url = "https://api.getgist.com/insights/42"
      attrs = {
        "kind" => "struggled",
        "quote" => "Export all rows",
        "said_at" => "2026-12-02T10:00:00Z",
        "source_name" => "Support call",
        "source_url" => "https://example.org/cases/13",
        "external_id" => "case-13",
        "contact_id" => 9,
        "idea_id" => 8
      }
      updated = insight.merge(
        "kind" => "struggled", "quote" => "Export all rows",
        "said_at" => "2026-12-02T10:00:00.000Z", "source_name" => "Support call",
        "source_url" => "https://example.org/cases/13", "external_id" => "case-13",
        "contact_id" => 9, "idea_id" => 8
      )
      stub_request(:patch, url)
        .with(
          body: JSON.generate(attrs),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate("insight" => updated))

      result = client.insights.update(42, attrs)

      expect(result).to eq(updated)
      expect(attrs).to eq(
        "kind" => "struggled", "quote" => "Export all rows", "said_at" => "2026-12-02T10:00:00Z",
        "source_name" => "Support call", "source_url" => "https://example.org/cases/13",
        "external_id" => "case-13", "contact_id" => 9, "idea_id" => 8
      )
      expect(
        a_request(:patch, url).with(
          body: JSON.generate(attrs),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/insights/42\?})).not_to have_been_made
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end

    it "preserves explicit null idea and source URL" do
      url = "https://api.getgist.com/insights/42"
      attrs = { "idea_id" => nil, "source_url" => nil }
      cleared = insight.merge("idea_id" => nil, "source_url" => nil)
      stub_request(:patch, url)
        .with(
          body: JSON.generate(attrs),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate("insight" => cleared))

      result = client.insights.update(42, attrs)

      expect(result).to eq(cleared)
      expect(result["idea_id"]).to be_nil
      expect(result["source_url"]).to be_nil
      expect(attrs).to eq("idea_id" => nil, "source_url" => nil)
      expect(
        a_request(:patch, url).with do |request|
          request.body == "{\"idea_id\":null,\"source_url\":null}" &&
            request.headers["Authorization"] == "Bearer tok" &&
            request.headers["Content-Type"] == "application/json"
        end
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/insights/42\?})).not_to have_been_made
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end
  end

  describe "validation, permissions and retries" do
    it "exposes a stable insights resource without leaking credentials" do
      expect(client.insights).to be_a(described_class)
      expect(client.insights).to be(client.insights)
      expect(client.inspect).not_to include("tok")
    end

    it "rejects invalid ids and non-hash attributes before any request" do
      [nil, "", " ", ".", ".."].each do |invalid|
        message = [nil, "", " "].include?(invalid) ? "id is required" : "id is invalid"
        expect { client.insights.find(invalid) }.to raise_error(ArgumentError, message)
        expect { client.insights.update(invalid, kind: "asked") }.to raise_error(ArgumentError, message)
        request_message = [nil, "", " "].include?(invalid) ? "request_id is required" : "request_id is invalid"
        expect { client.insights.extraction(invalid) }.to raise_error(ArgumentError, request_message)
      end
      expect { client.insights.create("bad") }.to raise_error(ArgumentError, "attributes must be a Hash")
      expect { client.insights.update(42, "bad") }.to raise_error(ArgumentError, "attributes must be a Hash")
      expect { client.insights.extract("bad") }.to raise_error(ArgumentError, "attributes must be a Hash")
      expect { client.insights.update(".", "bad") }.to raise_error(ArgumentError, "id is invalid")
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end

    it "percent-encodes insight path segments once" do
      url = "https://api.getgist.com/insights/a%2Fb%20%2B%40"
      stub_request(:get, url).to_return(status: 200, body: JSON.generate("insight" => insight))
      stub_request(:patch, url)
        .with(body: JSON.generate("kind" => "asked"))
        .to_return(status: 200, body: JSON.generate("insight" => insight))

      expect(client.insights.find("a/b +@")).to eq(insight)
      expect(client.insights.update("a/b +@", kind: "asked")).to eq(insight)

      expect(a_request(:get, url)).to have_been_made.once
      expect(a_request(:patch, url)).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.twice
    end

    it "merges positional attributes with keyword overrides without mutating caller maps" do
      create_url = "https://api.getgist.com/insights"
      update_url = "https://api.getgist.com/insights/42"
      create_attrs = {
        "quote" => "Old",
        "origin" => "external",
        "kind" => "asked",
        "said_at" => "2026-12-01T09:00:00Z",
        "source_url" => "https://example.org/old"
      }
      create_body = {
        "quote" => "New",
        "origin" => "external",
        "kind" => "asked",
        "said_at" => "2026-12-01T09:00:00Z",
        "source_url" => nil
      }
      update_attrs = { "kind" => "asked", "idea_id" => 7 }
      update_body = { "kind" => "struggled", "idea_id" => nil }
      stub_request(:post, create_url)
        .with(body: JSON.generate(create_body))
        .to_return(status: 200, body: JSON.generate("insight" => insight))
      stub_request(:patch, update_url)
        .with(body: JSON.generate(update_body))
        .to_return(status: 200, body: JSON.generate("insight" => insight))

      expect(client.insights.create(create_attrs, quote: "New", source_url: nil)).to eq(insight)
      expect(client.insights.update(42, update_attrs, kind: "struggled", idea_id: nil)).to eq(insight)

      expect(create_attrs).to eq(
        "quote" => "Old", "origin" => "external", "kind" => "asked",
        "said_at" => "2026-12-01T09:00:00Z", "source_url" => "https://example.org/old"
      )
      expect(update_attrs).to eq("kind" => "asked", "idea_id" => 7)
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.twice
    end

    it "maps authentication, read-only, permission, validation, not-found and HTTP 200 failures" do
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      oauth = GistAPI::Client.new(access_token: "oauth-read-ideas")
      base = "https://api.getgist.com"
      auth_error = {
        "errors" => [
          { "code" => "authentication_failed", "message" => "Access token is missing in the request" }
        ]
      }
      read_only_error = {
        "errors" => [{ "code" => "action_forbidden", "message" => "This API key is read only" }]
      }
      forbidden = {
        "errors" => [{ "code" => "action_forbidden", "message" => "Feedback access denied" }]
      }
      not_found = {
        "errors" => [
          { "code" => "not_found", "field" => nil, "value" => nil, "message" => "Couldn't find Insight" }
        ]
      }
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }]
      }
      shared_errors = { "errors" => ["Something went wrong. Please try again later."] }
      create_payload = {
        "origin" => "external", "kind" => "asked", "quote" => "Export",
        "said_at" => "2026-12-01T09:00:00Z"
      }
      nested_payload = create_payload.merge("metadata" => { "private" => true })
      update_payload = { "source_url" => nil }
      invalid_update_payload = { "origin" => "gist" }
      stub_request(:get, "#{base}/insights").to_return(status: 401, body: JSON.generate(auth_error))
      stub_request(:post, "#{base}/insights")
        .with(
          body: JSON.generate(create_payload),
          headers: { "Authorization" => "Bearer sk-gist-read-only" }
        )
        .to_return(status: 403, body: JSON.generate(read_only_error))
      stub_request(:patch, "#{base}/insights/42")
        .with(
          body: JSON.generate(update_payload),
          headers: { "Authorization" => "Bearer sk-gist-read-only" }
        )
        .to_return(status: 403, body: JSON.generate(read_only_error))
      stub_request(:get, "#{base}/insights/43")
        .with(headers: { "Authorization" => "Bearer oauth-read-ideas" })
        .to_return(status: 403, body: JSON.generate(forbidden))
      stub_request(:get, "#{base}/insights/44").to_return(status: 404, body: JSON.generate(not_found))
      stub_request(:get, "#{base}/insights?page=0").to_return(status: 422, body: JSON.generate(invalid))
      stub_request(:post, "#{base}/insights")
        .with(body: JSON.generate(nested_payload))
        .to_return(status: 422, body: JSON.generate(invalid))
      stub_request(:patch, "#{base}/insights/45")
        .with(body: JSON.generate(invalid_update_payload))
        .to_return(status: 422, body: JSON.generate(invalid))
      stub_request(:get, "#{base}/insights?q=error200")
        .to_return(status: 200, body: JSON.generate(shared_errors))
      stub_request(:get, "#{base}/insights/46")
        .to_return(status: 200, body: JSON.generate(shared_errors))

      expect { client.insights.list }.to raise_error(GistAPI::AuthenticationError) do |error|
        expect(error.status).to eq(401)
        expect(error.code).to eq("authentication_failed")
        expect(error.message).to eq("Access token is missing in the request")
      end
      expect { readonly.insights.create(create_payload) }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("This API key is read only")
      end
      expect { readonly.insights.update(42, update_payload) }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("This API key is read only")
      end
      expect { oauth.insights.find(43) }.to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("Feedback access denied")
      end
      expect { client.insights.find(44) }.to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Insight")
      end
      expect { client.insights.list(page: 0) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      expect { client.insights.create(nested_payload) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      expect(nested_payload).to eq(create_payload.merge("metadata" => { "private" => true }))
      expect { client.insights.update(45, invalid_update_payload) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      expect { client.insights.list(q: "error200") }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(200)
        expect(error.message).to eq("Something went wrong. Please try again later.")
      end
      expect { client.insights.find(46) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(200)
        expect(error.message).to eq("Something went wrong. Please try again later.")
      end

      expect(a_request(:get, "#{base}/insights")).to have_been_made.once
      expect(
        a_request(:post, "#{base}/insights")
          .with(body: JSON.generate(create_payload), headers: { "Authorization" => "Bearer sk-gist-read-only" })
      ).to have_been_made.once
      expect(
        a_request(:patch, "#{base}/insights/42")
          .with(body: JSON.generate(update_payload), headers: { "Authorization" => "Bearer sk-gist-read-only" })
      ).to have_been_made.once
      expect(a_request(:get, "#{base}/insights/43")).to have_been_made.once
      expect(a_request(:get, "#{base}/insights/44")).to have_been_made.once
      expect(a_request(:get, "#{base}/insights?page=0")).to have_been_made.once
      expect(
        a_request(:post, "#{base}/insights").with(body: JSON.generate(nested_payload))
      ).to have_been_made.once
      expect(
        a_request(:patch, "#{base}/insights/45").with(body: JSON.generate(invalid_update_payload))
      ).to have_been_made.once
      expect(a_request(:get, "#{base}/insights?q=error200")).to have_been_made.once
      expect(a_request(:get, "#{base}/insights/46")).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(10)
    end

    it "retries GET list and 429 writes without replaying ambiguous writes" do
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      base = "https://api.getgist.com"
      list_url = "#{base}/insights?q=retry"
      create_url = "#{base}/insights"
      update_url = "#{base}/insights/42"
      timeout_url = "#{base}/insights/43"
      rate_limit = { "message" => "Too many requests" }
      unavailable = { "status" => "error", "errors" => "Unavailable" }
      retry_create_payload = {
        "origin" => "external", "kind" => "asked", "quote" => "Export",
        "said_at" => "2026-12-01T09:00:00Z", "request_id" => "retry-1"
      }
      failed_create_payload = retry_create_payload.merge("request_id" => "fail-1", "quote" => "Lost")
      update_payload = { "idea_id" => nil, "source_url" => nil }
      timeout_payload = { "kind" => "struggled" }
      cleared = insight.merge("idea_id" => nil, "source_url" => nil)
      stub_request(:get, list_url)
        .to_return(status: 503, body: JSON.generate(unavailable))
        .then.to_return(
          status: 200,
          body: JSON.generate("insights" => [insight], "total_count" => 1, "pages" => {})
        )
      stub_request(:post, create_url)
        .with(body: JSON.generate(retry_create_payload))
        .to_return(status: 429, body: JSON.generate(rate_limit))
        .then.to_return(status: 200, body: JSON.generate("insight" => insight))
      stub_request(:patch, update_url)
        .with(body: JSON.generate(update_payload))
        .to_return(status: 429, body: JSON.generate(rate_limit))
        .then.to_return(status: 200, body: JSON.generate("insight" => cleared))
      stub_request(:post, create_url)
        .with(body: JSON.generate(failed_create_payload))
        .to_return(status: 503, body: JSON.generate(unavailable))
      stub_request(:patch, timeout_url)
        .with(body: JSON.generate(timeout_payload))
        .to_raise(Net::ReadTimeout)

      list = retrying.insights.list(q: "retry")

      expect(list.to_a).to eq([insight])
      expect(retrying.insights.create(retry_create_payload)).to eq(insight)
      expect(retrying.insights.update(42, update_payload)).to eq(cleared)
      expect { retrying.insights.create(failed_create_payload) }
        .to raise_error(GistAPI::ServerError) do |error|
        expect(error.status).to eq(503)
        expect(error.message).to eq("Unavailable")
      end
      expect { retrying.insights.update(43, timeout_payload) }
        .to raise_error(GistAPI::ConnectionError) do |error|
        expect(error.cause).to be_a(Net::ReadTimeout)
      end

      expect(a_request(:get, list_url)).to have_been_made.twice
      expect(
        a_request(:post, create_url).with(body: JSON.generate(retry_create_payload))
      ).to have_been_made.twice
      expect(
        a_request(:patch, update_url).with(body: JSON.generate(update_payload))
      ).to have_been_made.twice
      expect(
        a_request(:post, create_url).with(body: JSON.generate(failed_create_payload))
      ).to have_been_made.once
      expect(
        a_request(:patch, timeout_url).with(body: JSON.generate(timeout_payload))
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(8)
    end
  end

  describe "#extract" do
    it "submits confirmed ordered transcript and unwraps the queued extraction without polling" do
      url = "https://api.getgist.com/insights/extractions"
      attrs = {
        "request_id" => "interview-42",
        "confirm" => true,
        "messages" => [
          { "from" => "teammate", "text" => "We export every Friday." },
          { "from" => "customer", "text" => "Need a calendar for me@example.org" },
          { "from" => "assistant", "text" => "I can share a sample." }
        ]
      }
      original = JSON.parse(JSON.generate(attrs))
      queued = { "status" => "queued" }
      stub_request(:post, url)
        .with(
          body: JSON.generate(attrs),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate("extraction" => queued))

      result = client.insights.extract(attrs)

      expect(result).to eq(queued)
      expect(attrs).to eq(original)
      expect(
        a_request(:post, url).with do |request|
          payload = JSON.parse(request.body)
          payload["messages"].map { |message| message.values_at("from", "text") } ==
            [
              ["teammate", "We export every Friday."],
              ["customer", "Need a calendar for me@example.org"],
              ["assistant", "I can share a sample."]
            ] &&
            payload["request_id"] == "interview-42" &&
            payload["confirm"] == true &&
            request.headers["Authorization"] == "Bearer tok" &&
            request.headers["Content-Type"] == "application/json"
        end
      ).to have_been_made.once
      expect(
        a_request(:any, %r{\Ahttps://api\.getgist\.com/insights/extractions\?})
      ).not_to have_been_made
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end

    it "keeps confirmation and caller request ID explicit and surfaces errors and retries without leaks" do
      url = "https://api.getgist.com/insights/extractions"
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      marker = "Need a calendar for me@example.org"
      messages = [
        { "from" => "teammate", "text" => "We export every Friday." },
        { "from" => "customer", "text" => marker }
      ]
      original_messages = JSON.parse(JSON.generate(messages))
      missing_confirm = { "request_id" => "interview-43", "messages" => messages }
      false_confirm = { "request_id" => "interview-44", "confirm" => false, "messages" => messages }
      no_request_id = { "confirm" => true, "messages" => messages }
      valid_attrs = { "request_id" => "interview-45", "confirm" => true, "messages" => messages }
      conflict_attrs = {
        "request_id" => "interview-45",
        "confirm" => true,
        "messages" => [{ "from" => "customer", "text" => "Other transcript" }]
      }
      retry_attrs = { "request_id" => "retry-1", "confirm" => true, "messages" => messages }
      failed_attrs = { "request_id" => "fail-1", "confirm" => true, "messages" => messages }
      timeout_attrs = { "request_id" => "timeout-1", "confirm" => true, "messages" => messages }
      invalid = { "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }] }
      readonly_error = {
        "errors" => [{ "code" => "action_forbidden", "message" => "This API key is read only" }]
      }
      conflict = {
        "errors" => [
          {
            "code" => "not_unique", "field" => "request_id", "value" => nil,
            "message" => "Request already used"
          }
        ]
      }
      unavailable = { "status" => "error", "errors" => "Unavailable" }
      completed = { "status" => "completed", "candidates" => [{ "quote" => "Need a calendar" }] }
      [missing_confirm, false_confirm, no_request_id].each do |payload|
        stub_request(:post, url)
          .with(body: JSON.generate(payload))
          .to_return(status: 422, body: JSON.generate(invalid))
      end
      stub_request(:post, url)
        .with(
          body: JSON.generate(valid_attrs),
          headers: { "Authorization" => "Bearer sk-gist-read-only" }
        )
        .to_return(status: 403, body: JSON.generate(readonly_error))
      stub_request(:post, url)
        .with(body: JSON.generate(conflict_attrs))
        .to_return(status: 409, body: JSON.generate(conflict))
      stub_request(:post, url)
        .with(body: JSON.generate(retry_attrs))
        .to_return(status: 429, body: JSON.generate("message" => "Too many requests"))
        .then.to_return(status: 200, body: JSON.generate("extraction" => completed))
      stub_request(:post, url)
        .with(body: JSON.generate(failed_attrs))
        .to_return(status: 503, body: JSON.generate(unavailable))
      stub_request(:post, url)
        .with(body: JSON.generate(timeout_attrs))
        .to_raise(Net::ReadTimeout)

      [missing_confirm, false_confirm, no_request_id].each do |payload|
        expect { client.insights.extract(payload) }
          .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("invalid_record")
          expect(error.message).to eq("Invalid Feedback parameters")
          expect(error.full_message).not_to include(marker, "tok", "sk-gist-read-only")
        end
      end
      expect { readonly.insights.extract(valid_attrs) }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("This API key is read only")
        expect(error.full_message).not_to include(marker, "sk-gist-read-only")
      end
      expect { retrying.insights.extract(conflict_attrs) }
        .to raise_error(GistAPI::ApiError) do |error|
        expect(error.class).to eq(GistAPI::ApiError)
        expect(error.status).to eq(409)
        expect(error.code).to eq("not_unique")
        expect(error.errors).to eq(conflict["errors"])
        expect(error.message).to eq("Request already used")
        expect(error.full_message).not_to include(marker)
      end
      expect(retrying.insights.extract(retry_attrs)).to eq(completed)
      expect { retrying.insights.extract(failed_attrs) }
        .to raise_error(GistAPI::ServerError) do |error|
        expect(error.status).to eq(503)
        expect(error.message).to eq("Unavailable")
        expect(error.full_message).not_to include(marker, "tok")
      end
      expect { retrying.insights.extract(timeout_attrs) }
        .to raise_error(GistAPI::ConnectionError) do |error|
        expect(error.cause).to be_a(Net::ReadTimeout)
        expect(error.full_message).not_to include(marker, "tok")
      end
      expect(messages).to eq(original_messages)
      expect([client.inspect, client.insights.inspect, readonly.inspect]).to all(satisfy do |text|
        !text.include?("tok") && !text.include?("sk-gist-read-only")
      end)
      [missing_confirm, false_confirm, no_request_id, conflict_attrs, failed_attrs, timeout_attrs].each do |payload|
        expect(
          a_request(:post, url).with(body: JSON.generate(payload))
        ).to have_been_made.once
      end
      expect(
        a_request(:post, url).with(
          body: JSON.generate(valid_attrs),
          headers: { "Authorization" => "Bearer sk-gist-read-only" }
        )
      ).to have_been_made.once
      expect(
        a_request(:post, url).with(body: JSON.generate(retry_attrs))
      ).to have_been_made.twice
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/insights/extractions\?})).not_to have_been_made
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(9)
    end
  end

  describe "#extraction" do
    it "fetches an extraction by opaque request ID in any state and unwraps the extraction envelope" do
      base = "https://api.getgist.com"
      opaque_url = "#{base}/insights/extractions/interview%2F42%20%2B%40%2Ev1"
      completed_url = "#{base}/insights/extractions/interview-42"
      failed_url = "#{base}/insights/extractions/failed-42"
      running = { "status" => "running", "candidates" => [] }
      completed = {
        "status" => "completed",
        "candidates" => [{ "quote" => "Need a calendar", "from" => "customer" }]
      }
      failed = { "status" => "failed", "error" => "outcome_unknown" }
      stub_request(:get, opaque_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 200, body: JSON.generate("extraction" => running))
      stub_request(:get, completed_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 200, body: JSON.generate("extraction" => completed))
      stub_request(:get, failed_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 200, body: JSON.generate("extraction" => failed))

      results = [
        client.insights.extraction("interview/42 +@.v1"),
        client.insights.extraction("interview-42"),
        client.insights.extraction("failed-42")
      ]

      expect(results).to eq([running, completed, failed])
      [opaque_url, completed_url, failed_url].each do |url|
        expect(
          a_request(:get, url).with(headers: { "Authorization" => "Bearer tok" })
        ).to have_been_made.once
        expect(
          a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
        ).to have_been_made.once
      end
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(3)
      expect(a_request(:post, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(
        a_request(:get, %r{\Ahttps://api\.getgist\.com/insights/extractions/.*\?})
      ).not_to have_been_made
    end

    it "scopes results to the same full key and surfaces permission, missing, validation and retry rules" do
      base = "https://api.getgist.com"
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      other = GistAPI::Client.new(access_token: "other-full-key")
      oauth = GistAPI::Client.new(access_token: "oauth-no-extraction")
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      completed = {
        "status" => "completed",
        "candidates" => [{ "quote" => "Need a calendar" }]
      }
      queued = { "status" => "queued" }
      shared_url = "#{base}/insights/extractions/shared-42"
      invalid_url = "#{base}/insights/extractions/bad%2Eid"
      oauth_url = "#{base}/insights/extractions/oauth-42"
      retry_url = "#{base}/insights/extractions/retry-42"
      forbidden = { "errors" => [{ "code" => "action_forbidden", "message" => "Feedback access denied" }] }
      missing = {
        "errors" => [
          {
            "code" => "not_found", "field" => nil, "value" => nil,
            "message" => "Couldn't find Insight_extraction"
          }
        ]
      }
      invalid = { "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }] }
      unavailable = { "status" => "error", "errors" => "Unavailable" }
      authentication = {
        "errors" => [{ "code" => "authentication_failed", "message" => "Invalid access token" }]
      }
      stub_request(:get, shared_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 200, body: JSON.generate("extraction" => completed))
      stub_request(:get, shared_url)
        .with(headers: { "Authorization" => "Bearer sk-gist-read-only" })
        .to_return(status: 403, body: JSON.generate(forbidden))
      stub_request(:get, shared_url)
        .with(headers: { "Authorization" => "Bearer other-full-key" })
        .to_return(status: 404, body: JSON.generate(missing))
      stub_request(:get, invalid_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 422, body: JSON.generate(invalid))
      stub_request(:get, oauth_url)
        .with(headers: { "Authorization" => "Bearer oauth-no-extraction" })
        .to_return(status: 401, body: JSON.generate(authentication))
      stub_request(:get, retry_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 503, body: JSON.generate(unavailable))
        .then.to_return(status: 200, body: JSON.generate("extraction" => queued))

      expect(client.insights.extraction("shared-42")).to eq(completed)
      expect { readonly.insights.extraction("shared-42") }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("Feedback access denied")
        expect(error.full_message).not_to include("sk-gist-read-only")
      end
      expect { other.insights.extraction("shared-42") }
        .to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Insight_extraction")
        expect(error.full_message).not_to include("other-full-key")
      end
      expect { client.insights.extraction("bad.id") }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      expect { oauth.insights.extraction("oauth-42") }
        .to raise_error(GistAPI::AuthenticationError) do |error|
        expect(error.status).to eq(401)
        expect(error.code).to eq("authentication_failed")
        expect(error.message).to eq("Invalid access token")
        expect(error.full_message).not_to include("oauth-no-extraction")
      end
      expect(retrying.insights.extraction("retry-42")).to eq(queued)
      expect([client.inspect, retrying.inspect, readonly.inspect, other.inspect, oauth.inspect]).to all(
        satisfy do |text|
          !text.include?("tok") && !text.include?("sk-gist-read-only") &&
            !text.include?("other-full-key") && !text.include?("oauth-no-extraction")
        end
      )
      expect(
        a_request(:get, shared_url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.once
      expect(
        a_request(:get, shared_url).with(headers: { "Authorization" => "Bearer sk-gist-read-only" })
      ).to have_been_made.once
      expect(
        a_request(:get, shared_url).with(headers: { "Authorization" => "Bearer other-full-key" })
      ).to have_been_made.once
      expect(
        a_request(:get, invalid_url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.once
      expect(
        a_request(:get, oauth_url).with(headers: { "Authorization" => "Bearer oauth-no-extraction" })
      ).to have_been_made.once
      expect(
        a_request(:get, retry_url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.twice
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(7)
      expect(a_request(:post, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      {
        shared_url => 3,
        invalid_url => 1,
        oauth_url => 1,
        retry_url => 2
      }.each do |url, count|
        expect(
          a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
        ).to have_been_made.times(count)
      end
    end
  end

  it "rejects invalid UTF-8 transcript text before any request without leaking it" do
    marker = "Need a calendar for me@example.org"
    payload = {
      "request_id" => "interview-invalid-utf8",
      "confirm" => true,
      "messages" => [
        { "from" => "customer", "text" => "#{marker} \xFF" },
        { "from" => "teammate", "text" => "Another private sentence" }
      ]
    }

    expect { client.insights.extract(payload) }
      .to raise_error(ArgumentError, "attributes contain text that cannot be encoded as UTF-8") do |error|
      expect(error.cause).to be_nil
      [error.full_message, error.inspect].each do |text|
        expect(text).not_to include(marker, "Another private sentence", "interview-invalid-utf8", "\xFF")
      end
    end
    expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
  end
end
