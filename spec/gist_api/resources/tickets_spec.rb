# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Tickets do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:ticket) do
    {
      "id" => 7,
      "number" => 42,
      "kind" => "internal",
      "title" => "Refund escalation",
      "description" => nil,
      "ticket_type" => { "id" => 9, "name" => "Refund request", "icon" => "refund" },
      "ticket_state" => {
        "id" => 3, "category" => "submitted", "team_label" => "New",
        "customer_label" => "Received"
      },
      "fields" => [],
      "contact" => nil,
      "company_id" => nil,
      "team_assigned_id" => nil,
      "teammate_assigned_id" => nil,
      "open" => true,
      "state" => "open",
      "snoozed_until" => nil,
      "conversation_id" => nil,
      "linked_conversation_id" => 42,
      "shared" => false,
      "created_by" => { "id" => 5, "name" => "Ada" },
      "created_at" => 1_735_000_000,
      "updated_at" => 1_735_000_100,
      "state_changed_at" => 1_735_000_000,
      "first_resolved_at" => nil,
      "last_resolved_at" => nil,
      "url" => "https://api.getgist.com/tickets/7"
    }
  end

  describe "#list" do
    it "filters by kind and returns a tickets List" do
      url = "https://api.getgist.com/tickets?kind=internal&page=2&per_page=50&order_by=updated_at&order=desc"
      page = { "first" => url, "last" => url }
      stub_request(:get, url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 200, body: JSON.generate("tickets" => [ticket], "pages" => page))

      list = client.tickets.list(
        kind: "internal", page: 2, per_page: 50, order_by: "updated_at", order: "desc"
      )

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([ticket])
      expect(list.pages).to eq(page)
      expect(list.next_page?).to be(false)
      expect(a_request(:get, url).with(headers: { "Authorization" => "Bearer tok" })).to have_been_made.once
      expect(
        a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
      ).to have_been_made.once
    end

    it "treats an empty tickets object as empty and preserves the ascending cursor suffix" do
      empty_url = "https://api.getgist.com/tickets?kind=customer"
      cursor = "WyJ1cGRhdGVkX2F0IiwiYXNjIiwxNzM1MDAwMDAwMDAwMDAwLDdd.1735000001000000"
      next_cursor = "WyJ1cGRhdGVkX2F0IiwiYXNjIiwxNzM1MDAwMDAwMDAwMDAwLDhd.1735000001000000"
      cursor_url = "https://api.getgist.com/tickets?kind=internal&order_by=updated_at&order=asc" \
                   "&starting_after=#{cursor}"
      next_url = "https://api.getgist.com/tickets?kind=internal&order_by=updated_at&order=asc" \
                 "&starting_after=#{next_cursor}"
      stub_request(:get, empty_url).to_return(
        status: 200,
        body: JSON.generate("tickets" => {})
      )
      stub_request(:get, cursor_url).to_return(
        status: 200,
        body: JSON.generate(
          "tickets" => [ticket],
          "pages" => { "next" => next_url, "starting_after" => next_cursor }
        )
      )

      stub_request(:get, next_url).to_return(status: 200, body: JSON.generate("tickets" => {}))

      empty = client.tickets.list(kind: "customer")
      cursor_page = client.tickets.list(
        kind: "internal", order_by: "updated_at", order: "asc", starting_after: cursor
      )

      expect(empty).to be_a(GistAPI::List)
      expect(empty).to be_empty
      expect(empty.to_a).to eq([])
      expect(empty.pages).to eq({})
      expect(empty.next_page?).to be(false)
      expect(empty.next_page).to be_nil
      expect(cursor_page.to_a).to eq([ticket])
      expect(cursor_page.pages).to eq("next" => next_url, "starting_after" => next_cursor)
      expect(cursor_page.next_page?).to be(true)
      expect(a_request(:get, empty_url)).to have_been_made.once
      expect(a_request(:get, cursor_url)).to have_been_made.once
      expect(a_request(:get, next_url)).not_to have_been_made

      last_page = cursor_page.next_page
      expect(last_page.to_a).to eq([])
      expect(last_page.next_page).to be_nil
      expect(a_request(:get, next_url)).to have_been_made.once
    end
  end

  describe "#find" do
    it "fetches a ticket by id and unwraps the ticket envelope" do
      url = "https://api.getgist.com/tickets/7"
      stub_request(:get, url).to_return(
        status: 200,
        body: JSON.generate("ticket" => ticket, "extra" => "ignored")
      )

      result = client.tickets.find(7)

      expect(result).to eq(ticket)
      expect(a_request(:get, url)).to have_been_made.once
      expect(
        a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
      ).to have_been_made.once
    end

    it "raises NotFoundError when the workspace or ticket is unavailable" do
      url = "https://api.getgist.com/tickets/7"
      error_body = {
        "errors" => [
          {
            "code" => "not_found", "field" => "id", "value" => "7",
            "message" => "Couldn't find Ticket"
          }
        ]
      }
      stub_request(:get, url).to_return(status: 404, body: JSON.generate(error_body))

      expect { client.tickets.find(7) }.to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Ticket")
      end
      expect(a_request(:get, url)).to have_been_made.once
    end
  end

  describe "read_tickets errors and local validation" do
    it "rejects invalid ticket ids before making any request" do
      [nil, "", " ", ".", ".."].each do |invalid|
        message = [nil, "", " "].include?(invalid) ? "id is required" : "id is invalid"
        expect { client.tickets.find(invalid) }.to raise_error(ArgumentError, message)
      end
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/tickets/})).not_to have_been_made
    end

    it "raises mapped errors for invalid kind, missing credentials and missing scope" do
      kind_url = "https://api.getgist.com/tickets?kind=other"
      states_url = "https://api.getgist.com/ticket_states"
      types_url = "https://api.getgist.com/ticket_types"
      stub_request(:get, kind_url).to_return(
        status: 400,
        body: JSON.generate("errors" => [{ "code" => "invalid_parameters", "message" => "Invalid kind" }])
      )
      stub_request(:get, states_url).to_return(
        status: 401,
        body: JSON.generate(
          "errors" => [{ "code" => "authentication_failed", "message" => "Access token is missing in the request" }]
        )
      )
      stub_request(:get, types_url).to_return(status: 403, body: "")

      expect { client.tickets.list(kind: "other") }.to raise_error(GistAPI::BadRequestError) do |error|
        expect(error.status).to eq(400)
        expect(error.code).to eq("invalid_parameters")
        expect(error.message).to eq("Invalid kind")
      end
      expect { client.ticket_states.list }.to raise_error(GistAPI::AuthenticationError) do |error|
        expect(error.status).to eq(401)
        expect(error.code).to eq("authentication_failed")
        expect(error.message).to eq("Access token is missing in the request")
      end
      expect { client.ticket_types.list }.to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.message).to eq("HTTP 403")
      end
      expect(a_request(:get, kind_url)).to have_been_made.once
      expect(a_request(:get, states_url)).to have_been_made.once
      expect(a_request(:get, types_url)).to have_been_made.once
    end
  end
end
