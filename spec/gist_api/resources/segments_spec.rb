# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Segments do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#list" do
    it "passes list params and returns segments as a List" do
      stub_request(
        :get,
        "https://api.getgist.com/segments?page=2&per_page=10&include_count=true"
      ).to_return(
        status: 200,
        body: JSON.generate(
          "segments" => [{ "id" => 1, "name" => "Active" }],
          "pages" => {}
        )
      )

      list = client.segments.list(page: 2, per_page: 10, include_count: true)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 1, "name" => "Active" }])
      expect(
        a_request(:get, "https://api.getgist.com/segments?page=2&per_page=10&include_count=true")
      ).to have_been_made.once
    end
  end

  describe "#find" do
    it "fetches a segment with query params and unwraps the segment envelope" do
      stub_request(:get, "https://api.getgist.com/segments/7?include_count=true").to_return(
        status: 200,
        body: JSON.generate("segment" => { "id" => 7, "name" => "Active" })
      )

      result = client.segments.find(7, include_count: true)

      expect(result).to eq("id" => 7, "name" => "Active")
      expect(
        a_request(:get, "https://api.getgist.com/segments/7?include_count=true")
      ).to have_been_made.once
    end
  end

  describe "errors" do
    it "raises AuthenticationError on a 401 from list" do
      stub_request(:get, "https://api.getgist.com/segments").to_return(
        status: 401,
        body: JSON.generate("message" => "Unauthorized")
      )

      expect { client.segments.list }.to raise_error(GistAPI::AuthenticationError)
    end
  end

  describe "id validation" do
    it "raises ArgumentError for nil or blank ids" do
      expect { client.segments.find(nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.segments.find(" ") }.to raise_error(ArgumentError, "id is required")
    end
  end
end
