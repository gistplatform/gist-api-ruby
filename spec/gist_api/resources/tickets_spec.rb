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

    it "treats an empty tickets object as empty and preserves the ascending cursor suffix " \
       "when following the next link" do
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
    it "fetches a ticket and unwraps the ticket envelope" do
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

  describe "#search" do
    let(:readonly_client) { GistAPI::Client.new(access_token: "sk-gist-read-only") }

    it "posts nested filter_query with time filters and returns a tickets List" do
      filter = [
        {
          "criteria" => [
            { "key" => "kind", "operator" => "=", "value" => "internal" },
            { "key" => "title", "operator" => "~", "value" => "refund" }
          ]
        },
        { "criteria" => [{ "key" => "ticket_state_id", "operator" => "IN", "value" => [3, 5] }] }
      ]
      url = "https://api.getgist.com/tickets/search?page=2&per_page=10&order_by=created_at" \
            "&order=asc&created_since=1735000000&updated_since=1735000100"
      page = { "first" => url, "last" => url }
      payload = JSON.generate("filter_query" => filter)
      stub_request(:post, url)
        .with(
          body: payload,
          headers: {
            "Authorization" => "Bearer sk-gist-read-only",
            "Content-Type" => "application/json"
          }
        )
        .to_return(status: 200, body: JSON.generate("tickets" => [ticket], "pages" => page))

      list = readonly_client.tickets.search(
        filter,
        page: 2, per_page: 10, order_by: "created_at", order: "asc",
        created_since: 1_735_000_000, updated_since: 1_735_000_100
      )

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([ticket])
      expect(list.pages).to eq(page)
      expect(list.next_page?).to be(false)
      expect(list.next_page).to be_nil
      expect(
        a_request(:post, url).with(
          body: payload,
          headers: {
            "Authorization" => "Bearer sk-gist-read-only",
            "Content-Type" => "application/json"
          }
        )
      ).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/tickets/search})).not_to have_been_made
    end

    it "re-POSTs the same original body across cursor pages and stops at an empty tickets object" do
      filter = [
        { "criteria" => [{ "key" => "title", "operator" => "~", "value" => "refund" }] },
        { "criteria" => [{ "key" => "ticket_state_id", "operator" => "IN", "value" => [3, 5] }] }
      ]
      payload = JSON.generate("filter_query" => filter)
      other_ticket = ticket.merge("id" => 8, "number" => 43, "title" => "Billing")
      cursor = "WyJ1cGRhdGVkX2F0IiwiYXNjIiwxNzM1MDAwMDAwMDAwMDAwLDdd.1735000001000000"
      next_cursor = "WyJ1cGRhdGVkX2F0IiwiYXNjIiwxNzM1MDAwMDAwMDAwMDAwLDhd.1735000001000000"
      base_url = "https://api.getgist.com/tickets/search?order_by=updated_at&order=asc&per_page=2" \
                 "&created_since=1735000000&updated_since=1735000100"
      next_url = "#{base_url}&starting_after=#{cursor}"
      last_url = "#{base_url}&starting_after=#{next_cursor}"
      stub_request(:post, "https://api.getgist.com/tickets/search")
        .with(
          body: '{"filter_query":[]}',
          headers: { "Authorization" => "Bearer sk-gist-read-only" }
        )
        .to_return(status: 200, body: JSON.generate("tickets" => {}))
      stub_request(:post, base_url)
        .with(body: payload, headers: { "Authorization" => "Bearer sk-gist-read-only" })
        .to_return(
          status: 200,
          body: JSON.generate(
            "tickets" => [ticket],
            "pages" => { "next" => next_url, "starting_after" => cursor }
          )
        )
      stub_request(:post, next_url)
        .with(body: payload)
        .to_return(
          status: 200,
          body: JSON.generate(
            "tickets" => [other_ticket],
            "pages" => { "next" => last_url, "starting_after" => next_cursor }
          )
        )
      stub_request(:post, last_url)
        .with(body: payload)
        .to_return(status: 200, body: JSON.generate("tickets" => {}))

      empty = readonly_client.tickets.search
      first_page = readonly_client.tickets.search(
        filter,
        order_by: "updated_at", order: "asc", per_page: 2,
        created_since: 1_735_000_000, updated_since: 1_735_000_100
      )
      expect(JSON.generate("filter_query" => filter)).to eq(payload)
      expect(first_page.to_a).to eq([ticket])
      expect(first_page.pages).to eq("next" => next_url, "starting_after" => cursor)
      expect(first_page.next_page?).to be(true)
      expect(a_request(:post, next_url)).not_to have_been_made

      filter.first["criteria"].first["value"] = "tampered"
      filter.last["criteria"].first["value"] << 99

      second_page = first_page.next_page
      expect(second_page.to_a).to eq([other_ticket])
      expect(second_page.pages).to eq("next" => last_url, "starting_after" => next_cursor)
      expect(second_page.next_page?).to be(true)
      expect(a_request(:post, last_url)).not_to have_been_made

      third_page = second_page.next_page
      expect(empty).to be_a(GistAPI::List)
      expect(empty).to be_empty
      expect(empty.to_a).to eq([])
      expect(empty.pages).to eq({})
      expect(empty.next_page?).to be(false)
      expect(empty.next_page).to be_nil
      expect(third_page).to be_a(GistAPI::List)
      expect(third_page.to_a).to eq([])
      expect(third_page.pages).to eq({})
      expect(third_page.next_page?).to be(false)
      expect(third_page.next_page).to be_nil
      expect(a_request(:post, "https://api.getgist.com/tickets/search").with(body: '{"filter_query":[]}'))
        .to have_been_made.once
      expect(a_request(:post, base_url).with(body: payload)).to have_been_made.once
      expect(a_request(:post, next_url).with(body: payload)).to have_been_made.once
      expect(a_request(:post, last_url).with(body: payload)).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/tickets/search})).not_to have_been_made
    end
  end

  describe "ticket search failures and transport" do
    it "stops auto-paging when pages.next repeats" do
      filter = [{ "criteria" => [{ "key" => "kind", "operator" => "=", "value" => "internal" }] }]
      payload = JSON.generate("filter_query" => filter)
      other_ticket = ticket.merge("id" => 8, "number" => 43, "title" => "Billing")
      first_url = "https://api.getgist.com/tickets/search?per_page=1"
      next_url = "https://api.getgist.com/tickets/search?per_page=1&starting_after=repeat"
      stub_request(:post, first_url).with(body: payload).to_return(
        status: 200,
        body: JSON.generate("tickets" => [ticket], "pages" => { "next" => next_url })
      )
      stub_request(:post, next_url).with(body: payload).to_return(
        status: 200,
        body: JSON.generate("tickets" => [other_ticket], "pages" => { "next" => next_url })
      )

      records = client.tickets.search(filter, per_page: 1).auto_paging_each.to_a

      expect(records).to eq([ticket, other_ticket])
      expect(a_request(:post, first_url).with(body: payload)).to have_been_made.once
      expect(a_request(:post, next_url).with(body: payload)).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/tickets/search})).not_to have_been_made
    end

    it "does not retry a 503 on search even with retries enabled" do
      retrying_client = GistAPI::Client.new(access_token: "sk-gist-read-only", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      url = "https://api.getgist.com/tickets/search?page=1"
      stub_request(:post, url)
        .with(body: '{"filter_query":[]}')
        .to_return(status: 503, body: JSON.generate("status" => "error", "errors" => "Unavailable"))

      expect { retrying_client.tickets.search([], page: 1) }.to raise_error(GistAPI::ServerError) do |error|
        expect(error.status).to eq(503)
        expect(error.message).to eq("Unavailable")
      end
      expect(a_request(:post, url).with(body: '{"filter_query":[]}')).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/tickets/search})).not_to have_been_made
    end

    it "raises mapped errors for invalid search input, credentials, scope and unavailable workspaces" do
      urls = {
        invalid_filter: "https://api.getgist.com/tickets/search?page=1",
        pagination: "https://api.getgist.com/tickets/search?page=0",
        unauthorized: "https://api.getgist.com/tickets/search?order=desc",
        forbidden: "https://api.getgist.com/tickets/search?order=asc",
        missing: "https://api.getgist.com/tickets/search?per_page=1",
        errors: "https://api.getgist.com/tickets/search?per_page=2"
      }
      stub_request(:post, urls[:invalid_filter]).with(body: '{"filter_query":"bad"}').to_return(
        status: 400,
        body: JSON.generate(
          "errors" => [
            {
              "code" => "invalid_parameters",
              "message" => "filter_query must be an array of blocks with criteria"
            }
          ]
        )
      )
      stub_request(:post, urls[:pagination]).with(body: '{"filter_query":[]}').to_return(
        status: 400,
        body: JSON.generate(
          "errors" => [{ "code" => "invalid_parameters", "message" => "Invalid ticket pagination" }]
        )
      )
      stub_request(:post, urls[:unauthorized]).with(body: '{"filter_query":[]}').to_return(
        status: 401,
        body: JSON.generate(
          "errors" => [
            { "code" => "authentication_failed", "message" => "Access token is missing in the request" }
          ]
        )
      )
      stub_request(:post, urls[:forbidden]).with(body: '{"filter_query":[]}').to_return(
        status: 403,
        body: JSON.generate("errors" => [{ "code" => "action_forbidden", "message" => "Forbidden" }])
      )
      stub_request(:post, urls[:missing]).with(body: '{"filter_query":[]}').to_return(
        status: 404,
        body: JSON.generate(
          "errors" => [
            { "code" => "not_found", "field" => "id", "value" => nil, "message" => "Couldn't find Ticket" }
          ]
        )
      )
      stub_request(:post, urls[:errors]).with(body: '{"filter_query":[]}').to_return(
        status: 200,
        body: JSON.generate("errors" => ["Something went wrong. Please try again later."])
      )

      expect { client.tickets.search("bad", page: 1) }.to raise_error(GistAPI::BadRequestError) do |error|
        expect(error.status).to eq(400)
        expect(error.code).to eq("invalid_parameters")
        expect(error.message).to eq("filter_query must be an array of blocks with criteria")
      end
      expect { client.tickets.search([], page: 0) }.to raise_error(GistAPI::BadRequestError) do |error|
        expect(error.status).to eq(400)
        expect(error.code).to eq("invalid_parameters")
        expect(error.message).to eq("Invalid ticket pagination")
      end
      expect { client.tickets.search([], order: "desc") }
        .to raise_error(GistAPI::AuthenticationError) do |error|
          expect(error.status).to eq(401)
          expect(error.code).to eq("authentication_failed")
          expect(error.message).to eq("Access token is missing in the request")
        end
      expect { client.tickets.search([], order: "asc") }.to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("Forbidden")
      end
      expect { client.tickets.search([], per_page: 1) }.to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Ticket")
      end
      expect { client.tickets.search([], per_page: 2) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(200)
          expect(error.message).to eq("Something went wrong. Please try again later.")
        end
      expect(a_request(:post, urls[:invalid_filter])).to have_been_made.once
      expect(a_request(:post, urls[:pagination])).to have_been_made.once
      expect(a_request(:post, urls[:unauthorized])).to have_been_made.once
      expect(a_request(:post, urls[:forbidden])).to have_been_made.once
      expect(a_request(:post, urls[:missing])).to have_been_made.once
      expect(a_request(:post, urls[:errors])).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/tickets/search})).not_to have_been_made
    end
  end

  describe "#create" do
    let(:customer_ticket) do
      ticket.merge(
        "id" => 7, "kind" => "customer", "title" => "Refund",
        "description" => "Charged twice", "company_id" => 12,
        "team_assigned_id" => nil, "linked_conversation_id" => nil
      )
    end

    it "posts a customer ticket with contact, message, actor and fields and unwraps the 201 ticket envelope" do
      url = "https://api.getgist.com/tickets"
      payload = {
        "ticket_type_id" => 9,
        "ticket_state_id" => 3,
        "company_id" => 12,
        "title" => "Refund",
        "description" => "Charged twice",
        "fields" => { "14" => "Size", "15" => true },
        "skip_notifications" => false,
        "contact" => { "email" => "ada@example.com" },
        "message" => { "body" => "I was charged twice", "from" => { "type" => "contact" } },
        "teammate_id" => 5
      }
      fields = { "14" => "Size", "15" => true }
      stub_request(:post, url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 201, body: JSON.generate("ticket" => customer_ticket))

      result = client.tickets.create(
        ticket_type_id: 9, ticket_state_id: 3, company_id: 12,
        title: "Refund", description: "Charged twice",
        fields: fields, skip_notifications: false,
        contact: { email: "ada@example.com" },
        message: { body: "I was charged twice", from: { type: "contact" } },
        teammate_id: 5
      )

      expect(result).to eq(customer_ticket)
      expect(fields).to eq("14" => "Size", "15" => true)
      expect(
        a_request(:post, url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
    end

    it "creates internal tickets with omitted and explicit null team and a customer message from a teammate" do
      url = "https://api.getgist.com/tickets"
      internal_ticket = ticket.merge(
        "id" => 8, "title" => "Stock", "team_assigned_id" => 6, "teammate_assigned_id" => 5
      )
      null_team_ticket = internal_ticket.merge("id" => 9, "team_assigned_id" => nil)
      customer_ticket = ticket.merge(
        "id" => 10, "kind" => "customer", "title" => "Follow up",
        "team_assigned_id" => nil, "teammate_assigned_id" => nil
      )
      internal = {
        "ticket_type_id" => 10, "title" => "Stock", "contact" => { "id" => 42 },
        "conversation_id" => 77, "teammate_assigned_id" => 5, "from" => { "type" => "bot" }
      }
      explicit_null = {
        "ticket_type_id" => 10, "title" => "Stock", "contact" => { "id" => 42 },
        "conversation_id" => 77, "team_assigned_id" => nil, "teammate_assigned_id" => 5,
        "from" => { "type" => "bot" }
      }
      teammate_message = {
        "ticket_type_id" => 9, "title" => "Follow up", "contact" => { "user_id" => "buyer-1" },
        "message" => {
          "body" => "We are on it",
          "from" => { "type" => "teammate", "email" => "ada@example.com" }
        },
        "email" => "ada@example.com", "skip_notifications" => false
      }
      stub_request(:post, url).with(body: JSON.generate(internal)).to_return(
        status: 201, body: JSON.generate("ticket" => internal_ticket)
      )
      stub_request(:post, url).with(body: JSON.generate(explicit_null)).to_return(
        status: 201, body: JSON.generate("ticket" => null_team_ticket)
      )
      stub_request(:post, url).with(body: JSON.generate(teammate_message)).to_return(
        status: 201, body: JSON.generate("ticket" => customer_ticket)
      )

      first = client.tickets.create(
        ticket_type_id: 10, title: "Stock", contact: { id: 42 },
        conversation_id: 77, teammate_assigned_id: 5, from: { type: "bot" }
      )
      second = client.tickets.create(
        ticket_type_id: 10, title: "Stock", contact: { id: 42 }, conversation_id: 77,
        team_assigned_id: nil, teammate_assigned_id: 5, from: { type: "bot" }
      )
      third = client.tickets.create(
        ticket_type_id: 9, title: "Follow up", contact: { user_id: "buyer-1" },
        message: { body: "We are on it", from: { type: "teammate", email: "ada@example.com" } },
        email: "ada@example.com", skip_notifications: false
      )

      expect(first["team_assigned_id"]).to eq(6)
      expect(second["team_assigned_id"]).to be_nil
      expect(third).to eq(customer_ticket)
      expect(a_request(:post, url).with(body: JSON.generate(internal))).to have_been_made.once
      expect(a_request(:post, url).with(body: JSON.generate(explicit_null))).to have_been_made.once
      expect(a_request(:post, url).with(body: JSON.generate(teammate_message))).to have_been_made.once
      expect(a_request(:post, url)).to have_been_made.times(3)
    end
  end

  describe "#update" do
    it "patches ticket attributes and unwraps the ticket envelope" do
      url = "https://api.getgist.com/tickets/7"
      payload = {
        "title" => "Recount",
        "description" => nil,
        "company_id" => 12,
        "ticket_state_id" => 3,
        "ticket_type_id" => 9,
        "from" => { "type" => "bot" }
      }
      updated = ticket.merge(
        "title" => "Recount", "description" => nil,
        "company_id" => 12, "ticket_state_id" => 3
      )
      stub_request(:patch, url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate("ticket" => updated))

      result = client.tickets.update(
        7,
        title: "Recount", description: nil, company_id: 12,
        ticket_state_id: 3, ticket_type_id: 9, from: { type: "bot" }
      )

      expect(result).to eq(updated)
      expect(
        a_request(:patch, url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
    end

    it "preserves false skip_notifications and custom fields without adding contact, message or assignment overrides" do
      url = "https://api.getgist.com/tickets/7"
      fields = { "14" => "Billing", "15" => nil, "16" => 3, "17" => false }
      payload = {
        "title" => "Recount",
        "fields" => fields,
        "skip_notifications" => false,
        "from" => { "type" => "teammate", "teammate_id" => 5 }
      }
      updated = ticket.merge("title" => "Recount")
      stub_request(:patch, url)
        .with(body: JSON.generate(payload))
        .to_return(status: 200, body: JSON.generate("ticket" => updated))

      result = client.tickets.update(
        7,
        title: "Recount", fields: fields, skip_notifications: false,
        from: { type: "teammate", teammate_id: 5 }
      )

      expect(result).to eq(updated)
      expect(fields).to eq("14" => "Billing", "15" => nil, "16" => 3, "17" => false)
      expect(
        a_request(:patch, url).with(body: JSON.generate(payload))
      ).to have_been_made.once
    end
  end

  describe "ticket write failures and local validation" do
    it "rejects invalid ticket ids on update before making any request" do
      [nil, "", " ", ".", ".."].each do |invalid|
        message = [nil, "", " "].include?(invalid) ? "id is required" : "id is invalid"
        expect { client.tickets.update(invalid, title: "Changed") }
          .to raise_error(ArgumentError, message)
      end
      expect(a_request(:patch, %r{\Ahttps://api\.getgist\.com/tickets/})).not_to have_been_made
    end

    it "maps validation and scope denial and never replays POST or PATCH after a lost response" do
      create_url = "https://api.getgist.com/tickets"
      update_url = "https://api.getgist.com/tickets/7"
      base = { "ticket_type_id" => 9, "title" => "Refund", "contact" => { "id" => 42 } }
      invalid_payload = base.merge("title" => "")
      denied_payload = base.merge("title" => "Denied")
      validation_error = {
        "code" => "not_valid", "field" => "title", "value" => nil, "message" => "Enter a title."
      }
      stub_request(:post, create_url).with(body: JSON.generate(invalid_payload)).to_return(
        status: 422, body: JSON.generate("errors" => [validation_error])
      )
      stub_request(:post, create_url).with(body: JSON.generate(denied_payload)).to_return(
        status: 403,
        body: JSON.generate("errors" => [{ "code" => "action_forbidden", "message" => "Forbidden" }])
      )
      stub_request(:patch, update_url).with(body: '{"title":"Denied"}').to_return(
        status: 403,
        body: JSON.generate("errors" => [{ "code" => "action_forbidden", "message" => "Forbidden" }])
      )

      expect { client.tickets.create(ticket_type_id: 9, title: "", contact: { id: 42 }) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("not_valid")
          expect(error.message).to eq("Enter a title.")
          expect(error.errors).to eq([validation_error])
        end
      expect { client.tickets.create(ticket_type_id: 9, title: "Denied", contact: { id: 42 }) }
        .to raise_error(GistAPI::PermissionError) do |error|
          expect(error.status).to eq(403)
          expect(error.code).to eq("action_forbidden")
          expect(error.message).to eq("Forbidden")
        end
      expect { client.tickets.update(7, title: "Denied") }
        .to raise_error(GistAPI::PermissionError) do |error|
          expect(error.status).to eq(403)
          expect(error.code).to eq("action_forbidden")
          expect(error.message).to eq("Forbidden")
        end
      expect(a_request(:post, create_url)).to have_been_made.twice
      expect(a_request(:patch, update_url)).to have_been_made.once

      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      lost_create = base.merge("title" => "Lost")
      stub_request(:post, create_url).with(body: JSON.generate(lost_create)).to_raise(Net::ReadTimeout)
      lost_update_url = "https://api.getgist.com/tickets/8"
      stub_request(:patch, lost_update_url).with(body: '{"title":"Lost"}').to_raise(Net::ReadTimeout)
      unavailable_url = "https://api.getgist.com/tickets/9"
      stub_request(:patch, unavailable_url).with(body: '{"title":"Unavailable"}').to_return(
        status: 503, body: JSON.generate("status" => "error", "errors" => "Unavailable")
      )

      expect { retrying.tickets.create(ticket_type_id: 9, title: "Lost", contact: { id: 42 }) }
        .to raise_error(GistAPI::ConnectionError) do |error|
          expect(error.cause).to be_a(Net::ReadTimeout)
        end
      expect { retrying.tickets.update(8, title: "Lost") }
        .to raise_error(GistAPI::ConnectionError) do |error|
          expect(error.cause).to be_a(Net::ReadTimeout)
        end
      expect { retrying.tickets.update(9, title: "Unavailable") }
        .to raise_error(GistAPI::ServerError) do |error|
          expect(error.status).to eq(503)
          expect(error.message).to eq("Unavailable")
        end
      expect(a_request(:post, create_url).with(body: JSON.generate(lost_create))).to have_been_made.once
      expect(a_request(:patch, lost_update_url)).to have_been_made.once
      expect(a_request(:patch, unavailable_url)).to have_been_made.once
    end
  end

  describe "#messages" do
    let(:note) do
      {
        "id" => 21,
        "ticket_id" => 7,
        "message_type" => "note",
        "is_inbound" => false,
        "created_at" => 1_735_000_200,
        "updated_at" => 1_735_000_200,
        "channel" => "api",
        "author" => { "type" => "teammate", "id" => 5, "email" => "ada@example.com" },
        "body" => "Stock checked"
      }
    end

    it "requests notes with paging filters and returns a messages List" do
      url = "https://api.getgist.com/tickets/7/messages?page=2&per_page=50&order_by=created_at&order=desc"
      page = { "first" => url, "last" => url }
      stub_request(:get, url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 200, body: JSON.generate("messages" => [note], "pages" => page))

      list = client.tickets.messages(7, page: 2, per_page: 50, order_by: "created_at", order: "desc")

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([note])
      expect(list.pages).to eq(page)
      expect(list.next_page?).to be(false)
      expect(a_request(:get, url).with(headers: { "Authorization" => "Bearer tok" })).to have_been_made.once
      expect(
        a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
      ).to have_been_made.once
    end

    it "preserves cursor order and returns an empty messages array page" do
      cursor = "WyJ1cGRhdGVkX2F0IiwiYXNjIiwxNzM1MDAwMTUwMDAwMDAwLDdd.1735000200000000"
      next_cursor = "WyJ1cGRhdGVkX2F0IiwiYXNjIiwxNzM1MDAwMTAwMDAwMDAwLDZd.1735000200000000"
      url = "https://api.getgist.com/tickets/7/messages?per_page=1&order_by=updated_at&order=asc" \
            "&starting_after=#{cursor}"
      next_url = "https://api.getgist.com/tickets/7/messages?per_page=1&order_by=updated_at&order=asc" \
                 "&starting_after=#{next_cursor}"
      stub_request(:get, url).to_return(
        status: 200,
        body: JSON.generate("messages" => [note], "pages" => { "next" => next_url, "starting_after" => cursor })
      )
      stub_request(:get, next_url).to_return(
        status: 200,
        body: JSON.generate("messages" => [], "pages" => {})
      )

      first_page = client.tickets.messages(
        7, per_page: 1, order_by: "updated_at", order: "asc", starting_after: cursor
      )
      expect(first_page.to_a).to eq([note])
      expect(first_page.pages).to eq("next" => next_url, "starting_after" => cursor)
      expect(first_page.next_page?).to be(true)
      expect(a_request(:get, next_url)).not_to have_been_made

      empty_page = first_page.next_page
      expect(empty_page).to be_a(GistAPI::List)
      expect(empty_page).to be_empty
      expect(empty_page.to_a).to eq([])
      expect(empty_page.pages).to eq({})
      expect(empty_page.next_page?).to be(false)
      expect(empty_page.next_page).to be_nil
      expect(a_request(:get, url)).to have_been_made.once
      expect(a_request(:get, next_url)).to have_been_made.once
    end
  end

  describe "#add_note" do
    let(:note) do
      {
        "id" => 21,
        "ticket_id" => 7,
        "message_type" => "note",
        "is_inbound" => false,
        "created_at" => 1_735_000_200,
        "updated_at" => 1_735_000_200,
        "channel" => "api",
        "author" => { "type" => "teammate", "id" => 5, "email" => "ada@example.com" },
        "body" => "Stock checked"
      }
    end

    it "posts a private note with actor and unwraps the message envelope" do
      url = "https://api.getgist.com/tickets/7/messages"
      payload = { "teammate_id" => 5, "body" => "Stock checked", "message_type" => "note" }
      stub_request(:post, url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate("message" => note, "extra" => "ignored"))

      result = client.tickets.add_note(7, teammate_id: 5, body: "Stock checked", message_type: "note")

      expect(result).to eq(note)
      expect(
        a_request(:post, url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/conversations/})).not_to have_been_made
    end

    it "accepts bot and email actors and rejects a public reply" do
      url = "https://api.getgist.com/tickets/7/messages"
      bot_note = note.merge("id" => 22, "author" => { "type" => "bot" }, "body" => "Automated note")
      human_note = note.merge("id" => 23, "body" => "Reviewing")
      bot_payload = { "from" => { "type" => "bot" }, "body" => "Automated note" }
      human_payload = { "email" => "ada@example.com", "body" => "Reviewing" }
      reply_payload = { "teammate_id" => 5, "body" => "Public?", "message_type" => "reply" }
      stub_request(:post, url).with(body: JSON.generate(bot_payload)).to_return(
        status: 200, body: JSON.generate("message" => bot_note)
      )
      stub_request(:post, url).with(body: JSON.generate(human_payload)).to_return(
        status: 200, body: JSON.generate("message" => human_note)
      )
      stub_request(:post, url).with(body: JSON.generate(reply_payload)).to_return(
        status: 422,
        body: JSON.generate(
          "errors" => [
            { "code" => "internal_ticket_notes_only", "message" => "Internal tickets accept notes only." }
          ]
        )
      )

      bot_result = client.tickets.add_note(7, from: { type: "bot" }, body: "Automated note")
      human_result = client.tickets.add_note(7, email: "ada@example.com", body: "Reviewing")

      expect(bot_result).to eq(bot_note)
      expect(bot_result["author"]).to eq("type" => "bot")
      expect(human_result).to eq(human_note)
      expect(human_result["author"]).to include("type" => "teammate", "email" => "ada@example.com")
      expect { client.tickets.add_note(7, teammate_id: 5, body: "Public?", message_type: "reply") }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("internal_ticket_notes_only")
          expect(error.message).to eq("Internal tickets accept notes only.")
        end
      expect(a_request(:post, url).with(body: JSON.generate(bot_payload))).to have_been_made.once
      expect(a_request(:post, url).with(body: JSON.generate(human_payload))).to have_been_made.once
      expect(a_request(:post, url).with(body: JSON.generate(reply_payload))).to have_been_made.once
      expect(a_request(:post, %r{\Ahttps://api\.getgist\.com/conversations/})).not_to have_been_made
    end
  end

  describe "#assign" do
    it "assigns a teammate and unwraps the ticket envelope" do
      url = "https://api.getgist.com/tickets/7/assign"
      assigned = ticket.merge("teammate_assigned_id" => 5, "team_assigned_id" => nil)
      payload = { "assignee_id" => 5, "from" => { "type" => "bot" } }
      stub_request(:patch, url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate("ticket" => assigned, "extra" => "ignored"))

      result = client.tickets.assign(7, assignee_id: 5, from: { type: "bot" })

      expect(result).to eq(assigned)
      expect(result["teammate_assigned_id"]).to eq(5)
      expect(result["team_assigned_id"]).to be_nil
      expect(
        a_request(:patch, url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
    end

    it "assigns a team and clears the assignment with explicit null" do
      url = "https://api.getgist.com/tickets/7/assign"
      team_ticket = ticket.merge("team_assigned_id" => 9, "teammate_assigned_id" => nil)
      unassigned = ticket.merge("team_assigned_id" => nil, "teammate_assigned_id" => nil)
      team_payload = { "assignee_id" => 9, "assignee_type" => "team" }
      null_payload = { "assignee_id" => nil }
      stub_request(:patch, url).with(body: JSON.generate(team_payload)).to_return(
        status: 200, body: JSON.generate("ticket" => team_ticket)
      )
      stub_request(:patch, url).with(body: JSON.generate(null_payload)).to_return(
        status: 200, body: JSON.generate("ticket" => unassigned)
      )

      team_result = client.tickets.assign(7, assignee_id: 9, assignee_type: "team")
      cleared_result = client.tickets.assign(7, assignee_id: nil)

      expect(team_result["team_assigned_id"]).to eq(9)
      expect(team_result["teammate_assigned_id"]).to be_nil
      expect(cleared_result["team_assigned_id"]).to be_nil
      expect(a_request(:patch, url).with(body: JSON.generate(team_payload))).to have_been_made.once
      expect(a_request(:patch, url).with(body: JSON.generate(null_payload))).to have_been_made.once
      expect(a_request(:patch, url).with(body: '{"assignee_id":null}')).to have_been_made.once
    end
  end

  describe "#change_status" do
    it "closes a ticket and unwraps the ticket envelope" do
      url = "https://api.getgist.com/tickets/7/status"
      closed = ticket.merge("state" => "closed", "snoozed_until" => nil)
      payload = { "state" => "closed", "from" => { "type" => "bot" } }
      stub_request(:patch, url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate("ticket" => closed, "extra" => "ignored"))

      result = client.tickets.change_status(7, state: "closed", from: { type: "bot" })

      expect(result).to eq(closed)
      expect(result["state"]).to eq("closed")
      expect(result["snoozed_until"]).to be_nil
      expect(
        a_request(:patch, url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
    end

    it "snoozes until an explicit timestamp and surfaces the customer-ticket refusal" do
      url = "https://api.getgist.com/tickets/7/status"
      customer_url = "https://api.getgist.com/tickets/8/status"
      wake = 1_800_000_000
      snoozed = ticket.merge("state" => "snoozed", "snoozed_until" => wake)
      payload = { "state" => "snoozed", "snooze_until" => wake, "email" => "ada@example.com" }
      stub_request(:patch, url).with(body: JSON.generate(payload)).to_return(
        status: 200, body: JSON.generate("ticket" => snoozed)
      )
      stub_request(:patch, customer_url).with(
        body: JSON.generate("state" => "closed", "teammate_id" => 5)
      ).to_return(
        status: 422,
        body: JSON.generate(
          "errors" => [
            { "code" => "use_conversation", "message" => "Use the conversation for this customer ticket." }
          ]
        )
      )

      result = client.tickets.change_status(
        7, state: "snoozed", snooze_until: wake, email: "ada@example.com"
      )
      expect(result["state"]).to eq("snoozed")
      expect(result["snoozed_until"]).to eq(wake)
      expect { client.tickets.change_status(8, state: "closed", teammate_id: 5) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("use_conversation")
          expect(error.message).to eq("Use the conversation for this customer ticket.")
        end
      expect(a_request(:patch, url).with(body: JSON.generate(payload))).to have_been_made.once
      expect(a_request(:patch, customer_url)).to have_been_made.once
      expect(a_request(:post, %r{\Ahttps://api\.getgist\.com/conversations/})).not_to have_been_made
    end
  end

  describe "ticket private activity failures and transport" do
    it "rejects invalid ticket ids before making any request" do
      [nil, "", " ", ".", ".."].each do |invalid|
        message = [nil, "", " "].include?(invalid) ? "ticket_id is required" : "ticket_id is invalid"
        expect { client.tickets.messages(invalid) }.to raise_error(ArgumentError, message)
        expect { client.tickets.add_note(invalid, body: "Note") }.to raise_error(ArgumentError, message)
        expect { client.tickets.assign(invalid, assignee_id: 5) }.to raise_error(ArgumentError, message)
        expect { client.tickets.change_status(invalid, state: "closed") }.to raise_error(ArgumentError, message)
      end
      expect { client.tickets.add_note(7, "bad") }.to raise_error(ArgumentError, "attributes must be a Hash")
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/tickets/})).not_to have_been_made
    end

    it "maps malformed paging, auth, scope, unavailable and validation errors" do
      messages_url = "https://api.getgist.com/tickets/7/messages"
      note_url = "https://api.getgist.com/tickets/8/messages"
      assign_url = "https://api.getgist.com/tickets/7/assign"
      status_url = "https://api.getgist.com/tickets/9/status"
      customer_url = "https://api.getgist.com/tickets/10/messages"
      auth_body = JSON.generate("email" => "ada@example.com", "body" => "Note")
      blank_body = JSON.generate("teammate_id" => 5, "body" => " ")
      stub_request(:get, "#{messages_url}?page=0").to_return(
        status: 400,
        body: JSON.generate("errors" => [{ "code" => "invalid_parameters", "message" => "Invalid ticket pagination" }])
      )
      stub_request(:post, note_url).with(body: auth_body).to_return(
        status: 401,
        body: JSON.generate(
          "errors" => [{ "code" => "authentication_failed", "message" => "Access token is missing in the request" }]
        )
      )
      stub_request(:patch, assign_url).with(body: JSON.generate("assignee_id" => 5)).to_return(
        status: 403,
        body: JSON.generate("errors" => [{ "code" => "action_forbidden", "message" => "This API key is read only" }])
      )
      stub_request(:patch, status_url).with(body: JSON.generate("state" => "closed")).to_return(
        status: 404,
        body: JSON.generate(
          "errors" => [{ "code" => "not_found", "field" => "id", "value" => "9", "message" => "Couldn't find Ticket" }]
        )
      )
      stub_request(:post, note_url).with(body: blank_body).to_return(
        status: 422,
        body: JSON.generate(
          "errors" => [
            { "code" => "not_valid", "field" => "body", "message" => "Write a note within the message limit." }
          ]
        )
      )
      stub_request(:get, customer_url).to_return(
        status: 422,
        body: JSON.generate(
          "errors" => [
            { "code" => "use_conversation", "message" => "Use the conversation for this customer ticket." }
          ]
        )
      )

      expect { client.tickets.messages(7, page: 0) }.to raise_error(GistAPI::BadRequestError) do |error|
        expect(error.status).to eq(400)
        expect(error.code).to eq("invalid_parameters")
        expect(error.message).to eq("Invalid ticket pagination")
      end
      expect { client.tickets.add_note(8, email: "ada@example.com", body: "Note") }
        .to raise_error(GistAPI::AuthenticationError) do |error|
          expect(error.status).to eq(401)
          expect(error.code).to eq("authentication_failed")
          expect(error.message).to eq("Access token is missing in the request")
        end
      expect { client.tickets.assign(7, assignee_id: 5) }.to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("This API key is read only")
      end
      expect { client.tickets.change_status(9, state: "closed") }.to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Ticket")
      end
      expect { client.tickets.add_note(8, teammate_id: 5, body: " ") }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("not_valid")
          expect(error.message).to eq("Write a note within the message limit.")
        end
      expect { client.tickets.messages(10) }.to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("use_conversation")
        expect(error.message).to eq("Use the conversation for this customer ticket.")
      end
      expect(a_request(:get, "#{messages_url}?page=0")).to have_been_made.once
      expect(a_request(:post, note_url).with(body: auth_body)).to have_been_made.once
      expect(a_request(:patch, assign_url)).to have_been_made.once
      expect(a_request(:patch, status_url)).to have_been_made.once
      expect(a_request(:post, note_url).with(body: blank_body)).to have_been_made.once
      expect(a_request(:get, customer_url)).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/conversations/})).not_to have_been_made
    end

    it "retries 429 on writes and GET transient failures" do
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      messages_url = "https://api.getgist.com/tickets/7/messages"
      timeout_url = "https://api.getgist.com/tickets/6/messages"
      assign_url = "https://api.getgist.com/tickets/7/assign"
      status_url = "https://api.getgist.com/tickets/7/status"
      note_payload = { "teammate_id" => 5, "body" => "Retry note" }
      note = {
        "id" => 21, "ticket_id" => 7, "message_type" => "note",
        "author" => { "type" => "teammate", "id" => 5 }, "body" => "Retry note"
      }
      stub_request(:get, messages_url)
        .to_return(status: 503, body: JSON.generate("status" => "error", "errors" => "Unavailable"))
        .then.to_return(status: 200, body: JSON.generate("messages" => [], "pages" => {}))
      stub_request(:get, timeout_url)
        .to_raise(Net::ReadTimeout)
        .then.to_return(status: 200, body: JSON.generate("messages" => [], "pages" => {}))
      stub_request(:post, messages_url)
        .with(body: JSON.generate(note_payload))
        .to_return(status: 429, body: JSON.generate("message" => "Too many requests"))
        .then.to_return(status: 200, body: JSON.generate("message" => note))
      stub_request(:patch, assign_url)
        .with(body: JSON.generate("assignee_id" => 5))
        .to_return(status: 429, body: JSON.generate("message" => "Too many requests"))
        .then.to_return(
          status: 200,
          body: JSON.generate("ticket" => ticket.merge("teammate_assigned_id" => 5))
        )
      stub_request(:patch, status_url)
        .with(body: JSON.generate("state" => "closed"))
        .to_return(status: 429, body: JSON.generate("message" => "Too many requests"))
        .then.to_return(
          status: 200,
          body: JSON.generate("ticket" => ticket.merge("state" => "closed"))
        )

      expect(retrying.tickets.messages(7).to_a).to eq([])
      expect(retrying.tickets.messages(6).to_a).to eq([])
      expect(retrying.tickets.add_note(7, teammate_id: 5, body: "Retry note")).to eq(note)
      expect(retrying.tickets.assign(7, assignee_id: 5)["teammate_assigned_id"]).to eq(5)
      expect(retrying.tickets.change_status(7, state: "closed")["state"]).to eq("closed")
      expect(a_request(:get, messages_url)).to have_been_made.twice
      expect(a_request(:get, timeout_url)).to have_been_made.twice
      expect(a_request(:post, messages_url).with(body: JSON.generate(note_payload))).to have_been_made.twice
      expect(a_request(:patch, assign_url).with(body: JSON.generate("assignee_id" => 5))).to have_been_made.twice
      expect(
        a_request(:patch, status_url).with(body: JSON.generate("state" => "closed"))
      ).to have_been_made.twice
    end

    it "never retries uncertain writes after a read timeout or 503" do
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      note_url = "https://api.getgist.com/tickets/7/messages"
      assign_url = "https://api.getgist.com/tickets/8/assign"
      status_url = "https://api.getgist.com/tickets/9/status"
      note_body = JSON.generate("teammate_id" => 5, "body" => "Lost")
      assign_body = JSON.generate("assignee_id" => 5)
      status_body = JSON.generate("state" => "closed")
      stub_request(:post, note_url).with(body: note_body).to_raise(Net::ReadTimeout)
      stub_request(:patch, assign_url).with(body: assign_body).to_return(
        status: 503, body: JSON.generate("status" => "error", "errors" => "Unavailable")
      )
      stub_request(:patch, status_url).with(body: status_body).to_raise(Net::ReadTimeout)

      expect { retrying.tickets.add_note(7, teammate_id: 5, body: "Lost") }
        .to raise_error(GistAPI::ConnectionError) do |error|
          expect(error.cause).to be_a(Net::ReadTimeout)
        end
      expect { retrying.tickets.assign(8, assignee_id: 5) }
        .to raise_error(GistAPI::ServerError) do |error|
          expect(error.status).to eq(503)
          expect(error.message).to eq("Unavailable")
        end
      expect { retrying.tickets.change_status(9, state: "closed") }
        .to raise_error(GistAPI::ConnectionError) do |error|
          expect(error.cause).to be_a(Net::ReadTimeout)
        end
      expect(a_request(:post, note_url).with(body: note_body)).to have_been_made.once
      expect(a_request(:patch, assign_url).with(body: assign_body)).to have_been_made.once
      expect(a_request(:patch, status_url).with(body: status_body)).to have_been_made.once
    end
  end

  describe "#link" do
    it "links a conversation with an optional actor and unwraps the ticket envelope" do
      url = "https://api.getgist.com/tickets/7/link"
      linked = ticket.merge("linked_conversation_id" => 42)
      payload = { "conversation_id" => 42, "from" => { "type" => "bot" } }
      stub_request(:post, url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate("ticket" => linked, "extra" => "ignored"))

      result = client.tickets.link(7, conversation_id: 42, from: { type: "bot" })

      expect(result).to eq(linked)
      expect(result["linked_conversation_id"]).to eq(42)
      expect(
        a_request(:post, url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
    end

    it "rejects a conversation with a different contact" do
      url = "https://api.getgist.com/tickets/7/link"
      payload = { "conversation_id" => 43 }
      stub_request(:post, url)
        .with(body: JSON.generate(payload))
        .to_return(
          status: 422,
          body: JSON.generate(
            "errors" => [
              { "code" => "other_contact", "message" => "Choose a conversation with the same contact." }
            ]
          )
        )

      expect { client.tickets.link(7, conversation_id: 43) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("other_contact")
          expect(error.message).to eq("Choose a conversation with the same contact.")
        end
      expect(a_request(:post, url).with(body: JSON.generate(payload))).to have_been_made.once
    end
  end

  describe "#unlink" do
    it "sends conversation_id and optional actor in the DELETE JSON body and unwraps the ticket envelope" do
      url = "https://api.getgist.com/tickets/7/link"
      unlinked = ticket.merge("linked_conversation_id" => nil)
      payload = { "conversation_id" => 42, "teammate_id" => 5 }
      stub_request(:delete, url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate("ticket" => unlinked, "extra" => "ignored"))

      result = client.tickets.unlink(7, conversation_id: 42, teammate_id: 5)

      expect(result).to eq(unlinked)
      expect(result["linked_conversation_id"]).to be_nil
      expect(
        a_request(:delete, url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
      expect(a_request(:delete, %r{\Ahttps://api\.getgist\.com/tickets/7/link\?})).not_to have_been_made
    end

    it "keeps conversation_id out of the query and surfaces the shared ticket refusal" do
      url = "https://api.getgist.com/tickets/8/link"
      shared_url = "https://api.getgist.com/tickets/9/link"
      unlinked = ticket.merge("id" => 8, "linked_conversation_id" => nil)
      payload = { "conversation_id" => 42 }
      stub_request(:delete, url)
        .with(
          body: JSON.generate(payload),
          headers: { "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate("ticket" => unlinked))
      stub_request(:delete, shared_url)
        .with(
          body: JSON.generate(payload),
          headers: { "Content-Type" => "application/json" }
        )
        .to_return(
          status: 422,
          body: JSON.generate(
            "errors" => [
              { "code" => "shared", "message" => "A shared ticket cannot be unlinked or moved." }
            ]
          )
        )

      result = client.tickets.unlink(8, conversation_id: 42)

      expect(result["linked_conversation_id"]).to be_nil
      expect { client.tickets.unlink(9, conversation_id: 42) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("shared")
          expect(error.message).to eq("A shared ticket cannot be unlinked or moved.")
        end
      [url, shared_url].each do |endpoint|
        expect(
          a_request(:delete, endpoint).with do |request|
            request.uri.query.nil? && request.body == JSON.generate(payload)
          end
        ).to have_been_made.once
        expect(a_request(:delete, /\A#{Regexp.escape(endpoint)}\?/)).not_to have_been_made
      end
    end
  end

  describe "#share" do
    it "shares a ticket with an optional actor and unwraps the ticket envelope" do
      url = "https://api.getgist.com/tickets/7/share"
      shared = ticket.merge("shared" => true)
      payload = { "from" => { "type" => "bot" } }
      stub_request(:post, url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate("ticket" => shared, "extra" => "ignored"))

      result = client.tickets.share(7, from: { type: "bot" })

      expect(result).to eq(shared)
      expect(result["shared"]).to be(true)
      expect(
        a_request(:post, url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
    end

    it "allows omitted actor attrs and surfaces the shared ticket refusal" do
      url = "https://api.getgist.com/tickets/8/share"
      refused_url = "https://api.getgist.com/tickets/7/share"
      shared = ticket.merge("id" => 8, "shared" => true)
      stub_request(:post, url)
        .with(body: "{}", headers: { "Content-Type" => "application/json" })
        .to_return(status: 200, body: JSON.generate("ticket" => shared))
      stub_request(:post, refused_url)
        .with(body: "{}", headers: { "Content-Type" => "application/json" })
        .to_return(
          status: 422,
          body: JSON.generate(
            "errors" => [
              { "code" => "already_shared", "message" => "This conversation already shares a ticket." }
            ]
          )
        )

      result = client.tickets.share(8)

      expect(result).to eq(shared)
      expect { client.tickets.share(7) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("already_shared")
          expect(error.message).to eq("This conversation already shares a ticket.")
        end
      expect(a_request(:post, url).with(body: "{}")).to have_been_made.once
      expect(a_request(:post, refused_url).with(body: "{}")).to have_been_made.once
    end
  end

  describe "#delete" do
    it "sends no body and returns the deleted ticket" do
      url = "https://api.getgist.com/tickets/7"
      deleted = ticket.merge("title" => "Deleted ticket")
      stub_request(:delete, url)
        .with { |request| request.body.nil? && !request.headers.key?("Content-Type") }
        .to_return(status: 200, body: JSON.generate("ticket" => deleted, "extra" => "ignored"))

      result = client.tickets.delete(7)

      expect(result).to eq(deleted)
      expect(result["id"]).to eq(7)
      expect(
        a_request(:delete, url).with do |request|
          request.uri.query.nil? && request.body.nil? && !request.headers.key?("Content-Type")
        end
      ).to have_been_made.once
      expect(a_request(:delete, url)).to have_been_made.once
    end

    it "accepts an actor body and never replays a delete after a lost response" do
      url = "https://api.getgist.com/tickets/7"
      deleted = ticket.merge("id" => 7, "title" => "Deleted")
      payload = { "from" => { "type" => "bot" } }
      stub_request(:delete, url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate("ticket" => deleted))

      result = client.tickets.delete(7, from: { type: "bot" })

      expect(result).to eq(deleted)
      expect(
        a_request(:delete, url).with(
          body: JSON.generate(payload),
          headers: { "Content-Type" => "application/json" }
        )
      ).to have_been_made.once

      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      lost_url = "https://api.getgist.com/tickets/8"
      stub_request(:delete, lost_url).to_raise(Net::ReadTimeout)

      expect { retrying.tickets.delete(8) }
        .to raise_error(GistAPI::ConnectionError) do |error|
          expect(error.cause).to be_a(Net::ReadTimeout)
        end
      expect(a_request(:delete, lost_url)).to have_been_made.once
    end
  end

  describe "ticket link, share and deletion failures and transport" do
    it "rejects invalid ticket ids and attribute maps before making any request" do
      [nil, "", " ", ".", ".."].each do |invalid|
        ticket_message = [nil, "", " "].include?(invalid) ? "ticket_id is required" : "ticket_id is invalid"
        id_message = [nil, "", " "].include?(invalid) ? "id is required" : "id is invalid"
        expect { client.tickets.link(invalid, conversation_id: 42) }.to raise_error(ArgumentError, ticket_message)
        expect { client.tickets.unlink(invalid, conversation_id: 42) }.to raise_error(ArgumentError, ticket_message)
        expect { client.tickets.share(invalid) }.to raise_error(ArgumentError, ticket_message)
        expect { client.tickets.delete(invalid) }.to raise_error(ArgumentError, id_message)
      end
      expect { client.tickets.link(7, "bad") }.to raise_error(ArgumentError, "attributes must be a Hash")
      expect { client.tickets.unlink(7, "bad") }.to raise_error(ArgumentError, "attributes must be a Hash")
      expect { client.tickets.share(7, "bad") }.to raise_error(ArgumentError, "attributes must be a Hash")
      expect { client.tickets.delete(7, "bad") }.to raise_error(ArgumentError, "attributes must be a Hash")
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/tickets/})).not_to have_been_made
    end

    it "maps unlink body, auth, permission, unavailable and customer-ticket refusals" do
      unlink_url = "https://api.getgist.com/tickets/7/link"
      link_url = "https://api.getgist.com/tickets/8/link"
      share_url = "https://api.getgist.com/tickets/9/share"
      delete_url = "https://api.getgist.com/tickets/10"
      customer_url = "https://api.getgist.com/tickets/11/link"
      stub_request(:delete, unlink_url).with(body: '{"conversation_id":42}').to_return(
        status: 400,
        body: JSON.generate(
          "errors" => [{ "code" => "invalid_parameters", "message" => "Provide conversation_id in the JSON body." }]
        )
      )
      stub_request(:post, link_url).with(body: '{"conversation_id":42}').to_return(
        status: 401,
        body: JSON.generate(
          "errors" => [{ "code" => "authentication_failed", "message" => "Access token is missing in the request" }]
        )
      )
      stub_request(:post, share_url).with(body: "{}").to_return(
        status: 403,
        body: JSON.generate("errors" => [{ "code" => "action_forbidden", "message" => "This API key is read only" }])
      )
      stub_request(:delete, delete_url).to_return(
        status: 404,
        body: JSON.generate(
          "errors" => [{ "code" => "not_found", "field" => "id", "value" => "10", "message" => "Couldn't find Ticket" }]
        )
      )
      stub_request(:post, customer_url).with(body: '{"conversation_id":43}').to_return(
        status: 422,
        body: JSON.generate(
          "errors" => [
            { "code" => "use_conversation", "message" => "Use the conversation for this customer ticket." }
          ]
        )
      )

      expect { client.tickets.unlink(7, conversation_id: 42) }
        .to raise_error(GistAPI::BadRequestError) do |error|
          expect(error.status).to eq(400)
          expect(error.code).to eq("invalid_parameters")
          expect(error.message).to eq("Provide conversation_id in the JSON body.")
        end
      expect { client.tickets.link(8, conversation_id: 42) }
        .to raise_error(GistAPI::AuthenticationError) do |error|
          expect(error.status).to eq(401)
          expect(error.code).to eq("authentication_failed")
          expect(error.message).to eq("Access token is missing in the request")
        end
      expect { client.tickets.share(9) }.to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("This API key is read only")
      end
      expect { client.tickets.delete(10) }.to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Ticket")
      end
      expect { client.tickets.link(11, conversation_id: 43) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("use_conversation")
          expect(error.message).to eq("Use the conversation for this customer ticket.")
        end
      expect(a_request(:delete, unlink_url)).to have_been_made.once
      expect(a_request(:post, link_url)).to have_been_made.once
      expect(a_request(:post, share_url)).to have_been_made.once
      expect(a_request(:delete, delete_url)).to have_been_made.once
      expect(a_request(:post, customer_url)).to have_been_made.once
    end

    it "retries 429 on link, unlink, share and delete writes" do
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      link_url = "https://api.getgist.com/tickets/7/link"
      unlink_url = "https://api.getgist.com/tickets/8/link"
      share_url = "https://api.getgist.com/tickets/9/share"
      delete_url = "https://api.getgist.com/tickets/10"
      linked = ticket.merge("linked_conversation_id" => 42)
      unlinked = ticket.merge("id" => 8, "linked_conversation_id" => nil)
      shared = ticket.merge("id" => 9, "shared" => true)
      deleted = ticket.merge("id" => 10, "title" => "Deleted")
      link_body = { "conversation_id" => 42 }
      unlink_body = { "conversation_id" => 42 }
      stub_request(:post, link_url)
        .with(body: JSON.generate(link_body))
        .to_return(status: 429, body: JSON.generate("message" => "Too many requests"))
        .then.to_return(status: 200, body: JSON.generate("ticket" => linked))
      stub_request(:delete, unlink_url)
        .with(body: JSON.generate(unlink_body))
        .to_return(status: 429, body: JSON.generate("message" => "Too many requests"))
        .then.to_return(status: 200, body: JSON.generate("ticket" => unlinked))
      stub_request(:post, share_url)
        .with(body: "{}")
        .to_return(status: 429, body: JSON.generate("message" => "Too many requests"))
        .then.to_return(status: 200, body: JSON.generate("ticket" => shared))
      stub_request(:delete, delete_url)
        .to_return(status: 429, body: JSON.generate("message" => "Too many requests"))
        .then.to_return(status: 200, body: JSON.generate("ticket" => deleted))

      expect(retrying.tickets.link(7, conversation_id: 42)).to eq(linked)
      expect(retrying.tickets.unlink(8, conversation_id: 42)).to eq(unlinked)
      expect(retrying.tickets.share(9)).to eq(shared)
      expect(retrying.tickets.delete(10)).to eq(deleted)
      expect(a_request(:post, link_url).with(body: JSON.generate(link_body))).to have_been_made.twice
      expect(a_request(:delete, unlink_url).with(body: JSON.generate(unlink_body))).to have_been_made.twice
      expect(a_request(:post, share_url).with(body: "{}")).to have_been_made.twice
      expect(a_request(:delete, delete_url)).to have_been_made.twice
    end

    it "never retries uncertain link, unlink, share or delete writes after a read timeout or 503" do
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      link_url = "https://api.getgist.com/tickets/7/link"
      unlink_url = "https://api.getgist.com/tickets/8/link"
      share_url = "https://api.getgist.com/tickets/9/share"
      delete_url = "https://api.getgist.com/tickets/10"
      link_body = JSON.generate("conversation_id" => 42)
      unlink_body = JSON.generate("conversation_id" => 42)
      stub_request(:post, link_url).with(body: link_body).to_raise(Net::ReadTimeout)
      stub_request(:delete, unlink_url).with(body: unlink_body).to_return(
        status: 503, body: JSON.generate("status" => "error", "errors" => "Unavailable")
      )
      stub_request(:post, share_url).with(body: "{}").to_raise(Net::ReadTimeout)
      stub_request(:delete, delete_url).to_return(
        status: 503, body: JSON.generate("status" => "error", "errors" => "Unavailable")
      )

      expect { retrying.tickets.link(7, conversation_id: 42) }
        .to raise_error(GistAPI::ConnectionError) do |error|
          expect(error.cause).to be_a(Net::ReadTimeout)
        end
      expect { retrying.tickets.unlink(8, conversation_id: 42) }
        .to raise_error(GistAPI::ServerError) do |error|
          expect(error.status).to eq(503)
          expect(error.message).to eq("Unavailable")
        end
      expect { retrying.tickets.share(9) }
        .to raise_error(GistAPI::ConnectionError) do |error|
          expect(error.cause).to be_a(Net::ReadTimeout)
        end
      expect { retrying.tickets.delete(10) }
        .to raise_error(GistAPI::ServerError) do |error|
          expect(error.status).to eq(503)
          expect(error.message).to eq("Unavailable")
        end
      expect(a_request(:post, link_url).with(body: link_body)).to have_been_made.once
      expect(a_request(:delete, unlink_url).with(body: unlink_body)).to have_been_made.once
      expect(a_request(:post, share_url).with(body: "{}")).to have_been_made.once
      expect(a_request(:delete, delete_url)).to have_been_made.once
    end
  end
end
