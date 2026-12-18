# frozen_string_literal: true

RSpec.describe GistAPI::Resources::CompanyProperties do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#list" do
    it "requests company properties and returns a List" do
      stub_request(:get, "https://api.getgist.com/company_properties").to_return(
        status: 200,
        body: JSON.generate(
          "company_properties" => [{ "id" => 1, "name" => "Industry" }],
          "pages" => {}
        )
      )

      list = client.company_properties.list

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 1, "name" => "Industry" }])
      expect(a_request(:get, "https://api.getgist.com/company_properties")).to have_been_made.once
    end
  end

  describe "#create" do
    it "posts keyword attributes and unwraps the company_property envelope" do
      stub_request(:post, "https://api.getgist.com/company_properties").with(
        body: { "name" => "Industry" }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("company_property" => { "id" => 9, "name" => "Industry" })
      )

      property = client.company_properties.create(name: "Industry")

      expect(property).to eq("id" => 9, "name" => "Industry")
      expect(
        a_request(:post, "https://api.getgist.com/company_properties")
          .with(body: { "name" => "Industry" }.to_json)
      ).to have_been_made.once
    end

    it "sends the same body for a positional string-keyed Hash" do
      stub_request(:post, "https://api.getgist.com/company_properties").with(
        body: { "name" => "Industry" }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("company_property" => { "id" => 9, "name" => "Industry" })
      )

      property = client.company_properties.create({ "name" => "Industry" })

      expect(property).to eq("id" => 9, "name" => "Industry")
      expect(
        a_request(:post, "https://api.getgist.com/company_properties")
          .with(body: { "name" => "Industry" }.to_json)
      ).to have_been_made.once
    end

    it "raises GistAPI::UnprocessableEntityError on HTTP 200 with errors" do
      stub_request(:post, "https://api.getgist.com/company_properties").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect { client.company_properties.create(name: "Industry") }
        .to raise_error(GistAPI::UnprocessableEntityError)
    end
  end
end
