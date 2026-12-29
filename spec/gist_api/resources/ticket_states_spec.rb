# frozen_string_literal: true

RSpec.describe GistAPI::Resources::TicketStates do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:state) do
    {
      "id" => 3,
      "category" => "submitted",
      "team_label" => "New",
      "customer_label" => "Received",
      "archived" => false
    }
  end

  describe "#list" do
    it "requests ticket states and returns a single-page List" do
      url = "https://api.getgist.com/ticket_states"
      stub_request(:get, url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 200, body: JSON.generate("ticket_states" => [state]))

      list = client.ticket_states.list

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([state])
      expect(list.pages).to eq({})
      expect(list.next_page?).to be(false)
      expect(list.next_page).to be_nil
      expect(a_request(:get, url).with(headers: { "Authorization" => "Bearer tok" })).to have_been_made.once
      expect(
        a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
      ).to have_been_made.once
    end

    it "includes archived ticket states and never exposes a next page" do
      archived_state = state.merge(
        "id" => 4, "category" => "resolved", "team_label" => "Done",
        "customer_label" => "Finished", "archived" => true
      )
      url = "https://api.getgist.com/ticket_states"
      stub_request(:get, url).to_return(
        status: 200,
        body: JSON.generate("ticket_states" => [state, archived_state])
      )

      list = client.ticket_states.list

      expect(list.to_a).to eq([state, archived_state])
      expect(list.pages).to eq({})
      expect(list.next_page?).to be(false)
      expect(list.next_page).to be_nil
      expect(a_request(:get, url)).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/ticket_states\?})).not_to have_been_made
    end
  end
end
