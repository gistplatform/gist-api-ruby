# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Pipelines do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#list" do
    it "requests pipelines and returns a List" do
      stub_request(:get, "https://api.getgist.com/pipelines").to_return(
        status: 200,
        body: JSON.generate(
          "pipelines" => [{ "id" => 1, "name" => "Sales" }],
          "pages" => {}
        )
      )

      list = client.pipelines.list

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 1, "name" => "Sales" }])
      expect(a_request(:get, "https://api.getgist.com/pipelines")).to have_been_made.once
    end
  end

  describe "#find" do
    it "fetches a pipeline by id and unwraps the pipeline envelope" do
      stub_request(:get, "https://api.getgist.com/pipelines/3").to_return(
        status: 200,
        body: JSON.generate("pipeline" => { "id" => 3, "name" => "Sales" })
      )

      pipeline = client.pipelines.find(3)

      expect(pipeline).to eq("id" => 3, "name" => "Sales")
      expect(a_request(:get, "https://api.getgist.com/pipelines/3")).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot id" do
      expect { client.pipelines.find(nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.pipelines.find(".") }.to raise_error(ArgumentError, "id is invalid")
    end
  end

  describe "#create" do
    it "posts attributes and unwraps the pipeline envelope" do
      stub_request(:post, "https://api.getgist.com/pipelines").with(
        body: { "name" => "Sales" }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("pipeline" => { "id" => 3, "name" => "Sales" })
      )

      pipeline = client.pipelines.create(name: "Sales")

      expect(pipeline).to eq("id" => 3, "name" => "Sales")
      expect(
        a_request(:post, "https://api.getgist.com/pipelines").with(body: { "name" => "Sales" }.to_json)
      ).to have_been_made.once
    end
  end

  describe "#update" do
    it "patches attributes and unwraps the pipeline envelope" do
      stub_request(:patch, "https://api.getgist.com/pipelines/3").with(
        body: { "name" => "Renamed" }.to_json
      ).to_return(
        status: 200,
        body: JSON.generate("pipeline" => { "id" => 3, "name" => "Renamed" })
      )

      pipeline = client.pipelines.update(3, name: "Renamed")

      expect(pipeline).to eq("id" => 3, "name" => "Renamed")
      expect(
        a_request(:patch, "https://api.getgist.com/pipelines/3").with(body: { "name" => "Renamed" }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot id" do
      expect { client.pipelines.update(nil, name: "Renamed") }.to raise_error(ArgumentError, "id is required")
      expect { client.pipelines.update(".", name: "Renamed") }.to raise_error(ArgumentError, "id is invalid")
    end
  end

  describe "#delete" do
    it "deletes a pipeline by id and unwraps the pipeline envelope" do
      stub_request(:delete, "https://api.getgist.com/pipelines/3").to_return(
        status: 200,
        body: JSON.generate("pipeline" => { "id" => 3, "deleted" => true })
      )

      result = client.pipelines.delete(3)

      expect(result).to eq("id" => 3, "deleted" => true)
      expect(a_request(:delete, "https://api.getgist.com/pipelines/3")).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot id" do
      expect { client.pipelines.delete(nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.pipelines.delete(".") }.to raise_error(ArgumentError, "id is invalid")
    end

    it "raises an ApiError with the conflict message on a 409" do
      stub_request(:delete, "https://api.getgist.com/pipelines/3").to_return(
        status: 409,
        body: JSON.generate("errors" => [{ "code" => "conflict", "message" => "Pipeline has deals" }])
      )

      expect { client.pipelines.delete(3) }.to raise_error(GistAPI::ApiError) { |error|
        expect(error).to be_instance_of(GistAPI::ApiError)
        expect(error.status).to eq(409)
        expect(error.message).to eq("Pipeline has deals")
      }
    end
  end

  describe "HTTP 200 error body" do
    it "raises UnprocessableEntityError when a write returns errors" do
      stub_request(:post, "https://api.getgist.com/pipelines").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect do
        client.pipelines.create(name: "Sales")
      end.to raise_error(GistAPI::UnprocessableEntityError)
    end
  end
end
