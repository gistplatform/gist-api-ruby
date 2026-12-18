# frozen_string_literal: true

RSpec.describe GistAPI::Resources::NewsItems do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#list" do
    it "requests news items for a news center with query params and returns a List" do
      stub_request(:get, "https://api.getgist.com/news_centers/7/news_items?page=2&per_page=10").to_return(
        status: 200,
        body: JSON.generate(
          "news_items" => [{ "id" => 11, "title" => "Shipping update" }],
          "page" => {}
        )
      )

      list = client.news_items.list(7, page: 2, per_page: 10)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 11, "title" => "Shipping update" }])
      expect(
        a_request(:get, "https://api.getgist.com/news_centers/7/news_items?page=2&per_page=10")
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot news_center_id" do
      expect do
        client.news_items.list(nil)
      end.to raise_error(ArgumentError, "news_center_id is required")
      expect do
        client.news_items.list(".")
      end.to raise_error(ArgumentError, "news_center_id is invalid")
    end
  end

  describe "#find" do
    it "fetches a news item by id and unwraps the news_item envelope" do
      stub_request(:get, "https://api.getgist.com/news_centers/7/news_items/11").to_return(
        status: 200,
        body: JSON.generate("news_item" => { "id" => 11, "title" => "Shipping update" })
      )

      news_item = client.news_items.find(7, 11)

      expect(news_item).to eq("id" => 11, "title" => "Shipping update")
      expect(
        a_request(:get, "https://api.getgist.com/news_centers/7/news_items/11")
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot news_center_id" do
      expect do
        client.news_items.find(nil, 11)
      end.to raise_error(ArgumentError, "news_center_id is required")
      expect do
        client.news_items.find(".", 11)
      end.to raise_error(ArgumentError, "news_center_id is invalid")
    end

    it "raises ArgumentError for a nil or dot id" do
      expect { client.news_items.find(7, nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.news_items.find(7, ".") }.to raise_error(ArgumentError, "id is invalid")
    end
  end

  describe "#create" do
    it "posts keyword attributes and unwraps the news_item envelope" do
      stub_request(:post, "https://api.getgist.com/news_centers/7/news_items").with(
        body: { "title" => "Shipping update" }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("news_item" => { "id" => 11, "title" => "Shipping update" })
      )

      news_item = client.news_items.create(7, title: "Shipping update")

      expect(news_item).to eq("id" => 11, "title" => "Shipping update")
      expect(
        a_request(:post, "https://api.getgist.com/news_centers/7/news_items")
          .with(body: { "title" => "Shipping update" }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot news_center_id" do
      expect do
        client.news_items.create(nil, title: "Shipping update")
      end.to raise_error(ArgumentError, "news_center_id is required")
      expect do
        client.news_items.create(".", title: "Shipping update")
      end.to raise_error(ArgumentError, "news_center_id is invalid")
    end

    it "raises UnprocessableEntityError when the API answers HTTP 200 with errors" do
      stub_request(:post, "https://api.getgist.com/news_centers/7/news_items").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect do
        client.news_items.create(7, title: "Shipping update")
      end.to raise_error(GistAPI::UnprocessableEntityError, "x")
    end
  end

  describe "#update" do
    it "patches keyword attributes and unwraps the news_item envelope" do
      stub_request(:patch, "https://api.getgist.com/news_centers/7/news_items/11").with(
        body: { "title" => "Updated" }.to_json
      ).to_return(
        status: 200,
        body: JSON.generate("news_item" => { "id" => 11, "title" => "Updated" })
      )

      news_item = client.news_items.update(7, 11, title: "Updated")

      expect(news_item).to eq("id" => 11, "title" => "Updated")
      expect(
        a_request(:patch, "https://api.getgist.com/news_centers/7/news_items/11")
          .with(body: { "title" => "Updated" }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot news_center_id" do
      expect do
        client.news_items.update(nil, 11, title: "Updated")
      end.to raise_error(ArgumentError, "news_center_id is required")
      expect do
        client.news_items.update(".", 11, title: "Updated")
      end.to raise_error(ArgumentError, "news_center_id is invalid")
    end

    it "raises ArgumentError for a nil or dot id" do
      expect do
        client.news_items.update(7, nil, title: "Updated")
      end.to raise_error(ArgumentError, "id is required")
      expect do
        client.news_items.update(7, ".", title: "Updated")
      end.to raise_error(ArgumentError, "id is invalid")
    end

    it "raises UnprocessableEntityError when the API answers HTTP 200 with errors" do
      stub_request(:patch, "https://api.getgist.com/news_centers/7/news_items/11").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect do
        client.news_items.update(7, 11, title: "Updated")
      end.to raise_error(GistAPI::UnprocessableEntityError, "x")
    end
  end

  describe "#delete" do
    it "deletes a news item and returns the whole body" do
      stub_request(:delete, "https://api.getgist.com/news_centers/7/news_items/11").to_return(
        status: 200,
        body: JSON.generate("message" => "News item deleted successfully.")
      )

      result = client.news_items.delete(7, 11)

      expect(result).to eq("message" => "News item deleted successfully.")
      expect(
        a_request(:delete, "https://api.getgist.com/news_centers/7/news_items/11")
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot news_center_id" do
      expect do
        client.news_items.delete(nil, 11)
      end.to raise_error(ArgumentError, "news_center_id is required")
      expect do
        client.news_items.delete(".", 11)
      end.to raise_error(ArgumentError, "news_center_id is invalid")
    end

    it "raises ArgumentError for a nil or dot id" do
      expect do
        client.news_items.delete(7, nil)
      end.to raise_error(ArgumentError, "id is required")
      expect do
        client.news_items.delete(7, ".")
      end.to raise_error(ArgumentError, "id is invalid")
    end

    it "raises UnprocessableEntityError when the API answers HTTP 200 with errors" do
      stub_request(:delete, "https://api.getgist.com/news_centers/7/news_items/11").to_return(
        status: 200,
        body: JSON.generate("errors" => ["Something went wrong. Please try again later."])
      )

      expect do
        client.news_items.delete(7, 11)
      end.to raise_error(GistAPI::UnprocessableEntityError, "Something went wrong. Please try again later.")
    end
  end
end
