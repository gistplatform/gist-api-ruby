# frozen_string_literal: true

# The public API sends some failures with HTTP 200 and an "errors" list, e.g.
# render_error(422, "...") in its controllers (the status lookup returns nil).
RSpec.describe "errors returned with HTTP 200" do
  let(:client) { GistAPI::Client.new(access_token: "tok", max_retries: 2) }
  let(:failure_body) { JSON.generate("errors" => ["Something went wrong. Please try again later."]) }

  before do
    allow_any_instance_of(GistAPI::Transport).to receive(:pause)
  end

  it "raises UnprocessableEntityError from contacts.create with the first message" do
    stub_request(:post, "https://api.getgist.com/contacts").to_return(status: 200, body: failure_body)

    expect do
      client.contacts.create(email: "a@example.com")
    end.to raise_error(GistAPI::UnprocessableEntityError) { |error|
             expect(error.status).to eq(200)
             expect(error.message).to eq("Something went wrong. Please try again later.")
             expect(error.errors).to eq([])
             expect(error.body).to eq(failure_body)
           }
  end

  it "raises from contacts.batch_create, whose success body has batch_id" do
    stub_request(:post, "https://api.getgist.com/contacts/batch").to_return(status: 200, body: failure_body)

    expect { client.contacts.batch_create(contacts: [{ email: "a@example.com" }]) }
      .to raise_error(GistAPI::UnprocessableEntityError, "Something went wrong. Please try again later.")
  end

  it "raises from conversations.tag on a bare-number errors list, with a generic message" do
    stub_request(:post, "https://api.getgist.com/conversations/7/tags").to_return(
      status: 200, body: JSON.generate("errors" => [422])
    )

    expect { client.conversations.tag(7, tags: "a,b", message_id: 1) }
      .to raise_error(GistAPI::UnprocessableEntityError, "The API returned errors with HTTP 200")
  end

  it "keeps Hash entries and takes the message and code from the first one" do
    body = JSON.generate("errors" => [{ "code" => "invalid", "message" => "Name is invalid" }])
    stub_request(:post, "https://api.getgist.com/conversations").to_return(status: 200, body: body)

    expect { client.conversations.create(body: "hi") }.to raise_error(GistAPI::UnprocessableEntityError) { |error|
      expect(error.message).to eq("Name is invalid")
      expect(error.code).to eq("invalid")
      expect(error.errors).to eq([{ "code" => "invalid", "message" => "Name is invalid" }])
    }
  end

  it "returns the record when the envelope is present alongside an errors key" do
    stub_request(:get, "https://api.getgist.com/contacts/5").to_return(
      status: 200, body: JSON.generate("contact" => { "id" => 5 }, "errors" => ["ignored"])
    )

    expect(client.contacts.find(5)).to eq("id" => 5)
  end

  it "returns the body when the errors list is empty" do
    stub_request(:get, "https://api.getgist.com/contacts/5").to_return(
      status: 200, body: JSON.generate("errors" => [])
    )

    expect(client.contacts.find(5)).to eq("errors" => [])
  end

  it "leaves methods without an expected key alone: batch_status returns its errors list" do
    body = { "status" => "completed", "errors" => [{ "email" => "bad", "message" => "Invalid email" }] }
    stub_request(:get, "https://api.getgist.com/contacts/batch/b1").to_return(status: 200, body: JSON.generate(body))

    expect(client.contacts.batch_status("b1")).to eq(body)
  end

  it "leaves subscribe calls alone" do
    stub_request(:post, "https://api.getgist.com/campaigns").to_return(
      status: 200, body: JSON.generate("errors" => ["x"])
    )

    expect(client.campaigns.subscribe(3, email: "a@example.com")).to eq("errors" => ["x"])
  end

  it "raises from a list call when the records key is missing" do
    stub_request(:get, "https://api.getgist.com/contacts").to_return(status: 200, body: failure_body)

    expect { client.contacts.list }.to raise_error(GistAPI::UnprocessableEntityError)
  end

  it "raises when following a next page link that returns errors" do
    stub_request(:get, "https://api.getgist.com/contacts").to_return(
      status: 200,
      body: JSON.generate("contacts" => [{ "id" => 1 }],
                          "pages" => { "next" => "https://api.getgist.com/contacts?page=2" })
    )
    stub_request(:get, "https://api.getgist.com/contacts?page=2").to_return(status: 200, body: failure_body)

    list = client.contacts.list
    expect { list.next_page }.to raise_error(GistAPI::UnprocessableEntityError)
    expect { list.auto_paging_each { |_contact| nil } }.to raise_error(GistAPI::UnprocessableEntityError)
  end

  it "does not retry, even on GET" do
    stub_request(:get, "https://api.getgist.com/contacts/5").to_return(status: 200, body: failure_body)

    expect { client.contacts.find(5) }.to raise_error(GistAPI::UnprocessableEntityError)
    expect(a_request(:get, "https://api.getgist.com/contacts/5")).to have_been_made.once
  end

  it "raises from PATCH and DELETE helpers too" do
    stub_request(:patch, "https://api.getgist.com/conversations/7").to_return(status: 200, body: failure_body)
    stub_request(:delete, "https://api.getgist.com/tags/3").to_return(status: 200, body: failure_body)

    expect { client.conversations.update(7, state: "closed") }.to raise_error(GistAPI::UnprocessableEntityError)
    expect { client.tags.delete(3) }.to raise_error(GistAPI::UnprocessableEntityError)
  end

  it "raises on a top-level String errors value and uses it as the message" do
    stub_request(:get, "https://api.getgist.com/contacts/5").to_return(
      status: 200, body: JSON.generate("errors" => "Invalid email")
    )

    expect { client.contacts.find(5) }.to raise_error(GistAPI::UnprocessableEntityError, "Invalid email")
  end

  it "raises on a non-empty errors Hash with the generic message" do
    stub_request(:get, "https://api.getgist.com/contacts/5").to_return(
      status: 200, body: JSON.generate("errors" => { "email" => ["is invalid"] })
    )

    expect { client.contacts.find(5) }
      .to raise_error(GistAPI::UnprocessableEntityError, "The API returned errors with HTTP 200")
  end

  it "returns bodies whose errors value is a number, true or blank" do
    [0, true, " "].each do |value|
      stub_request(:get, "https://api.getgist.com/contacts/5").to_return(
        status: 200, body: JSON.generate("errors" => value)
      )

      expect(client.contacts.find(5)).to eq("errors" => value)
    end
  end

  it "returns non-Hash bodies unchanged" do
    stub_request(:get, "https://api.getgist.com/contacts/5").to_return(status: 200, body: "[1]")

    expect(client.contacts.find(5)).to eq([1])
  end

  it "does not retry a POST" do
    stub_request(:post, "https://api.getgist.com/contacts").to_return(status: 200, body: failure_body)

    expect { client.contacts.create(email: "a@example.com") }.to raise_error(GistAPI::UnprocessableEntityError)
    expect(a_request(:post, "https://api.getgist.com/contacts")).to have_been_made.once
  end

  it "is a GistAPI::ApiError, so existing rescue clauses catch it" do
    stub_request(:get, "https://api.getgist.com/contacts/5").to_return(status: 200, body: failure_body)

    expect { client.contacts.find(5) }.to raise_error(GistAPI::ApiError)
  end
end
