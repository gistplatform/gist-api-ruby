# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Campaigns do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#list" do
    it "passes list params and returns campaigns as a List" do
      stub_request(:get, "https://api.getgist.com/campaigns?page=2").to_return(
        status: 200,
        body: JSON.generate(
          "campaigns" => [{ "id" => 1, "name" => "Launch" }],
          "pages" => {}
        )
      )

      list = client.campaigns.list(page: 2)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 1, "name" => "Launch" }])
      expect(a_request(:get, "https://api.getgist.com/campaigns?page=2")).to have_been_made.once
    end
  end

  describe "#find" do
    it "fetches a campaign by id and unwraps the campaign envelope" do
      stub_request(:get, "https://api.getgist.com/campaigns/9").to_return(
        status: 200,
        body: JSON.generate("campaign" => { "id" => 9, "name" => "Launch" })
      )

      result = client.campaigns.find(9)

      expect(result).to eq("id" => 9, "name" => "Launch")
      expect(a_request(:get, "https://api.getgist.com/campaigns/9")).to have_been_made.once
    end
  end

  describe "#subscribe" do
    it "posts attributes with the campaign id and returns the whole body" do
      response_body = { "id" => 39, "email" => "a@x.com" }
      expected_body = JSON.generate("email" => "a@x.com", "id" => 39)
      stub_request(:post, "https://api.getgist.com/campaigns")
        .with(body: expected_body)
        .to_return(status: 200, body: JSON.generate(response_body))

      result = client.campaigns.subscribe(39, email: "a@x.com")

      expect(result).to eq(response_body)
      expect(
        a_request(:post, "https://api.getgist.com/campaigns").with(body: expected_body)
      ).to have_been_made.once
    end

    it "forces the id from the argument over a caller-supplied id" do
      response_body = { "id" => 39, "email" => "a@x.com" }
      expected_body = JSON.generate("email" => "a@x.com", "id" => 39)
      stub_request(:post, "https://api.getgist.com/campaigns")
        .with(body: expected_body)
        .to_return(status: 200, body: JSON.generate(response_body))

      result = client.campaigns.subscribe(39, { "email" => "a@x.com", "id" => 999 })

      expect(result).to eq(response_body)
      expect(
        a_request(:post, "https://api.getgist.com/campaigns").with(body: expected_body)
      ).to have_been_made.once
    end
  end

  describe "#unsubscribe" do
    it "posts attributes with the campaign id and unsubscribed true, returning the whole body" do
      response_body = { "id" => 3, "email" => "a@example.com", "unsubscribed" => true }
      expected_body = '{"email":"a@example.com","id":3,"unsubscribed":true}'
      stub_request(:post, "https://api.getgist.com/campaigns")
        .with(body: expected_body)
        .to_return(status: 200, body: JSON.generate(response_body))

      result = client.campaigns.unsubscribe(3, email: "a@example.com")

      expect(result).to eq(response_body)
      expect(
        a_request(:post, "https://api.getgist.com/campaigns").with(body: expected_body)
      ).to have_been_made.once
    end

    it "forces the id and unsubscribed over caller-supplied values" do
      expected_body = '{"email":"a@example.com","id":3,"unsubscribed":true}'
      stub_request(:post, "https://api.getgist.com/campaigns")
        .with(body: expected_body)
        .to_return(status: 200, body: JSON.generate("id" => 3))

      result = client.campaigns.unsubscribe(
        3,
        { "email" => "a@example.com", "id" => 999, "unsubscribed" => false }
      )

      expect(result).to eq("id" => 3)
      expect(
        a_request(:post, "https://api.getgist.com/campaigns").with(body: expected_body)
      ).to have_been_made.once
    end
  end

  describe "id validation" do
    it "raises ArgumentError for nil or blank ids" do
      expect { client.campaigns.find(nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.campaigns.find(" ") }.to raise_error(ArgumentError, "id is required")
      expect { client.campaigns.subscribe(nil, email: "a@x.com") }
        .to raise_error(ArgumentError, "id is required")
      expect { client.campaigns.unsubscribe(nil, email: "a@x.com") }
        .to raise_error(ArgumentError, "id is required")
      expect { client.campaigns.unsubscribe(" ", email: "a@x.com") }
        .to raise_error(ArgumentError, "id is required")
    end
  end
end
