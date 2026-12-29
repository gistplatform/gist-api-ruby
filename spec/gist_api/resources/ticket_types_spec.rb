# frozen_string_literal: true

RSpec.describe GistAPI::Resources::TicketTypes do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:ticket_type) do
    {
      "id" => 7,
      "name" => "Refund request",
      "description" => "Customer refunds",
      "icon" => "refund",
      "kind" => "customer",
      "states" => [
        {
          "id" => 3, "category" => "submitted", "team_label" => "New",
          "customer_label" => "Received", "archived" => false
        }
      ],
      "fields" => [
        {
          "id" => 11, "name" => "Order", "format" => "text", "options" => [],
          "required_for_team" => false, "required_for_customer" => false,
          "required_to_close" => false, "visible_to_customer" => true,
          "description" => nil, "condition" => nil
        }
      ]
    }
  end

  describe "#list" do
    it "requests active ticket types and returns a single-page List" do
      url = "https://api.getgist.com/ticket_types"
      stub_request(:get, url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 200, body: JSON.generate("ticket_types" => [ticket_type]))

      list = client.ticket_types.list

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([ticket_type])
      expect(list.pages).to eq({})
      expect(list.next_page?).to be(false)
      expect(list.next_page).to be_nil
      expect(a_request(:get, url).with(headers: { "Authorization" => "Bearer tok" })).to have_been_made.once
      expect(
        a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
      ).to have_been_made.once
    end

    it "selects archived ticket types only with archived true" do
      archived_type = ticket_type.merge("id" => 8, "name" => "Old refunds")
      active_url = "https://api.getgist.com/ticket_types"
      archived_url = "https://api.getgist.com/ticket_types?archived=true"
      stub_request(:get, active_url).to_return(
        status: 200,
        body: JSON.generate("ticket_types" => [ticket_type])
      )
      stub_request(:get, archived_url).to_return(
        status: 200,
        body: JSON.generate("ticket_types" => [archived_type])
      )

      active = client.ticket_types.list
      archived = client.ticket_types.list(archived: true)

      expect(active).to be_a(GistAPI::List)
      expect(active.to_a).to eq([ticket_type])
      expect(active.pages).to eq({})
      expect(active.next_page?).to be(false)
      expect(archived.to_a).to eq([archived_type])
      expect(archived.pages).to eq({})
      expect(archived.next_page?).to be(false)
      expect(a_request(:get, active_url)).to have_been_made.once
      expect(a_request(:get, archived_url)).to have_been_made.once
    end
  end

  describe "#find" do
    it "fetches a ticket type by id and unwraps the ticket_type envelope" do
      url = "https://api.getgist.com/ticket_types/7"
      stub_request(:get, url).to_return(
        status: 200,
        body: JSON.generate("ticket_type" => ticket_type, "extra" => "ignored")
      )

      result = client.ticket_types.find(7)

      expect(result).to eq(ticket_type)
      expect(a_request(:get, url)).to have_been_made.once
      expect(
        a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
      ).to have_been_made.once
    end

    it "finds archived ticket types only with archived true and returns 404 by default" do
      archived_type = ticket_type.merge("id" => 7, "name" => "Old refunds")
      url = "https://api.getgist.com/ticket_types/7"
      archived_url = "https://api.getgist.com/ticket_types/7?archived=true"
      error_body = {
        "errors" => [
          {
            "code" => "not_found", "field" => "id", "value" => "7",
            "message" => "Couldn't find Ticket type"
          }
        ]
      }
      stub_request(:get, url).to_return(status: 404, body: JSON.generate(error_body))
      stub_request(:get, archived_url).to_return(
        status: 200,
        body: JSON.generate("ticket_type" => archived_type)
      )

      expect { client.ticket_types.find(7) }.to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Ticket type")
      end
      expect(client.ticket_types.find(7, archived: true)).to eq(archived_type)
      expect(a_request(:get, url)).to have_been_made.once
      expect(a_request(:get, archived_url)).to have_been_made.once
    end
  end

  describe "local validation" do
    it "rejects invalid ticket type ids before any request" do
      [nil, "", " ", ".", ".."].each do |invalid|
        message = [nil, "", " "].include?(invalid) ? "id is required" : "id is invalid"
        expect { client.ticket_types.find(invalid) }.to raise_error(ArgumentError, message)
        expect { client.ticket_types.find(invalid, archived: true) }.to raise_error(ArgumentError, message)
      end
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/ticket_types})).not_to have_been_made
    end
  end
end
