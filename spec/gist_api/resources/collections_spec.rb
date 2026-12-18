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
end
