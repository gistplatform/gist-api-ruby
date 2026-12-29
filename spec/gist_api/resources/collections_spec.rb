# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Collections do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#list" do
    it "requests collections with query params and returns a List" do
      stub_request(:get, "https://api.getgist.com/collections?page=2&per_page=10").to_return(
        status: 200,
        body: JSON.generate(
          "collections" => [{ "id" => 1, "slug_id" => "getting-started" }],
          "page" => {}
        )
      )

      list = client.collections.list(page: 2, per_page: 10)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 1, "slug_id" => "getting-started" }])
      expect(
        a_request(:get, "https://api.getgist.com/collections?page=2&per_page=10")
      ).to have_been_made.once
    end
  end

  describe "#find" do
    it "fetches a collection by slug_id and unwraps the collection envelope" do
      stub_request(:get, "https://api.getgist.com/collections/getting-started").to_return(
        status: 200,
        body: JSON.generate("collection" => { "id" => 1, "slug_id" => "getting-started" })
      )

      collection = client.collections.find("getting-started")

      expect(collection).to eq("id" => 1, "slug_id" => "getting-started")
      expect(
        a_request(:get, "https://api.getgist.com/collections/getting-started")
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot id" do
      expect { client.collections.find(nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.collections.find(".") }.to raise_error(ArgumentError, "id is invalid")
    end
  end

  describe "#create" do
    it "posts keyword attributes and unwraps the collection envelope" do
      stub_request(:post, "https://api.getgist.com/collections").with(
        body: { "translations" => { "en" => { "name" => "Getting started" } } }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("collection" => { "id" => 1, "name" => "Getting started" })
      )

      collection = client.collections.create(translations: { "en" => { "name" => "Getting started" } })

      expect(collection).to eq("id" => 1, "name" => "Getting started")
      expect(
        a_request(:post, "https://api.getgist.com/collections")
          .with(body: { "translations" => { "en" => { "name" => "Getting started" } } }.to_json)
      ).to have_been_made.once
    end

    it "raises UnprocessableEntityError when the API answers HTTP 200 with errors" do
      stub_request(:post, "https://api.getgist.com/collections").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect do
        client.collections.create(translations: { "en" => { "name" => "Getting started" } })
      end.to raise_error(GistAPI::UnprocessableEntityError, "x")
    end
  end

  describe "#update" do
    it "patches keyword attributes and unwraps the collection envelope" do
      stub_request(:patch, "https://api.getgist.com/collections/getting-started").with(
        body: { "name" => "Updated" }.to_json
      ).to_return(
        status: 200,
        body: JSON.generate("collection" => { "id" => 1, "name" => "Updated" })
      )

      collection = client.collections.update("getting-started", name: "Updated")

      expect(collection).to eq("id" => 1, "name" => "Updated")
      expect(
        a_request(:patch, "https://api.getgist.com/collections/getting-started")
          .with(body: { "name" => "Updated" }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot id" do
      expect { client.collections.update(nil, name: "Updated") }.to raise_error(ArgumentError, "id is required")
      expect { client.collections.update(".", name: "Updated") }.to raise_error(ArgumentError, "id is invalid")
    end

    it "raises UnprocessableEntityError when the API answers HTTP 200 with errors" do
      stub_request(:patch, "https://api.getgist.com/collections/getting-started").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect do
        client.collections.update("getting-started", name: "Updated")
      end.to raise_error(GistAPI::UnprocessableEntityError, "x")
    end
  end

  describe "#delete" do
    it "deletes a collection and returns the whole body" do
      stub_request(:delete, "https://api.getgist.com/collections/getting-started").to_return(
        status: 200,
        body: JSON.generate("message" => "Collection deleted successfully.")
      )

      result = client.collections.delete("getting-started")

      expect(result).to eq("message" => "Collection deleted successfully.")
      expect(
        a_request(:delete, "https://api.getgist.com/collections/getting-started")
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot id" do
      expect { client.collections.delete(nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.collections.delete(".") }.to raise_error(ArgumentError, "id is invalid")
    end

    it "raises UnprocessableEntityError when the API answers HTTP 200 with errors" do
      stub_request(:delete, "https://api.getgist.com/collections/getting-started").to_return(
        status: 200,
        body: JSON.generate("errors" => ["Something went wrong. Please try again later."])
      )

      expect do
        client.collections.delete("getting-started")
      end.to raise_error(GistAPI::UnprocessableEntityError, "Something went wrong. Please try again later.")
    end
  end

  describe "#contents" do
    it "requests contents with query params and returns an items List" do
      url = "https://api.getgist.com/collections/42/contents?language=en&page=2&per_page=10"
      page = { "first" => url, "last" => url }
      items = [
        {
          "type" => "article", "id" => "7", "title" => "Reset", "language" => "en",
          "status" => "published", "position" => 1
        },
        { "type" => "collection", "id" => "8", "name" => "Guides", "position" => 2 }
      ]
      stub_request(:get, url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 200, body: JSON.generate("items" => items, "page" => page))

      list = client.collections.contents("42", language: "en", page: 2, per_page: 10)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq(items)
      expect(list.pages).to eq(page)
      expect(a_request(:get, url).with(headers: { "Authorization" => "Bearer tok" })).to have_been_made.once
      expect(
        a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
      ).to have_been_made.once
    end

    it "preserves language when following page.next" do
      first_url = "https://api.getgist.com/collections/42/contents?language=en&page=1&per_page=1"
      next_url = "https://api.getgist.com/collections/42/contents?language=en&page=2&per_page=1"
      first_item = {
        "type" => "article", "id" => "7", "title" => "Reset", "language" => "en",
        "status" => "published", "position" => 1
      }
      second_item = {
        "type" => "article", "id" => "9", "title" => "Billing", "language" => "en",
        "status" => "draft", "position" => 2
      }
      stub_request(:get, first_url).to_return(
        status: 200,
        body: JSON.generate("items" => [first_item], "page" => { "next" => next_url })
      )
      stub_request(:get, next_url).to_return(
        status: 200,
        body: JSON.generate("items" => [second_item], "page" => {})
      )

      first_page = client.collections.contents("42", language: "en", page: 1, per_page: 1)

      expect(first_page.to_a).to eq([first_item])
      expect(first_page.pages).to eq("next" => next_url)
      expect(first_page.next_page?).to be(true)

      second_page = first_page.next_page

      expect(second_page.to_a).to eq([second_item])
      expect(second_page.next_page?).to be(false)
      expect(a_request(:get, first_url)).to have_been_made.once
      expect(a_request(:get, next_url)).to have_been_made.once
    end
  end

  describe "#update_contents" do
    it "patches contents JSON and returns the whole success body" do
      url = "https://api.getgist.com/collections/42/contents"
      payload = { "order" => %w[article_7 collection_8] }
      body = { "success" => true }
      stub_request(:patch, url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate(body))

      result = client.collections.update_contents("42", order: %w[article_7 collection_8])

      expect(result).to eq(body)
      expect(
        a_request(:patch, url).with(
          body: JSON.generate(payload),
          headers: { "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
    end

    it "moves mixed item shapes with position" do
      url = "https://api.getgist.com/collections/42/contents"
      entries = ["article_7", { type: "collection", id: 42 }]
      payload = { "move" => ["article_7", { "type" => "collection", "id" => 42 }], "position" => 1 }
      stub_request(:patch, url)
        .with(body: JSON.generate(payload), headers: { "Content-Type" => "application/json" })
        .to_return(status: 200, body: JSON.generate("success" => true))

      result = client.collections.update_contents("42", move: entries, position: 1)

      expect(result).to eq("success" => true)
      expect(entries).to eq(["article_7", { type: "collection", id: 42 }])
      expect(
        a_request(:patch, url)
          .with(body: JSON.generate(payload), headers: { "Content-Type" => "application/json" })
      ).to have_been_made.once
    end
  end

  describe "contents errors and write safety" do
    it "raises UnprocessableEntityError for an invalid position" do
      url = "https://api.getgist.com/collections/42/contents"
      payload = { "move" => ["article_7"], "position" => 0 }
      error_body = { "message" => "Position must be a positive integer" }
      stub_request(:patch, url)
        .with(body: JSON.generate(payload))
        .to_return(status: 422, body: JSON.generate(error_body))

      expect { client.collections.update_contents("42", move: ["article_7"], position: 0) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.message).to eq("Position must be a positive integer")
        expect(error.body).to eq(JSON.generate(error_body))
      end
      expect(a_request(:patch, url).with(body: JSON.generate(payload))).to have_been_made.once
    end

    it "raises PermissionError for a read-only key" do
      url = "https://api.getgist.com/collections/42/contents"
      errors = [{ "code" => "action_forbidden", "message" => "This API key is read only" }]
      stub_request(:patch, url).to_return(status: 403, body: JSON.generate("errors" => errors))

      expect { client.collections.update_contents("42", order: ["article_7"]) }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("This API key is read only")
      end
      expect(a_request(:patch, url)).to have_been_made.once
    end

    it "rejects invalid collection ids before making any request" do
      [nil, "", " ", ".", ".."].each do |invalid|
        message = [nil, "", " "].include?(invalid) ? "collection_id is required" : "collection_id is invalid"
        expect { client.collections.contents(invalid) }.to raise_error(ArgumentError, message)
        expect { client.collections.update_contents(invalid, order: ["article_7"]) }
          .to raise_error(ArgumentError, message)
      end
      expect { client.collections.update_contents("42", "bad") }
        .to raise_error(ArgumentError, "attributes must be a Hash")

      [
        [:get, %r{\Ahttps://api\.getgist\.com/collections}],
        [:patch, %r{\Ahttps://api\.getgist\.com/collections}]
      ].each do |method, pattern|
        expect(a_request(method, pattern)).not_to have_been_made
      end
    end

    it "does not retry update_contents after a lost response" do
      retrying_client = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      url = "https://api.getgist.com/collections/42/contents"
      stub_request(:patch, url).to_raise(Net::ReadTimeout)

      expect { retrying_client.collections.update_contents("42", order: ["article_7"]) }
        .to raise_error(GistAPI::ConnectionError) do |error|
        expect(error.cause).to be_a(Net::ReadTimeout)
      end
      expect(a_request(:patch, url)).to have_been_made.once
    end
  end
end
