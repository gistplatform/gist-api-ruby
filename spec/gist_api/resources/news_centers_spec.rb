# frozen_string_literal: true

RSpec.describe GistAPI::Resources::NewsCenters do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#list" do
    it "requests news centers and returns a List" do
      stub_request(:get, "https://api.getgist.com/news_centers").to_return(
        status: 200,
        body: JSON.generate(
          "news_centers" => [{ "id" => 1, "name" => "Updates" }],
          "page" => {}
        )
      )

      list = client.news_centers.list

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 1, "name" => "Updates" }])
      expect(a_request(:get, "https://api.getgist.com/news_centers")).to have_been_made.once
    end
  end

  describe "#find" do
    it "fetches a news center by id and unwraps the news_center envelope" do
      stub_request(:get, "https://api.getgist.com/news_centers/1").to_return(
        status: 200,
        body: JSON.generate("news_center" => { "id" => 1, "name" => "Updates" })
      )

      news_center = client.news_centers.find(1)

      expect(news_center).to eq("id" => 1, "name" => "Updates")
      expect(a_request(:get, "https://api.getgist.com/news_centers/1")).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot id" do
      expect { client.news_centers.find(nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.news_centers.find(".") }.to raise_error(ArgumentError, "id is invalid")
    end

    it "raises UnprocessableEntityError when the API answers HTTP 200 with errors" do
      stub_request(:get, "https://api.getgist.com/news_centers/1").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect do
        client.news_centers.find(1)
      end.to raise_error(GistAPI::UnprocessableEntityError, "x")
    end
  end
end
