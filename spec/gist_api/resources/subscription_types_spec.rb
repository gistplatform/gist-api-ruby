# frozen_string_literal: true

RSpec.describe GistAPI::Resources::SubscriptionTypes do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#list" do
    it "returns subscription types as a List" do
      stub_request(:get, "https://api.getgist.com/subscription_types").to_return(
        status: 200,
        body: JSON.generate(
          "subscription_types" => [{ "id" => 1, "name" => "Newsletter" }],
          "pages" => {}
        )
      )

      list = client.subscription_types.list

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 1, "name" => "Newsletter" }])
      expect(a_request(:get, "https://api.getgist.com/subscription_types")).to have_been_made.once
    end
  end

  describe "#find" do
    it "fetches a subscription type and unwraps the subscription_type envelope" do
      stub_request(:get, "https://api.getgist.com/subscription_types/5").to_return(
        status: 200,
        body: JSON.generate("subscription_type" => { "id" => 5, "name" => "Newsletter" })
      )

      result = client.subscription_types.find(5)

      expect(result).to eq("id" => 5, "name" => "Newsletter")
      expect(a_request(:get, "https://api.getgist.com/subscription_types/5")).to have_been_made.once
    end
  end

  describe "#subscribe" do
    it "posts attributes with subscribed_status true and returns the whole body" do
      response_body = { "id" => 77, "email" => "a@x.com", "subscribed_status" => true }
      expected_body = JSON.generate("email" => "a@x.com", "subscribed_status" => true)
      stub_request(:post, "https://api.getgist.com/subscription_types/5")
        .with(body: expected_body)
        .to_return(status: 200, body: JSON.generate(response_body))

      result = client.subscription_types.subscribe(5, email: "a@x.com")

      expect(result).to eq(response_body)
      expect(
        a_request(:post, "https://api.getgist.com/subscription_types/5").with(body: expected_body)
      ).to have_been_made.once
    end

    it "sends the same body for keyword and Hash attributes" do
      response_body = { "id" => 77, "email" => "a@x.com", "subscribed_status" => true }
      expected_body = JSON.generate("email" => "a@x.com", "subscribed_status" => true)
      stub_request(:post, "https://api.getgist.com/subscription_types/5")
        .with(body: expected_body)
        .to_return(status: 200, body: JSON.generate(response_body))

      keyword_result = client.subscription_types.subscribe(5, email: "a@x.com")
      hash_result = client.subscription_types.subscribe(5, { "email" => "a@x.com" })

      expect(keyword_result).to eq(response_body)
      expect(hash_result).to eq(response_body)
      expect(
        a_request(:post, "https://api.getgist.com/subscription_types/5").with(body: expected_body)
      ).to have_been_made.twice
    end

    it "forces subscribed_status true even when the caller passes false" do
      response_body = { "id" => 77, "email" => "a@x.com", "subscribed_status" => true }
      expected_body = JSON.generate("email" => "a@x.com", "subscribed_status" => true)
      stub_request(:post, "https://api.getgist.com/subscription_types/5")
        .with(body: expected_body)
        .to_return(status: 200, body: JSON.generate(response_body))

      result = client.subscription_types.subscribe(5, email: "a@x.com", subscribed_status: false)

      expect(result).to eq(response_body)
      expect(
        a_request(:post, "https://api.getgist.com/subscription_types/5").with(body: expected_body)
      ).to have_been_made.once
    end
  end

  describe "#unsubscribe" do
    it "posts attributes with subscribed_status false and returns the whole body" do
      response_body = { "id" => 77, "email" => "a@x.com", "subscribed_status" => false }
      expected_body = JSON.generate("email" => "a@x.com", "subscribed_status" => false)
      stub_request(:post, "https://api.getgist.com/subscription_types/5")
        .with(body: expected_body)
        .to_return(status: 200, body: JSON.generate(response_body))

      result = client.subscription_types.unsubscribe(5, email: "a@x.com")

      expect(result).to eq(response_body)
      expect(
        a_request(:post, "https://api.getgist.com/subscription_types/5").with(body: expected_body)
      ).to have_been_made.once
    end

    it "forces subscribed_status false even when the caller passes true" do
      response_body = { "id" => 77, "email" => "a@x.com", "subscribed_status" => false }
      expected_body = JSON.generate("email" => "a@x.com", "subscribed_status" => false)
      stub_request(:post, "https://api.getgist.com/subscription_types/5")
        .with(body: expected_body)
        .to_return(status: 200, body: JSON.generate(response_body))

      result = client.subscription_types.unsubscribe(5, email: "a@x.com", subscribed_status: true)

      expect(result).to eq(response_body)
      expect(
        a_request(:post, "https://api.getgist.com/subscription_types/5").with(body: expected_body)
      ).to have_been_made.once
    end
  end

  describe "id validation" do
    it "raises ArgumentError for nil or blank ids" do
      expect { client.subscription_types.find(nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.subscription_types.find(" ") }.to raise_error(ArgumentError, "id is required")
      expect { client.subscription_types.subscribe(nil, email: "a@x.com") }
        .to raise_error(ArgumentError, "id is required")
      expect { client.subscription_types.unsubscribe(nil, email: "a@x.com") }
        .to raise_error(ArgumentError, "id is required")
    end
  end
end
