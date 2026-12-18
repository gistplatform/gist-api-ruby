# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Deals do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#list" do
    it "rejects external_id, which the API answers with one deal" do
      expect { client.deals.list(external_id: "ext-1", status: "open") }
        .to raise_error(ArgumentError, "external_id looks up one record; use deals.find_by")
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/deals})).not_to have_been_made
    end

    it "requests deals with filter params and returns a List" do
      stub_request(
        :get,
        "https://api.getgist.com/deals?pipeline_id=3&stage_id=7&status=open&contact_id=5"
      ).to_return(
        status: 200,
        body: JSON.generate(
          "deals" => [{ "id" => 1, "name" => "Acme" }],
          "pages" => {}
        )
      )

      list = client.deals.list(pipeline_id: 3, stage_id: 7, status: "open", contact_id: 5)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 1, "name" => "Acme" }])
      expect(
        a_request(
          :get,
          "https://api.getgist.com/deals?pipeline_id=3&stage_id=7&status=open&contact_id=5"
        )
      ).to have_been_made.once
    end
  end

  describe "#find" do
    it "fetches a deal by id and unwraps the deal envelope" do
      stub_request(:get, "https://api.getgist.com/deals/11").to_return(
        status: 200,
        body: JSON.generate("deal" => { "id" => 11, "name" => "Acme" })
      )

      deal = client.deals.find(11)

      expect(deal).to eq("id" => 11, "name" => "Acme")
      expect(a_request(:get, "https://api.getgist.com/deals/11")).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot id" do
      expect { client.deals.find(nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.deals.find(".") }.to raise_error(ArgumentError, "id is invalid")
    end
  end

  describe "#find_by" do
    it "raises NotFoundError when no deal matches" do
      stub_request(:get, "https://api.getgist.com/deals?external_id=missing").to_return(
        status: 404,
        body: JSON.generate("errors" => [{ "code" => "not_found", "message" => "Couldn't find Deal" }])
      )

      expect { client.deals.find_by(external_id: "missing") }
        .to raise_error(GistAPI::NotFoundError, "Couldn't find Deal")
    end

    it "fetches a deal by external_id and unwraps the deal envelope" do
      stub_request(:get, "https://api.getgist.com/deals?external_id=ext-1").to_return(
        status: 200,
        body: JSON.generate("deal" => { "id" => 11, "external_id" => "ext-1" })
      )

      deal = client.deals.find_by(external_id: "ext-1")

      expect(deal).to eq("id" => 11, "external_id" => "ext-1")
      expect(
        a_request(:get, "https://api.getgist.com/deals?external_id=ext-1")
      ).to have_been_made.once
    end

    it "raises ArgumentError when external_id is blank" do
      expect { client.deals.find_by(external_id: "") }.to raise_error(
        ArgumentError, "external_id must not be blank"
      )
      expect { client.deals.find_by(external_id: " ") }.to raise_error(
        ArgumentError, "external_id must not be blank"
      )
    end
  end

  describe "#create" do
    it "posts attributes and unwraps the deal envelope" do
      stub_request(:post, "https://api.getgist.com/deals").with(
        body: { "name" => "Acme", "pipeline_id" => 3 }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("deal" => { "id" => 11, "name" => "Acme" })
      )

      deal = client.deals.create(name: "Acme", pipeline_id: 3)

      expect(deal).to eq("id" => 11, "name" => "Acme")
      expect(
        a_request(:post, "https://api.getgist.com/deals")
          .with(body: { "name" => "Acme", "pipeline_id" => 3 }.to_json)
      ).to have_been_made.once
    end
  end

  describe "#update" do
    it "patches attributes and unwraps the deal envelope" do
      stub_request(:patch, "https://api.getgist.com/deals/11").with(
        body: { "status" => "won" }.to_json
      ).to_return(
        status: 200,
        body: JSON.generate("deal" => { "id" => 11, "status" => "won" })
      )

      deal = client.deals.update(11, status: "won")

      expect(deal).to eq("id" => 11, "status" => "won")
      expect(
        a_request(:patch, "https://api.getgist.com/deals/11").with(body: { "status" => "won" }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot id" do
      expect { client.deals.update(nil, status: "won") }.to raise_error(ArgumentError, "id is required")
      expect { client.deals.update(".", status: "won") }.to raise_error(ArgumentError, "id is invalid")
    end
  end

  describe "#delete" do
    it "deletes a deal by id and unwraps the deal envelope" do
      stub_request(:delete, "https://api.getgist.com/deals/11").to_return(
        status: 200,
        body: JSON.generate("deal" => { "id" => 11, "deleted" => true })
      )

      result = client.deals.delete(11)

      expect(result).to eq("id" => 11, "deleted" => true)
      expect(a_request(:delete, "https://api.getgist.com/deals/11")).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot id" do
      expect { client.deals.delete(nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.deals.delete(".") }.to raise_error(ArgumentError, "id is invalid")
    end
  end

  describe "HTTP 200 error body" do
    it "raises UnprocessableEntityError when a write returns errors" do
      stub_request(:post, "https://api.getgist.com/deals").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect do
        client.deals.create(name: "Acme")
      end.to raise_error(GistAPI::UnprocessableEntityError)
    end
  end
end
