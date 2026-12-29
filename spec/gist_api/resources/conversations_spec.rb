# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Conversations do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#list" do
    it "requests conversations with query params and returns a List" do
      stub_request(:get, "https://api.getgist.com/conversations?status=open&page=2").to_return(
        status: 200,
        body: JSON.generate(
          "conversations" => [{ "id" => 1, "status" => "open" }],
          "pages" => {}
        )
      )

      list = client.conversations.list(status: "open", page: 2)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 1, "status" => "open" }])
      expect(
        a_request(:get, "https://api.getgist.com/conversations?status=open&page=2")
      ).to have_been_made.once
    end

    it "returns an empty List when conversations is an empty object" do
      stub_request(:get, "https://api.getgist.com/conversations").to_return(
        status: 200,
        body: JSON.generate("conversations" => {})
      )

      list = client.conversations.list

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([])
      expect(list).to be_empty
    end

    it "sends starting_after and order_by query params" do
      stub_request(
        :get,
        "https://api.getgist.com/conversations?starting_after=abc&order_by=updated_at"
      ).to_return(
        status: 200,
        body: JSON.generate("conversations" => [{ "id" => 2 }], "pages" => {})
      )

      list = client.conversations.list(starting_after: "abc", order_by: "updated_at")

      expect(list.to_a).to eq([{ "id" => 2 }])
      expect(
        a_request(:get, "https://api.getgist.com/conversations?starting_after=abc&order_by=updated_at")
      ).to have_been_made.once
    end
  end

  describe "#search" do
    it "POSTs the filter_query with query params and returns a List" do
      filter = [{ "field" => "state", "operator" => "=", "value" => "open" }]
      stub_request(:post, "https://api.getgist.com/conversations/search?per_page=1")
        .with(body: JSON.generate("filter_query" => filter))
        .to_return(
          status: 200,
          body: JSON.generate("conversations" => [{ "id" => 1 }], "pages" => {})
        )

      list = client.conversations.search(filter, per_page: 1)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 1 }])
      expect(
        a_request(:post, "https://api.getgist.com/conversations/search?per_page=1")
          .with(body: JSON.generate("filter_query" => filter))
      ).to have_been_made.once
    end

    it "sends an empty filter_query array when none is given" do
      stub_request(:post, "https://api.getgist.com/conversations/search")
        .with(body: '{"filter_query":[]}')
        .to_return(status: 200, body: JSON.generate("conversations" => [], "pages" => {}))

      client.conversations.search

      expect(
        a_request(:post, "https://api.getgist.com/conversations/search").with(body: '{"filter_query":[]}')
      ).to have_been_made.once
    end

    it "POSTs the same body when following pages.next" do
      filter = [{ "field" => "state", "operator" => "=", "value" => "open" }]
      next_url = "https://api.getgist.com/conversations/search?page=2&per_page=1"
      stub_request(:post, "https://api.getgist.com/conversations/search?per_page=1")
        .with(body: JSON.generate("filter_query" => filter))
        .to_return(
          status: 200,
          body: JSON.generate(
            "conversations" => [{ "id" => 1 }],
            "pages" => { "next" => next_url }
          )
        )
      stub_request(:post, next_url)
        .with(body: JSON.generate("filter_query" => filter))
        .to_return(
          status: 200,
          body: JSON.generate("conversations" => [{ "id" => 2 }], "pages" => {})
        )

      page1 = client.conversations.search(filter, per_page: 1)
      page2 = page1.next_page

      expect(page2).to be_a(GistAPI::List)
      expect(page2.to_a).to eq([{ "id" => 2 }])
      expect(
        a_request(:post, next_url).with(body: JSON.generate("filter_query" => filter))
      ).to have_been_made.once
    end

    it "auto-pages search results over POST" do
      filter = [{ "field" => "state", "operator" => "=", "value" => "open" }]
      next_url = "https://api.getgist.com/conversations/search?page=2&per_page=1"
      stub_request(:post, "https://api.getgist.com/conversations/search?per_page=1")
        .with(body: JSON.generate("filter_query" => filter))
        .to_return(
          status: 200,
          body: JSON.generate(
            "conversations" => [{ "id" => 1 }],
            "pages" => { "next" => next_url }
          )
        )
      stub_request(:post, next_url)
        .with(body: JSON.generate("filter_query" => filter))
        .to_return(
          status: 200,
          body: JSON.generate("conversations" => [{ "id" => 2 }], "pages" => {})
        )

      records = client.conversations.search(filter, per_page: 1).auto_paging_each.to_a

      expect(records).to eq([{ "id" => 1 }, { "id" => 2 }])
    end

    it "follows a cursor link with starting_after and posts the same body" do
      next_url = "https://api.getgist.com/conversations/search?starting_after=xyz"
      stub_request(:post, "https://api.getgist.com/conversations/search").to_return(
        status: 200,
        body: JSON.generate(
          "conversations" => [{ "id" => 1 }],
          "pages" => { "next" => next_url }
        )
      )
      stub_request(:post, next_url).with(body: '{"filter_query":[]}').to_return(
        status: 200,
        body: JSON.generate("conversations" => [{ "id" => 2 }], "pages" => {})
      )

      page2 = client.conversations.search.next_page

      expect(page2.to_a).to eq([{ "id" => 2 }])
      expect(
        a_request(:post, "https://api.getgist.com/conversations/search")
          .with(query: { "starting_after" => "xyz" }, body: '{"filter_query":[]}')
      ).to have_been_made.once
    end

    it "posts another host's next link against api.getgist.com" do
      stub_request(:post, "https://api.getgist.com/conversations/search").to_return(
        status: 200,
        body: JSON.generate(
          "conversations" => [{ "id" => 1 }],
          "pages" => { "next" => "https://evil.example/conversations/search?page=2" }
        )
      )
      stub_request(:post, "https://api.getgist.com/conversations/search?page=2")
        .with(body: '{"filter_query":[]}')
        .to_return(
          status: 200,
          body: JSON.generate("conversations" => [{ "id" => 2 }], "pages" => {})
        )

      page2 = client.conversations.search.next_page

      expect(page2.to_a).to eq([{ "id" => 2 }])
      expect(
        a_request(:post, "https://api.getgist.com/conversations/search").with(query: { "page" => "2" })
      ).to have_been_made.once
      expect(a_request(:post, %r{\Ahttps://evil\.example/})).not_to have_been_made
    end

    it "does not retry a 503 on search" do
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      url = "https://api.getgist.com/conversations/search"
      stub_request(:post, url).to_return(
        status: 503,
        body: JSON.generate("status" => "error", "errors" => "Unavailable")
      )

      expect { client.conversations.search }.to raise_error(GistAPI::ServerError)
      expect(a_request(:post, url)).to have_been_made.once
    end

    it "returns an empty List when conversations is an empty object" do
      stub_request(:post, "https://api.getgist.com/conversations/search").to_return(
        status: 200,
        body: JSON.generate("conversations" => {})
      )

      list = client.conversations.search

      expect(list).to be_a(GistAPI::List)
      expect(list).to be_empty
      expect(list.to_a).to eq([])
    end
  end

  describe "#find" do
    it "fetches a conversation by id and unwraps the conversation envelope" do
      stub_request(:get, "https://api.getgist.com/conversations/5").to_return(
        status: 200,
        body: JSON.generate("conversation" => { "id" => 5, "title" => "Help" })
      )

      conversation = client.conversations.find(5)

      expect(conversation).to eq("id" => 5, "title" => "Help")
      expect(a_request(:get, "https://api.getgist.com/conversations/5")).to have_been_made.once
    end

    it "raises ArgumentError for a nil id" do
      expect { client.conversations.find(nil) }.to raise_error(ArgumentError, "id is required")
    end
  end

  describe "#create" do
    it "posts the attributes and unwraps the conversation envelope" do
      stub_request(:post, "https://api.getgist.com/conversations").with(
        body: { "subject" => "Help" }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("conversation" => { "id" => 3, "subject" => "Help" })
      )

      conversation = client.conversations.create(subject: "Help")

      expect(conversation).to eq("id" => 3, "subject" => "Help")
      expect(
        a_request(:post, "https://api.getgist.com/conversations")
          .with(body: { "subject" => "Help" }.to_json)
      ).to have_been_made.once
    end
  end

  describe "#update" do
    it "patches the attributes and unwraps the conversation envelope" do
      stub_request(:patch, "https://api.getgist.com/conversations/5").with(
        body: { "title" => "Renamed" }.to_json
      ).to_return(
        status: 200,
        body: JSON.generate("conversation" => { "id" => 5, "title" => "Renamed" })
      )

      conversation = client.conversations.update(5, title: "Renamed")

      expect(conversation).to eq("id" => 5, "title" => "Renamed")
      expect(
        a_request(:patch, "https://api.getgist.com/conversations/5")
          .with(body: { "title" => "Renamed" }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil id" do
      expect { client.conversations.update(nil, title: "x") }.to raise_error(ArgumentError, "id is required")
    end

    it "sends snooze state attributes" do
      body = '{"state":"snoozed","snooze_until":1800000000,"teammate_id":9}'
      stub_request(:patch, "https://api.getgist.com/conversations/5").with(body: body).to_return(
        status: 200,
        body: JSON.generate("conversation" => { "id" => 5, "state" => "snoozed" })
      )

      conversation = client.conversations.update(
        5,
        state: "snoozed",
        snooze_until: 1_800_000_000,
        teammate_id: 9
      )

      expect(conversation).to eq("id" => 5, "state" => "snoozed")
      expect(
        a_request(:patch, "https://api.getgist.com/conversations/5").with(body: body)
      ).to have_been_made.once
    end
  end

  describe "#delete" do
    it "deletes a conversation by id and unwraps the conversation envelope" do
      stub_request(:delete, "https://api.getgist.com/conversations/5").to_return(
        status: 200,
        body: JSON.generate("conversation" => { "id" => 5, "deleted" => true })
      )

      result = client.conversations.delete(5)

      expect(result).to eq("id" => 5, "deleted" => true)
      expect(a_request(:delete, "https://api.getgist.com/conversations/5")).to have_been_made.once
    end
  end

  describe "#messages" do
    it "lists the messages of a conversation with query params" do
      stub_request(:get, "https://api.getgist.com/conversations/5/messages?page=3").to_return(
        status: 200,
        body: JSON.generate(
          "messages" => [{ "id" => 11, "body" => "Hi" }],
          "pages" => {}
        )
      )

      list = client.conversations.messages(5, page: 3)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 11, "body" => "Hi" }])
      expect(
        a_request(:get, "https://api.getgist.com/conversations/5/messages?page=3")
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil id" do
      expect { client.conversations.messages(nil) }.to raise_error(ArgumentError, "id is required")
    end
  end

  describe "#reply" do
    it "posts a message to the conversation and unwraps the message envelope" do
      stub_request(:post, "https://api.getgist.com/conversations/5/messages").with(
        body: { "body" => "Hello" }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("message" => { "id" => 12, "body" => "Hello" })
      )

      message = client.conversations.reply(5, body: "Hello")

      expect(message).to eq("id" => 12, "body" => "Hello")
      expect(
        a_request(:post, "https://api.getgist.com/conversations/5/messages")
          .with(body: { "body" => "Hello" }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError for a blank id" do
      expect { client.conversations.reply("", body: "Hello") }.to raise_error(ArgumentError, "id is required")
    end

    it "sends the keyword form as the message body" do
      stub_request(:post, "https://api.getgist.com/conversations/5/messages").with(
        body: '{"message_type":"note","body":"x"}'
      ).to_return(status: 201, body: JSON.generate("message" => { "id" => 12 }))

      expect(client.conversations.reply(5, message_type: "note", body: "x")).to eq("id" => 12)
      expect(
        a_request(:post, "https://api.getgist.com/conversations/5/messages")
          .with(body: '{"message_type":"note","body":"x"}')
      ).to have_been_made.once
    end

    it "sends a positional symbol-keyed Hash as the message body" do
      stub_request(:post, "https://api.getgist.com/conversations/5/messages").with(
        body: '{"message_type":"note","body":"x"}'
      ).to_return(status: 201, body: JSON.generate("message" => { "id" => 12 }))

      expect(client.conversations.reply(5, { message_type: "note", body: "x" })).to eq("id" => 12)
      expect(
        a_request(:post, "https://api.getgist.com/conversations/5/messages")
          .with(body: '{"message_type":"note","body":"x"}')
      ).to have_been_made.once
    end

    it "sends a positional string-keyed Hash as the message body" do
      stub_request(:post, "https://api.getgist.com/conversations/5/messages").with(
        body: '{"message_type":"note","body":"x"}'
      ).to_return(status: 201, body: JSON.generate("message" => { "id" => 12 }))

      expect(
        client.conversations.reply(5, { "message_type" => "note", "body" => "x" })
      ).to eq("id" => 12)
      expect(
        a_request(:post, "https://api.getgist.com/conversations/5/messages")
          .with(body: '{"message_type":"note","body":"x"}')
      ).to have_been_made.once
    end
  end

  describe "#assign" do
    it "patches the assign endpoint and unwraps the conversation envelope" do
      stub_request(:patch, "https://api.getgist.com/conversations/5/assign").with(
        body: { "teammate_id" => 9 }.to_json
      ).to_return(
        status: 200,
        body: JSON.generate("conversation" => { "id" => 5, "assignee_id" => 9 })
      )

      conversation = client.conversations.assign(5, teammate_id: 9)

      expect(conversation).to eq("id" => 5, "assignee_id" => 9)
      expect(
        a_request(:patch, "https://api.getgist.com/conversations/5/assign")
          .with(body: { "teammate_id" => 9 }.to_json)
      ).to have_been_made.once
    end

    it "merges a positional Hash with keyword attributes" do
      stub_request(:patch, "https://api.getgist.com/conversations/5/assign").with(
        body: '{"teammate_id":9,"assignee_id":3}'
      ).to_return(
        status: 200,
        body: JSON.generate("conversation" => { "id" => 5, "assignee_id" => 3 })
      )

      conversation = client.conversations.assign(5, { "teammate_id" => 9 }, assignee_id: 3)

      expect(conversation).to eq("id" => 5, "assignee_id" => 3)
      expect(
        a_request(:patch, "https://api.getgist.com/conversations/5/assign")
          .with(body: '{"teammate_id":9,"assignee_id":3}')
      ).to have_been_made.once
    end
  end

  describe "#unassign" do
    it "patches assign with a nil assignee_id overriding any given value" do
      stub_request(:patch, "https://api.getgist.com/conversations/5/assign").with(
        body: '{"teammate_id":9,"assignee_id":null}'
      ).to_return(
        status: 200,
        body: JSON.generate("conversation" => { "id" => 5, "assignee_id" => nil })
      )

      conversation = client.conversations.unassign(5, teammate_id: 9, assignee_id: 3)

      expect(conversation).to eq("id" => 5, "assignee_id" => nil)
      expect(
        a_request(:patch, "https://api.getgist.com/conversations/5/assign")
          .with(body: '{"teammate_id":9,"assignee_id":null}')
      ).to have_been_made.once
    end
  end

  describe "#prioritize" do
    it "patches the priority endpoint and unwraps the conversation envelope" do
      stub_request(:patch, "https://api.getgist.com/conversations/5/priority").with(
        body: { "priority" => "high" }.to_json
      ).to_return(
        status: 200,
        body: JSON.generate("conversation" => { "id" => 5, "priority" => "high" })
      )

      conversation = client.conversations.prioritize(5, priority: "high")

      expect(conversation).to eq("id" => 5, "priority" => "high")
      expect(
        a_request(:patch, "https://api.getgist.com/conversations/5/priority")
          .with(body: { "priority" => "high" }.to_json)
      ).to have_been_made.once
    end
  end

  describe "#counts" do
    it "fetches counts and unwraps the conversation_count envelope" do
      stub_request(:get, "https://api.getgist.com/conversations/count").to_return(
        status: 200,
        body: JSON.generate("conversation_count" => { "open" => 4, "closed" => 2 })
      )

      result = client.conversations.counts

      expect(result).to eq("open" => 4, "closed" => 2)
      expect(a_request(:get, "https://api.getgist.com/conversations/count")).to have_been_made.once
    end
  end

  describe "#team_counts" do
    it "fetches team counts and unwraps the conversation_count envelope" do
      stub_request(:get, "https://api.getgist.com/conversations/count/teams").to_return(
        status: 200,
        body: JSON.generate("conversation_count" => { "Support" => 3 })
      )

      result = client.conversations.team_counts

      expect(result).to eq("Support" => 3)
      expect(
        a_request(:get, "https://api.getgist.com/conversations/count/teams")
      ).to have_been_made.once
    end
  end

  describe "#teammate_counts" do
    it "fetches teammate counts and unwraps the conversation_count envelope" do
      stub_request(:get, "https://api.getgist.com/conversations/count/teammates").to_return(
        status: 200,
        body: JSON.generate("conversation_count" => { "Ada" => 5 })
      )

      result = client.conversations.teammate_counts

      expect(result).to eq("Ada" => 5)
      expect(
        a_request(:get, "https://api.getgist.com/conversations/count/teammates")
      ).to have_been_made.once
    end
  end

  describe "#tag" do
    it "posts tags to the conversation and returns the conversation" do
      stub_request(:post, "https://api.getgist.com/conversations/5/tags").with(
        body: { "tags" => ["billing"] }.to_json
      ).to_return(
        status: 200,
        body: JSON.generate("conversation" => { "id" => 5, "tags" => [{ "id" => 1, "name" => "billing" }] })
      )

      result = client.conversations.tag(5, tags: ["billing"])

      expect(result).to eq("id" => 5, "tags" => [{ "id" => 1, "name" => "billing" }])
      expect(
        a_request(:post, "https://api.getgist.com/conversations/5/tags")
          .with(body: { "tags" => ["billing"] }.to_json)
      ).to have_been_made.once
    end
  end

  describe "#untag" do
    it "deletes tags with a JSON body and returns the conversation" do
      stub_request(:delete, "https://api.getgist.com/conversations/5/tags").with(
        body: '{"message_id":1,"tag_id":2}'
      ).to_return(
        status: 200,
        body: JSON.generate("conversation" => { "id" => 5, "tags" => [] })
      )

      result = client.conversations.untag(5, message_id: 1, tag_id: 2)

      expect(result).to eq("id" => 5, "tags" => [])
      expect(
        a_request(:delete, "https://api.getgist.com/conversations/5/tags")
          .with(body: '{"message_id":1,"tag_id":2}')
      ).to have_been_made.once
    end
  end

  describe "#convert_to_ticket" do
    let(:ticket) do
      {
        "id" => 7,
        "number" => 42,
        "kind" => "customer",
        "title" => "Charged twice",
        "conversation_id" => 42,
        "team_assigned_id" => nil,
        "teammate_assigned_id" => nil
      }
    end

    it "posts conversion attributes and unwraps the 201 ticket envelope" do
      url = "https://api.getgist.com/conversations/42/convert"
      payload = {
        "ticket_type_id" => 9,
        "title" => "Charged twice",
        "skip_notifications" => false,
        "teammate_id" => 5
      }
      stub_request(:post, url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 201, body: JSON.generate("ticket" => ticket))

      result = client.conversations.convert_to_ticket(
        42, ticket_type_id: 9, title: "Charged twice", skip_notifications: false, teammate_id: 5
      )

      expect(result).to eq(ticket)
      expect(
        a_request(:post, url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
    end

    it "keeps the existing ticket in a duplicate conversion's 409 error" do
      url = "https://api.getgist.com/conversations/42/convert"
      payload = JSON.generate("ticket_type_id" => 9)
      stub_request(:post, url).with(body: payload).to_return(
        status: 201, body: JSON.generate("ticket" => ticket)
      ).then.to_return(status: 409, body: JSON.generate("ticket" => ticket))

      first = client.conversations.convert_to_ticket(42, ticket_type_id: 9)
      expect(first).to eq(ticket)

      expect { client.conversations.convert_to_ticket(42, ticket_type_id: 9) }
        .to raise_error(GistAPI::ApiError) do |error|
          expect(error).to be_instance_of(GistAPI::ApiError)
          expect(error.status).to eq(409)
          expect(error.message).to eq("HTTP 409")
          expect(JSON.parse(error.body)).to eq("ticket" => ticket)
        end
      expect(a_request(:post, url).with(body: payload)).to have_been_made.twice
      expect(a_request(:post, url)).to have_been_made.twice
    end
  end

  describe "ticket conversion failures and local validation" do
    it "rejects invalid conversation ids before making any request" do
      [nil, "", " ", ".", ".."].each do |invalid|
        message = [nil, "", " "].include?(invalid) ? "conversation_id is required" : "conversation_id is invalid"
        expect { client.conversations.convert_to_ticket(invalid, ticket_type_id: 9) }
          .to raise_error(ArgumentError, message)
      end
      expect(a_request(:post, %r{\Ahttps://api\.getgist\.com/conversations/})).not_to have_been_made
    end

    it "maps scope denial and never replays a conversion after a lost response" do
      url = "https://api.getgist.com/conversations/42/convert"
      payload = JSON.generate("ticket_type_id" => 9)
      stub_request(:post, url).with(body: payload).to_return(
        status: 403,
        body: JSON.generate("errors" => [{ "code" => "action_forbidden", "message" => "Forbidden" }])
      )

      expect { client.conversations.convert_to_ticket(42, ticket_type_id: 9) }
        .to raise_error(GistAPI::PermissionError) do |error|
          expect(error.status).to eq(403)
          expect(error.code).to eq("action_forbidden")
          expect(error.message).to eq("Forbidden")
        end
      expect(a_request(:post, url)).to have_been_made.once

      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      lost_url = "https://api.getgist.com/conversations/43/convert"
      stub_request(:post, lost_url).with(body: payload).to_raise(Net::ReadTimeout)

      expect { retrying.conversations.convert_to_ticket(43, ticket_type_id: 9) }
        .to raise_error(GistAPI::ConnectionError) do |error|
          expect(error.cause).to be_a(Net::ReadTimeout)
        end
      expect(a_request(:post, lost_url)).to have_been_made.once
    end
  end
end
