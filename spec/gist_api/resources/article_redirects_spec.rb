# frozen_string_literal: true

RSpec.describe GistAPI::Resources::ArticleRedirects do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:redirect) do
    {
      "id" => 8,
      "source_id" => 42,
      "from_url" => "https://help.example.org/en/article/42-old",
      "locale" => "en",
      "target_type" => "article",
      "target_id" => 71,
      "anchor" => "tags",
      "target_title" => "New guide",
      "to_url" => "https://help.example.org/en/article/71-new-guide#tags",
      "status" => "active",
      "created_at" => "2026-12-27T09:00:00Z",
      "updated_at" => "2026-12-27T09:00:00Z"
    }
  end

  describe "#list" do
    it "requests redirects with query params and returns a List" do
      url = "https://api.getgist.com/article_redirects?page=2&per_page=10"
      page = { "first" => url, "last" => url }
      stub_request(:get, url).to_return(
        status: 200,
        body: JSON.generate("redirects" => [redirect], "total_count" => 1, "page" => page)
      )

      list = client.article_redirects.list(page: 2, per_page: 10)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([redirect])
      expect(list.pages).to eq(page)
      expect(
        a_request(:get, url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.once
    end

    it "preserves locale and literal q when following page.next" do
      first_url = "https://api.getgist.com/article_redirects?locale=en&q=100%25+old&page=1&per_page=1"
      next_url = "https://api.getgist.com/article_redirects?locale=en&q=100%25+old&page=2&per_page=1"
      second_redirect = redirect.merge("id" => 9, "source_id" => 43)
      stub_request(:get, first_url).to_return(
        status: 200,
        body: JSON.generate(
          "redirects" => [redirect],
          "total_count" => 2,
          "page" => { "next" => next_url }
        )
      )
      stub_request(:get, next_url).to_return(
        status: 200,
        body: JSON.generate(
          "redirects" => [second_redirect],
          "total_count" => 2,
          "page" => {}
        )
      )

      first_page = client.article_redirects.list(locale: "en", q: "100% old", page: 1, per_page: 1)

      expect(first_page.to_a).to eq([redirect])
      expect(first_page.pages).to eq("next" => next_url)
      expect(first_page.next_page?).to be(true)

      second_page = first_page.next_page

      expect(second_page.to_a).to eq([second_redirect])
      expect(second_page.next_page?).to be(false)
      expect(a_request(:get, first_url)).to have_been_made.once
      expect(a_request(:get, next_url)).to have_been_made.once
    end
  end

  describe "#find" do
    it "fetches a redirect by id and unwraps the redirect envelope" do
      url = "https://api.getgist.com/article_redirects/8"
      stub_request(:get, url).to_return(
        status: 200,
        body: JSON.generate("redirect" => redirect, "extra" => "ignored")
      )

      result = client.article_redirects.find(8)

      expect(result).to eq(redirect)
      expect(a_request(:get, url)).to have_been_made.once
      expect(a_request(:get, url).with { |request| !request.headers.key?("Content-Type") })
        .to have_been_made.once
    end

    it "raises NotFoundError for a foreign rule" do
      url = "https://api.getgist.com/article_redirects/999"
      error_body = {
        "errors" => [
          {
            "code" => "not_found",
            "field" => "id",
            "value" => "999",
            "message" => "Couldn't find Article redirect"
          }
        ]
      }
      stub_request(:get, url).to_return(status: 404, body: JSON.generate(error_body))

      expect { client.article_redirects.find(999) }.to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Article redirect")
      end
      expect(a_request(:get, url)).to have_been_made.once
    end
  end

  describe "#create" do
    it "posts attributes and unwraps the redirect envelope" do
      url = "https://api.getgist.com/article_redirects"
      payload = {
        "from_url" => "/article/42-old.md?ref=email",
        "locale" => "en",
        "target_type" => "article",
        "target_id" => 71,
        "anchor" => "#tags"
      }
      stub_request(:post, url)
        .with(body: JSON.generate(payload), headers: { "Content-Type" => "application/json" })
        .to_return(status: 200, body: JSON.generate("redirect" => redirect))

      created = client.article_redirects.create(
        from_url: "/article/42-old.md?ref=email", locale: "en", target_type: "article",
        target_id: 71, anchor: "#tags"
      )

      expect(created).to eq(redirect)
      expect(
        a_request(:post, url).with(
          body: JSON.generate(payload),
          headers: { "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
    end

    it "accepts Unicode and an encoded dot in the source" do
      url = "https://api.getgist.com/article_redirects"
      source = "/article/42-café%2Ev2.md/"
      payload = { "from_url" => source, "locale" => "en", "target_type" => "help_center" }
      created_redirect = redirect.merge(
        "from_url" => "https://help.example.org/en/article/42-caf%C3%A9%2Ev2",
        "target_type" => "help_center",
        "target_id" => nil,
        "anchor" => nil,
        "target_title" => "Help center",
        "to_url" => "https://help.example.org/en",
        "status" => "active"
      )
      stub_request(:post, url)
        .with(body: JSON.generate(payload))
        .to_return(status: 200, body: JSON.generate("redirect" => created_redirect))

      created = client.article_redirects.create(from_url: source, locale: "en", target_type: "help_center")

      expect(created).to eq(created_redirect)
      expect(a_request(:post, url).with(body: JSON.generate(payload))).to have_been_made.once
    end
  end

  describe "#update" do
    it "patches destination attributes and unwraps the redirect envelope" do
      url = "https://api.getgist.com/article_redirects/8"
      payload = { "target_type" => "collection", "target_id" => 99 }
      updated = redirect.merge(
        "target_type" => "collection",
        "target_id" => 99,
        "anchor" => nil,
        "target_title" => "Getting started",
        "to_url" => "https://help.example.org/en/collection/99-getting-started"
      )
      stub_request(:patch, url)
        .with(body: JSON.generate(payload), headers: { "Content-Type" => "application/json" })
        .to_return(status: 200, body: JSON.generate("redirect" => updated))

      result = client.article_redirects.update(8, target_type: "collection", target_id: 99)

      expect(result).to eq(updated)
      expect(
        a_request(:patch, url).with(
          body: JSON.generate(payload),
          headers: { "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
    end

    it "raises UnprocessableEntityError when the source is edited" do
      url = "https://api.getgist.com/article_redirects/8"
      attrs = { from_url: "/article/42-new", locale: "en" }
      payload = { "from_url" => "/article/42-new", "locale" => "en" }
      errors = [
        { "code" => "not_valid", "field" => "from_url", "value" => nil, "message" => "Unsupported field" }
      ]
      stub_request(:patch, url)
        .with(body: JSON.generate(payload))
        .to_return(status: 422, body: JSON.generate("errors" => errors))

      expect { client.article_redirects.update(8, attrs) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("not_valid")
          expect(error.message).to eq("Unsupported field")
          expect(error.errors).to eq(errors)
        end
      expect(a_request(:patch, url).with(body: JSON.generate(payload))).to have_been_made.once
    end
  end

  describe "#delete" do
    it "sends a bodyless DELETE and returns the whole deleted result" do
      url = "https://api.getgist.com/article_redirects/8"
      body = { "id" => 8, "deleted" => true }
      stub_request(:delete, url).to_return(status: 200, body: JSON.generate(body))

      result = client.article_redirects.delete(8)

      expect(result).to eq(body)
      expect(a_request(:delete, url).with(body: nil)).to have_been_made.once
      expect(a_request(:delete, url).with { |request| !request.headers.key?("Content-Type") })
        .to have_been_made.once
    end

    it "raises PermissionError for a read-only key" do
      url = "https://api.getgist.com/article_redirects/8"
      errors = [{ "code" => "action_forbidden", "message" => "This API key is read only" }]
      stub_request(:delete, url).to_return(status: 403, body: JSON.generate("errors" => errors))

      expect { client.article_redirects.delete(8) }.to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("This API key is read only")
      end
      expect(a_request(:delete, url).with(body: nil)).to have_been_made.once
    end
  end

  describe "local validation and write safety" do
    it "rejects invalid ids before making any request" do
      [nil, "", " ", ".", ".."].each do |invalid|
        message = [nil, "", " "].include?(invalid) ? "id is required" : "id is invalid"
        expect { client.article_redirects.find(invalid) }.to raise_error(ArgumentError, message)
        expect { client.article_redirects.update(invalid, target_type: "help_center") }
          .to raise_error(ArgumentError, message)
        expect { client.article_redirects.delete(invalid) }.to raise_error(ArgumentError, message)
      end
      expect { client.article_redirects.create("bad") }
        .to raise_error(ArgumentError, "attributes must be a Hash")

      [
        [:get, %r{\Ahttps://api\.getgist\.com/article_redirects}],
        [:post, %r{\Ahttps://api\.getgist\.com/article_redirects}],
        [:patch, %r{\Ahttps://api\.getgist\.com/article_redirects}],
        [:delete, %r{\Ahttps://api\.getgist\.com/article_redirects}]
      ].each do |method, pattern|
        expect(a_request(method, pattern)).not_to have_been_made
      end
    end

    it "does not retry writes after a lost response" do
      retrying_client = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      resource = retrying_client.article_redirects
      calls = [
        [:post, "https://api.getgist.com/article_redirects",
         -> { resource.create(from_url: "/article/42-old", locale: "en", target_type: "help_center") }],
        [:patch, "https://api.getgist.com/article_redirects/8",
         -> { resource.update(8, target_type: "help_center") }],
        [:delete, "https://api.getgist.com/article_redirects/8", -> { resource.delete(8) }]
      ]

      calls.each do |verb, url, call|
        stub_request(verb, url).to_raise(Net::ReadTimeout)

        expect { call.call }.to raise_error(GistAPI::ConnectionError) do |error|
          expect(error.cause).to be_a(Net::ReadTimeout)
        end
        expect(a_request(verb, url)).to have_been_made.once
      end
    end
  end
end
