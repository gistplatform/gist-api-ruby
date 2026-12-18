# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Events do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#list" do
    it "requests events with query params and returns a List" do
      stub_request(:get, "https://api.getgist.com/events?event_type=all&page=2").to_return(
        status: 200,
        body: JSON.generate(
          "events" => [{ "id" => 1, "name" => "signup" }],
          "pages" => {}
        )
      )

      list = client.events.list(event_type: "all", page: 2)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 1, "name" => "signup" }])
      expect(
        a_request(:get, "https://api.getgist.com/events?event_type=all&page=2")
      ).to have_been_made.once
    end

    it "adds no default event_type when none is given" do
      stub_request(:get, "https://api.getgist.com/events").to_return(
        status: 200,
        body: JSON.generate("events" => [], "pages" => {})
      )

      list = client.events.list

      expect(list.to_a).to eq([])
      expect(a_request(:get, "https://api.getgist.com/events")).to have_been_made.once
    end
  end

  describe "#track" do
    it "posts the attributes and unwraps the event envelope" do
      stub_request(:post, "https://api.getgist.com/events").with(
        body: { "event_name" => "signup", "contact_id" => 5 }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("event" => { "id" => 8, "event_name" => "signup" })
      )

      event = client.events.track(event_name: "signup", contact_id: 5)

      expect(event).to eq("id" => 8, "event_name" => "signup")
      expect(
        a_request(:post, "https://api.getgist.com/events")
          .with(body: { "event_name" => "signup", "contact_id" => 5 }.to_json)
      ).to have_been_made.once
    end
  end
end
