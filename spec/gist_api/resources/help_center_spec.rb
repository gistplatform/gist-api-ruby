# frozen_string_literal: true

RSpec.describe GistAPI::Resources::HelpCenter do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#contents" do
    it "requests home items with query params and returns an items List" do
      url = "https://api.getgist.com/help_center/contents?language=en&page=1&per_page=20"
      page = { "first" => url, "last" => url }
      items = [
        { "type" => "collection", "id" => "42", "name" => "Guides", "position" => 1 },
        { "type" => "collection", "id" => "57", "name" => "Help", "position" => 2 }
      ]
      stub_request(:get, url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 200, body: JSON.generate("items" => items, "page" => page))

      list = client.help_center.contents(language: "en", page: 1, per_page: 20)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq(items)
      expect(list.pages).to eq(page)
      expect(a_request(:get, url).with(headers: { "Authorization" => "Bearer tok" })).to have_been_made.once
      expect(
        a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
      ).to have_been_made.once
    end

    it "returns an empty List for an empty home" do
      url = "https://api.getgist.com/help_center/contents"
      stub_request(:get, url).to_return(status: 200, body: JSON.generate("items" => [], "page" => {}))

      list = client.help_center.contents

      expect(list).to be_a(GistAPI::List)
      expect(list).to be_empty
      expect(list.to_a).to eq([])
      expect(list.pages).to eq({})
      expect(list.next_page?).to be(false)
      expect(a_request(:get, url)).to have_been_made.once
    end
  end

  describe "#update_contents" do
    it "patches contents JSON and returns the whole success body" do
      url = "https://api.getgist.com/help_center/contents"
      payload = { "order" => %w[collection_42 collection_57] }
      body = { "success" => true }
      stub_request(:patch, url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate(body))

      result = client.help_center.update_contents(order: %w[collection_42 collection_57])

      expect(result).to eq(body)
      expect(
        a_request(:patch, url).with(
          body: JSON.generate(payload),
          headers: { "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
    end

    it "orders and removes home collections and rejects articles" do
      url = "https://api.getgist.com/help_center/contents"
      order_payload = { "order" => %w[collection_42 collection_57] }
      remove_payload = { "remove" => ["collection_57"] }
      reject_payload = { "order" => ["article_7"] }
      stub_request(:patch, url)
        .with(body: JSON.generate(order_payload))
        .to_return(status: 200, body: JSON.generate("success" => true))
      stub_request(:patch, url)
        .with(body: JSON.generate(remove_payload))
        .to_return(status: 200, body: JSON.generate("success" => true))
      stub_request(:patch, url)
        .with(body: JSON.generate(reject_payload))
        .to_return(
          status: 422,
          body: JSON.generate("message" => "Only collections can be removed or placed on home")
        )

      expect(client.help_center.update_contents(order: %w[collection_42 collection_57]))
        .to eq("success" => true)
      expect(client.help_center.update_contents(remove: ["collection_57"]))
        .to eq("success" => true)
      expect { client.help_center.update_contents(order: ["article_7"]) }
        .to raise_error(GistAPI::UnprocessableEntityError, "Only collections can be removed or placed on home")

      expect(a_request(:patch, url).with(body: JSON.generate(order_payload))).to have_been_made.once
      expect(a_request(:patch, url).with(body: JSON.generate(remove_payload))).to have_been_made.once
      expect(a_request(:patch, url).with(body: JSON.generate(reject_payload))).to have_been_made.once
    end
  end

  describe "contents errors and write safety" do
    it "raises UnprocessableEntityError for mixed operations" do
      url = "https://api.getgist.com/help_center/contents"
      payload = { "order" => ["collection_42"], "move" => ["collection_57"] }
      message = "Supply one array of order, move or remove and optional position for move only"
      stub_request(:patch, url)
        .with(body: JSON.generate(payload))
        .to_return(status: 422, body: JSON.generate("message" => message))

      expect { client.help_center.update_contents(order: ["collection_42"], move: ["collection_57"]) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.message).to eq(message)
        end
      expect(a_request(:patch, url).with(body: JSON.generate(payload))).to have_been_made.once
    end

    it "raises PermissionError for a read-only key" do
      url = "https://api.getgist.com/help_center/contents"
      errors = [{ "code" => "action_forbidden", "message" => "This API key is read only" }]
      stub_request(:patch, url).to_return(status: 403, body: JSON.generate("errors" => errors))

      expect { client.help_center.update_contents(order: ["collection_42"]) }
        .to raise_error(GistAPI::PermissionError) do |error|
          expect(error.status).to eq(403)
          expect(error.code).to eq("action_forbidden")
          expect(error.message).to eq("This API key is read only")
        end
      expect(a_request(:patch, url)).to have_been_made.once
    end

    it "does not retry update_contents after a lost response" do
      retrying_client = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      url = "https://api.getgist.com/help_center/contents"
      stub_request(:patch, url).to_raise(Net::ReadTimeout)

      expect { retrying_client.help_center.update_contents(order: ["collection_42"]) }
        .to raise_error(GistAPI::ConnectionError) do |error|
          expect(error.cause).to be_a(Net::ReadTimeout)
        end
      expect(a_request(:patch, url)).to have_been_made.once
    end
  end
end
