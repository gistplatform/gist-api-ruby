# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Notes do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#list" do
    it "requests contact notes with query params and returns a List" do
      stub_request(:get, "https://api.getgist.com/contacts/5/notes?page=2&per_page=10").to_return(
        status: 200,
        body: JSON.generate(
          "notes" => [{ "id" => 1, "body" => "Called" }],
          "pages" => {}
        )
      )

      list = client.contact_notes.list(5, page: 2, per_page: 10)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 1, "body" => "Called" }])
      expect(
        a_request(:get, "https://api.getgist.com/contacts/5/notes?page=2&per_page=10")
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot contact_id" do
      expect { client.contact_notes.list(nil) }.to raise_error(ArgumentError, "contact_id is required")
      expect { client.contact_notes.list(".") }.to raise_error(ArgumentError, "contact_id is invalid")
    end
  end

  describe "#find" do
    it "fetches a contact note by id and unwraps the note envelope" do
      stub_request(:get, "https://api.getgist.com/contacts/5/notes/9").to_return(
        status: 200,
        body: JSON.generate("note" => { "id" => 9, "body" => "Called" })
      )

      note = client.contact_notes.find(5, 9)

      expect(note).to eq("id" => 9, "body" => "Called")
      expect(a_request(:get, "https://api.getgist.com/contacts/5/notes/9")).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot contact_id or id" do
      expect { client.contact_notes.find(nil, 9) }.to raise_error(ArgumentError, "contact_id is required")
      expect { client.contact_notes.find(".", 9) }.to raise_error(ArgumentError, "contact_id is invalid")
      expect { client.contact_notes.find(5, nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.contact_notes.find(5, ".") }.to raise_error(ArgumentError, "id is invalid")
    end
  end

  describe "#create" do
    it "posts keyword attributes and unwraps the note envelope" do
      stub_request(:post, "https://api.getgist.com/contacts/5/notes").with(
        body: { "body" => "Called" }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("note" => { "id" => 9, "body" => "Called" })
      )

      note = client.contact_notes.create(5, body: "Called")

      expect(note).to eq("id" => 9, "body" => "Called")
      expect(
        a_request(:post, "https://api.getgist.com/contacts/5/notes")
          .with(body: { "body" => "Called" }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot contact_id" do
      expect do
        client.contact_notes.create(nil, body: "Called")
      end.to raise_error(ArgumentError, "contact_id is required")
      expect do
        client.contact_notes.create(".", body: "Called")
      end.to raise_error(ArgumentError, "contact_id is invalid")
    end
  end

  describe "#update" do
    it "patches attributes and unwraps the note envelope" do
      stub_request(:patch, "https://api.getgist.com/contacts/5/notes/9").with(
        body: { "body" => "Updated" }.to_json
      ).to_return(
        status: 200,
        body: JSON.generate("note" => { "id" => 9, "body" => "Updated" })
      )

      note = client.contact_notes.update(5, 9, body: "Updated")

      expect(note).to eq("id" => 9, "body" => "Updated")
      expect(
        a_request(:patch, "https://api.getgist.com/contacts/5/notes/9")
          .with(body: { "body" => "Updated" }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot contact_id or id" do
      expect do
        client.contact_notes.update(nil, 9, body: "Updated")
      end.to raise_error(ArgumentError, "contact_id is required")
      expect do
        client.contact_notes.update(".", 9, body: "Updated")
      end.to raise_error(ArgumentError, "contact_id is invalid")
      expect do
        client.contact_notes.update(5, nil, body: "Updated")
      end.to raise_error(ArgumentError, "id is required")
      expect do
        client.contact_notes.update(5, ".", body: "Updated")
      end.to raise_error(ArgumentError, "id is invalid")
    end
  end

  describe "#delete" do
    it "deletes a contact note by id and unwraps the note envelope" do
      stub_request(:delete, "https://api.getgist.com/contacts/5/notes/9").to_return(
        status: 200,
        body: JSON.generate("note" => { "id" => 9, "deleted" => true })
      )

      result = client.contact_notes.delete(5, 9)

      expect(result).to eq("id" => 9, "deleted" => true)
      expect(a_request(:delete, "https://api.getgist.com/contacts/5/notes/9")).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot contact_id or id" do
      expect { client.contact_notes.delete(nil, 9) }.to raise_error(ArgumentError, "contact_id is required")
      expect { client.contact_notes.delete(".", 9) }.to raise_error(ArgumentError, "contact_id is invalid")
      expect { client.contact_notes.delete(5, nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.contact_notes.delete(5, ".") }.to raise_error(ArgumentError, "id is invalid")
    end
  end

  describe "company notes" do
    it "lists company notes under the company path" do
      stub_request(:get, "https://api.getgist.com/companies/7/notes?page=2").to_return(
        status: 200,
        body: JSON.generate("notes" => [{ "id" => 2, "body" => "Renewal" }], "pages" => {})
      )

      list = client.company_notes.list(7, page: 2)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 2, "body" => "Renewal" }])
      expect(a_request(:get, "https://api.getgist.com/companies/7/notes?page=2")).to have_been_made.once
    end

    it "creates a company note and unwraps the note envelope" do
      stub_request(:post, "https://api.getgist.com/companies/7/notes").with(
        body: { "body" => "Renewal" }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("note" => { "id" => 2, "body" => "Renewal" })
      )

      note = client.company_notes.create(7, body: "Renewal")

      expect(note).to eq("id" => 2, "body" => "Renewal")
      expect(
        a_request(:post, "https://api.getgist.com/companies/7/notes")
          .with(body: { "body" => "Renewal" }.to_json)
      ).to have_been_made.once
    end

    it "names the parent argument company_id in ArgumentError messages" do
      expect { client.company_notes.list(nil) }.to raise_error(ArgumentError, "company_id is required")
      expect { client.company_notes.list(".") }.to raise_error(ArgumentError, "company_id is invalid")
    end
  end

  describe "HTTP 200 error body" do
    it "raises UnprocessableEntityError when a write returns errors" do
      stub_request(:post, "https://api.getgist.com/contacts/5/notes").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect do
        client.contact_notes.create(5, body: "Called")
      end.to raise_error(GistAPI::UnprocessableEntityError)
    end
  end
end
