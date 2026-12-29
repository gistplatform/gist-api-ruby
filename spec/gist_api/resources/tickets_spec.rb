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
end
