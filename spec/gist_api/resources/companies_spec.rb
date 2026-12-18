# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Companies do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#list" do
    it "rejects external_id and domain, which the API answers with one company" do
      expect { client.companies.list(external_id: "ext-1") }
        .to raise_error(ArgumentError, "external_id looks up one record; use companies.find_by")
      expect { client.companies.list(domain: "acme.com", page: 2) }
        .to raise_error(ArgumentError, "domain looks up one record; use companies.find_by")
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/companies})).not_to have_been_made
    end

    it "requests companies with query params and returns a List" do
      stub_request(:get, "https://api.getgist.com/companies?page=2&per_page=10").to_return(
        status: 200,
        body: JSON.generate(
          "companies" => [{ "id" => 1, "name" => "Acme" }],
          "pages" => {}
        )
      )

      list = client.companies.list(page: 2, per_page: 10)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 1, "name" => "Acme" }])
      expect(a_request(:get, "https://api.getgist.com/companies?page=2&per_page=10")).to have_been_made.once
    end
  end

  describe "#find" do
    it "fetches a company by id and unwraps the company envelope" do
      stub_request(:get, "https://api.getgist.com/companies/5").to_return(
        status: 200,
        body: JSON.generate("company" => { "id" => 5, "name" => "Acme" })
      )

      company = client.companies.find(5)

      expect(company).to eq("id" => 5, "name" => "Acme")
      expect(a_request(:get, "https://api.getgist.com/companies/5")).to have_been_made.once
    end

    it "raises ArgumentError for a nil or blank id" do
      expect { client.companies.find(nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.companies.find("") }.to raise_error(ArgumentError, "id is required")
    end

    it "raises ArgumentError for dot path ids" do
      expect { client.companies.find(".") }.to raise_error(ArgumentError, "id is invalid")
      expect { client.companies.find("..") }.to raise_error(ArgumentError, "id is invalid")
    end
  end

  describe "#find_by" do
    it "raises NotFoundError when no company matches" do
      stub_request(:get, "https://api.getgist.com/companies?external_id=missing").to_return(
        status: 404,
        body: JSON.generate("errors" => [{ "code" => "not_found", "message" => "Couldn't find Company" }])
      )

      expect { client.companies.find_by(external_id: "missing") }
        .to raise_error(GistAPI::NotFoundError, "Couldn't find Company")
    end

    it "finds a company by external_id" do
      stub_request(:get, "https://api.getgist.com/companies?external_id=ext-1").to_return(
        status: 200,
        body: JSON.generate("company" => { "id" => 7, "external_id" => "ext-1" })
      )

      company = client.companies.find_by(external_id: "ext-1")

      expect(company).to eq("id" => 7, "external_id" => "ext-1")
      expect(a_request(:get, "https://api.getgist.com/companies?external_id=ext-1")).to have_been_made.once
    end

    it "finds a company by domain with the domain percent-encoded in the query" do
      stub_request(:get, "https://api.getgist.com/companies?domain=acme%2Btest.com").to_return(
        status: 200,
        body: JSON.generate("company" => { "id" => 7, "domain" => "acme+test.com" })
      )

      company = client.companies.find_by(domain: "acme+test.com")

      expect(company).to eq("id" => 7, "domain" => "acme+test.com")
      expect(
        a_request(:get, "https://api.getgist.com/companies?domain=acme%2Btest.com")
      ).to have_been_made.once
    end

    it "raises ArgumentError when neither or both identifiers are given" do
      message = "pass exactly one of external_id or domain"
      expect { client.companies.find_by }.to raise_error(ArgumentError, message)
      expect do
        client.companies.find_by(external_id: "ext-1", domain: "acme.com")
      end.to raise_error(ArgumentError, message)
    end

    it "raises ArgumentError when an identifier is present but blank" do
      expect do
        client.companies.find_by(external_id: "")
      end.to raise_error(ArgumentError, "external_id must not be blank")
      expect do
        client.companies.find_by(external_id: " ", domain: "acme.com")
      end.to raise_error(ArgumentError, "external_id must not be blank")
      expect do
        client.companies.find_by(domain: "  ")
      end.to raise_error(ArgumentError, "domain must not be blank")
      expect do
        client.companies.find_by(external_id: "ext-1", domain: "")
      end.to raise_error(ArgumentError, "domain must not be blank")
    end
  end

  describe "#create" do
    it "posts keyword attributes and unwraps the company envelope" do
      stub_request(:post, "https://api.getgist.com/companies").with(
        body: { "name" => "Acme" }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("company" => { "id" => 9, "name" => "Acme" })
      )

      company = client.companies.create(name: "Acme")

      expect(company).to eq("id" => 9, "name" => "Acme")
      expect(
        a_request(:post, "https://api.getgist.com/companies")
          .with(body: { "name" => "Acme" }.to_json)
      ).to have_been_made.once
    end

    it "sends the same body for a positional string-keyed Hash" do
      stub_request(:post, "https://api.getgist.com/companies").with(
        body: { "name" => "Acme" }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("company" => { "id" => 9, "name" => "Acme" })
      )

      company = client.companies.create({ "name" => "Acme" })

      expect(company).to eq("id" => 9, "name" => "Acme")
      expect(
        a_request(:post, "https://api.getgist.com/companies")
          .with(body: { "name" => "Acme" }.to_json)
      ).to have_been_made.once
    end

    it "raises GistAPI::UnprocessableEntityError on HTTP 200 with errors" do
      stub_request(:post, "https://api.getgist.com/companies").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect { client.companies.create(name: "Acme") }.to raise_error(GistAPI::UnprocessableEntityError)
    end
  end

  describe "#update" do
    it "patches the company with JSON attributes and unwraps the company envelope" do
      stub_request(:patch, "https://api.getgist.com/companies/5").with(
        body: { "name" => "Renamed" }.to_json
      ).to_return(
        status: 200,
        body: JSON.generate("company" => { "id" => 5, "name" => "Renamed" })
      )

      company = client.companies.update(5, name: "Renamed")

      expect(company).to eq("id" => 5, "name" => "Renamed")
      expect(
        a_request(:patch, "https://api.getgist.com/companies/5")
          .with(body: { "name" => "Renamed" }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError for nil, blank and dot path ids" do
      expect { client.companies.update(nil, name: "A") }.to raise_error(ArgumentError, "id is required")
      expect { client.companies.update("", name: "A") }.to raise_error(ArgumentError, "id is required")
      expect { client.companies.update(".", name: "A") }.to raise_error(ArgumentError, "id is invalid")
    end
  end

  describe "#delete" do
    it "deletes a company by id and unwraps the company envelope" do
      stub_request(:delete, "https://api.getgist.com/companies/5").to_return(
        status: 200,
        body: JSON.generate("company" => { "id" => 5, "deleted" => true })
      )

      result = client.companies.delete(5)

      expect(result).to eq("id" => 5, "deleted" => true)
      expect(a_request(:delete, "https://api.getgist.com/companies/5")).to have_been_made.once
    end

    it "raises ArgumentError for nil, blank and dot path ids" do
      expect { client.companies.delete(nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.companies.delete("") }.to raise_error(ArgumentError, "id is required")
      expect { client.companies.delete(".") }.to raise_error(ArgumentError, "id is invalid")
    end
  end

  describe "#contacts" do
    it "fetches a company's contacts with query params and returns a List" do
      stub_request(:get, "https://api.getgist.com/companies/5/contacts?page=2").to_return(
        status: 200,
        body: JSON.generate(
          "contacts" => [{ "id" => 11, "email" => "a@example.com" }],
          "pages" => {}
        )
      )

      list = client.companies.contacts(5, page: 2)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 11, "email" => "a@example.com" }])
      expect(a_request(:get, "https://api.getgist.com/companies/5/contacts?page=2")).to have_been_made.once
    end

    it "raises ArgumentError for nil, blank and dot path ids" do
      expect { client.companies.contacts(nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.companies.contacts("") }.to raise_error(ArgumentError, "id is required")
      expect { client.companies.contacts(".") }.to raise_error(ArgumentError, "id is invalid")
    end
  end
end
