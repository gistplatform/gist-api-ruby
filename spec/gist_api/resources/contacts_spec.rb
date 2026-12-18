# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Contacts do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#list" do
    it "requests contacts with query params and returns a List" do
      stub_request(:get, "https://api.getgist.com/contacts?page=2&per_page=10").to_return(
        status: 200,
        body: JSON.generate(
          "contacts" => [{ "id" => 1, "email" => "a@example.com" }],
          "pages" => {}
        )
      )

      list = client.contacts.list(page: 2, per_page: 10)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 1, "email" => "a@example.com" }])
      expect(a_request(:get, "https://api.getgist.com/contacts?page=2&per_page=10")).to have_been_made.once
    end
  end

  describe "#find" do
    it "fetches a contact by id and unwraps the contact envelope" do
      stub_request(:get, "https://api.getgist.com/contacts/5").to_return(
        status: 200,
        body: JSON.generate("contact" => { "id" => 5, "email" => "a@example.com" })
      )

      contact = client.contacts.find(5)

      expect(contact).to eq("id" => 5, "email" => "a@example.com")
      expect(a_request(:get, "https://api.getgist.com/contacts/5")).to have_been_made.once
    end

    it "raises ArgumentError for a nil or blank id" do
      expect { client.contacts.find(nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.contacts.find("") }.to raise_error(ArgumentError, "id is required")
    end

    it "raises GistAPI::NotFoundError on a 404" do
      stub_request(:get, "https://api.getgist.com/contacts/404").to_return(
        status: 404,
        body: JSON.generate("errors" => [{ "code" => "not_found", "message" => "Contact not found" }])
      )

      expect { client.contacts.find(404) }.to raise_error(GistAPI::NotFoundError, "Contact not found")
    end

    it "percent-encodes spaces in the id" do
      stub_request(:get, "https://api.getgist.com/contacts/a%20b").to_return(
        status: 200,
        body: JSON.generate("contact" => { "id" => "a b" })
      )

      expect(client.contacts.find("a b")).to eq("id" => "a b")
      expect(a_request(:get, "https://api.getgist.com/contacts/a%20b")).to have_been_made.once
    end

    it "percent-encodes slashes in the id" do
      stub_request(:get, "https://api.getgist.com/contacts/a%2Fb").to_return(
        status: 200,
        body: JSON.generate("contact" => { "id" => "a/b" })
      )

      expect(client.contacts.find("a/b")).to eq("id" => "a/b")
      expect(a_request(:get, "https://api.getgist.com/contacts/a%2Fb")).to have_been_made.once
    end
  end

  describe "#find_by" do
    it "finds a contact by email with the email percent-encoded in the query" do
      stub_request(:get, "https://api.getgist.com/contacts?email=a%2Bb%40example.com").to_return(
        status: 200,
        body: JSON.generate("contact" => { "id" => 7, "email" => "a+b@example.com" })
      )

      contact = client.contacts.find_by(email: "a+b@example.com")

      expect(contact).to eq("id" => 7, "email" => "a+b@example.com")
      expect(
        a_request(:get, "https://api.getgist.com/contacts?email=a%2Bb%40example.com")
      ).to have_been_made.once
    end

    it "finds a contact by user_id" do
      stub_request(:get, "https://api.getgist.com/contacts?user_id=42").to_return(
        status: 200,
        body: JSON.generate("contact" => { "id" => 7, "user_id" => "42" })
      )

      contact = client.contacts.find_by(user_id: 42)

      expect(contact).to eq("id" => 7, "user_id" => "42")
      expect(
        a_request(:get, "https://api.getgist.com/contacts?user_id=42")
      ).to have_been_made.once
    end

    it "raises ArgumentError when neither or both identifiers are given" do
      message = "pass exactly one of email or user_id"
      expect { client.contacts.find_by }.to raise_error(ArgumentError, message)
      expect do
        client.contacts.find_by(email: "a@example.com", user_id: 42)
      end.to raise_error(ArgumentError, message)
    end

    it "raises ArgumentError when an identifier is present but blank" do
      expect { client.contacts.find_by(email: "") }.to raise_error(ArgumentError, "email must not be blank")
      expect do
        client.contacts.find_by(email: "", user_id: 7)
      end.to raise_error(ArgumentError, "email must not be blank")
      expect { client.contacts.find_by(user_id: "  ") }.to raise_error(ArgumentError, "user_id must not be blank")
    end
  end

  describe "#create" do
    it "posts keyword attributes and unwraps the contact envelope" do
      stub_request(:post, "https://api.getgist.com/contacts").with(
        body: { "email" => "x@example.com" }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("contact" => { "id" => 9, "email" => "x@example.com" })
      )

      contact = client.contacts.create(email: "x@example.com")

      expect(contact).to eq("id" => 9, "email" => "x@example.com")
      expect(
        a_request(:post, "https://api.getgist.com/contacts")
          .with(body: { "email" => "x@example.com" }.to_json)
      ).to have_been_made.once
    end

    it "sends the same body for a positional string-keyed Hash" do
      stub_request(:post, "https://api.getgist.com/contacts").with(
        body: { "email" => "x@example.com" }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("contact" => { "id" => 9, "email" => "x@example.com" })
      )

      contact = client.contacts.create({ "email" => "x@example.com" })

      expect(contact).to eq("id" => 9, "email" => "x@example.com")
      expect(
        a_request(:post, "https://api.getgist.com/contacts")
          .with(body: { "email" => "x@example.com" }.to_json)
      ).to have_been_made.once
    end

    it "lets keyword attributes override a string-keyed Hash value" do
      stub_request(:post, "https://api.getgist.com/contacts").with(
        body: '{"name":"B"}'
      ).to_return(
        status: 201,
        body: JSON.generate("contact" => { "id" => 9, "name" => "B" })
      )

      contact = client.contacts.create({ "name" => "A" }, name: "B")

      expect(contact).to eq("id" => 9, "name" => "B")
      expect(
        a_request(:post, "https://api.getgist.com/contacts")
          .with(body: '{"name":"B"}')
      ).to have_been_made.once
    end
  end

  describe "#delete" do
    it "deletes a contact by id and unwraps the contact envelope" do
      stub_request(:delete, "https://api.getgist.com/contacts/5").to_return(
        status: 200,
        body: JSON.generate("contact" => { "id" => 5, "deleted" => true })
      )

      result = client.contacts.delete(5)

      expect(result).to eq("id" => 5, "deleted" => true)
      expect(a_request(:delete, "https://api.getgist.com/contacts/5")).to have_been_made.once
    end

    it "raises ArgumentError for a nil id" do
      expect { client.contacts.delete(nil) }.to raise_error(ArgumentError, "id is required")
    end

    it "raises ArgumentError for dot path ids" do
      expect { client.contacts.delete("..") }.to raise_error(ArgumentError, "id is invalid")
      expect { client.contacts.delete(".") }.to raise_error(ArgumentError, "id is invalid")
    end
  end

  describe "#delete_by" do
    it "deletes a contact by email with no body and unwraps the contact envelope" do
      stub_request(:delete, "https://api.getgist.com/contacts?email=a%2Bb%40example.com").to_return(
        status: 200,
        body: JSON.generate("contact" => { "id" => 7, "email" => "a+b@example.com" })
      )

      result = client.contacts.delete_by(email: "a+b@example.com")

      expect(result).to eq("id" => 7, "email" => "a+b@example.com")
      expect(
        a_request(:delete, "https://api.getgist.com/contacts?email=a%2Bb%40example.com")
          .with(body: nil)
      ).to have_been_made.once
    end

    it "deletes a contact by user_id" do
      stub_request(:delete, "https://api.getgist.com/contacts?user_id=42").to_return(
        status: 200,
        body: JSON.generate("contact" => { "id" => 7, "user_id" => "42" })
      )

      result = client.contacts.delete_by(user_id: 42)

      expect(result).to eq("id" => 7, "user_id" => "42")
      expect(
        a_request(:delete, "https://api.getgist.com/contacts?user_id=42")
      ).to have_been_made.once
    end

    it "raises ArgumentError when neither or both identifiers are given" do
      message = "pass exactly one of email or user_id"
      expect { client.contacts.delete_by }.to raise_error(ArgumentError, message)
      expect do
        client.contacts.delete_by(email: "a@example.com", user_id: 42)
      end.to raise_error(ArgumentError, message)
    end

    it "raises ArgumentError when an identifier is present but blank" do
      expect { client.contacts.delete_by(email: "") }.to raise_error(ArgumentError, "email must not be blank")
      expect do
        client.contacts.delete_by(user_id: 7, email: " ")
      end.to raise_error(ArgumentError, "email must not be blank")
      expect { client.contacts.delete_by(user_id: " ") }.to raise_error(ArgumentError, "user_id must not be blank")
    end
  end

  describe "#batch_create" do
    it "posts the contacts array and returns the whole body" do
      contacts = [{ "email" => "a@example.com" }, { "email" => "b@example.com" }]
      stub_request(:post, "https://api.getgist.com/contacts/batch").with(
        body: { "contacts" => contacts }.to_json
      ).to_return(
        status: 200,
        body: JSON.generate("batch_id" => "batch-1", "status" => "queued")
      )

      result = client.contacts.batch_create(contacts: contacts)

      expect(result).to eq("batch_id" => "batch-1", "status" => "queued")
      expect(
        a_request(:post, "https://api.getgist.com/contacts/batch")
          .with(body: { "contacts" => contacts }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError when contacts is not an Array" do
      expect do
        client.contacts.batch_create(contacts: "x")
      end.to raise_error(ArgumentError, "contacts must be an Array")
    end
  end

  describe "#batch_status" do
    it "fetches a batch status and returns the whole body" do
      stub_request(:get, "https://api.getgist.com/contacts/batch/batch-1").to_return(
        status: 200,
        body: JSON.generate("batch_id" => "batch-1", "status" => "complete")
      )

      result = client.contacts.batch_status("batch-1")

      expect(result).to eq("batch_id" => "batch-1", "status" => "complete")
      expect(
        a_request(:get, "https://api.getgist.com/contacts/batch/batch-1")
      ).to have_been_made.once
    end

    it "raises ArgumentError for a missing batch_id" do
      expect do
        client.contacts.batch_status(nil)
      end.to raise_error(ArgumentError, "batch_id is required")
    end
  end

  describe "#companies" do
    it "fetches a contact's companies and returns a List" do
      stub_request(:get, "https://api.getgist.com/contacts/5/companies").to_return(
        status: 200,
        body: JSON.generate(
          "companies" => [{ "id" => 21, "name" => "Acme" }],
          "pages" => {}
        )
      )

      list = client.contacts.companies(5)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 21, "name" => "Acme" }])
      expect(a_request(:get, "https://api.getgist.com/contacts/5/companies")).to have_been_made.once
    end

    it "raises ArgumentError for nil, blank and dot path contact_id values" do
      expect { client.contacts.companies(nil) }.to raise_error(ArgumentError, "contact_id is required")
      expect { client.contacts.companies("") }.to raise_error(ArgumentError, "contact_id is required")
      expect { client.contacts.companies(".") }.to raise_error(ArgumentError, "contact_id is invalid")
    end
  end

  describe "#add_company" do
    it "posts the company id and unwraps the company envelope" do
      stub_request(:post, "https://api.getgist.com/contacts/5/companies").with(
        body: { "id" => 21 }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("company" => { "id" => 21, "name" => "Acme" })
      )

      company = client.contacts.add_company(5, id: 21)

      expect(company).to eq("id" => 21, "name" => "Acme")
      expect(
        a_request(:post, "https://api.getgist.com/contacts/5/companies")
          .with(body: { "id" => 21 }.to_json)
      ).to have_been_made.once
    end

    it "posts an external_id attribute" do
      stub_request(:post, "https://api.getgist.com/contacts/5/companies").with(
        body: { "external_id" => "ext-1" }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("company" => { "id" => 21, "external_id" => "ext-1" })
      )

      company = client.contacts.add_company(5, external_id: "ext-1")

      expect(company).to eq("id" => 21, "external_id" => "ext-1")
      expect(
        a_request(:post, "https://api.getgist.com/contacts/5/companies")
          .with(body: { "external_id" => "ext-1" }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError for nil, blank and dot path contact_id values" do
      expect { client.contacts.add_company(nil, id: 21) }.to raise_error(ArgumentError, "contact_id is required")
      expect { client.contacts.add_company("", id: 21) }.to raise_error(ArgumentError, "contact_id is required")
      expect { client.contacts.add_company(".", id: 21) }.to raise_error(ArgumentError, "contact_id is invalid")
    end

    it "raises GistAPI::UnprocessableEntityError on HTTP 200 with errors" do
      stub_request(:post, "https://api.getgist.com/contacts/5/companies").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect { client.contacts.add_company(5, id: 21) }.to raise_error(GistAPI::UnprocessableEntityError)
    end
  end

  describe "#remove_company" do
    it "deletes the contact's company link and unwraps the company envelope" do
      stub_request(:delete, "https://api.getgist.com/contacts/5/companies/21").to_return(
        status: 200,
        body: JSON.generate("company" => { "id" => 21, "deleted" => true })
      )

      result = client.contacts.remove_company(5, 21)

      expect(result).to eq("id" => 21, "deleted" => true)
      expect(
        a_request(:delete, "https://api.getgist.com/contacts/5/companies/21")
      ).to have_been_made.once
    end

    it "raises ArgumentError for nil, blank and dot path contact_id values" do
      expect do
        client.contacts.remove_company(nil, 21)
      end.to raise_error(ArgumentError, "contact_id is required")
      expect do
        client.contacts.remove_company("", 21)
      end.to raise_error(ArgumentError, "contact_id is required")
      expect do
        client.contacts.remove_company(".", 21)
      end.to raise_error(ArgumentError, "contact_id is invalid")
    end

    it "raises ArgumentError for nil, blank and dot path company_id values" do
      expect do
        client.contacts.remove_company(5, nil)
      end.to raise_error(ArgumentError, "company_id is required")
      expect do
        client.contacts.remove_company(5, "")
      end.to raise_error(ArgumentError, "company_id is required")
      expect do
        client.contacts.remove_company(5, ".")
      end.to raise_error(ArgumentError, "company_id is invalid")
    end
  end
end
