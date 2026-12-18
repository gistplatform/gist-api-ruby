# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Stages do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#list" do
    it "requests the pipeline's stages and returns a List" do
      stub_request(:get, "https://api.getgist.com/pipelines/3/stages").to_return(
        status: 200,
        body: JSON.generate(
          "stages" => [{ "id" => 1, "name" => "Qualified" }],
          "pages" => {}
        )
      )

      list = client.stages.list(3)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 1, "name" => "Qualified" }])
      expect(a_request(:get, "https://api.getgist.com/pipelines/3/stages")).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot pipeline_id" do
      expect { client.stages.list(nil) }.to raise_error(ArgumentError, "pipeline_id is required")
      expect { client.stages.list(".") }.to raise_error(ArgumentError, "pipeline_id is invalid")
    end
  end

  describe "#find" do
    it "fetches a stage by id and unwraps the stage envelope" do
      stub_request(:get, "https://api.getgist.com/pipelines/3/stages/7").to_return(
        status: 200,
        body: JSON.generate("stage" => { "id" => 7, "name" => "Qualified" })
      )

      stage = client.stages.find(3, 7)

      expect(stage).to eq("id" => 7, "name" => "Qualified")
      expect(a_request(:get, "https://api.getgist.com/pipelines/3/stages/7")).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot pipeline_id or id" do
      expect { client.stages.find(nil, 7) }.to raise_error(ArgumentError, "pipeline_id is required")
      expect { client.stages.find(".", 7) }.to raise_error(ArgumentError, "pipeline_id is invalid")
      expect { client.stages.find(3, nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.stages.find(3, ".") }.to raise_error(ArgumentError, "id is invalid")
    end
  end

  describe "#create" do
    it "posts attributes under the pipeline and unwraps the stage envelope" do
      stub_request(:post, "https://api.getgist.com/pipelines/3/stages").with(
        body: { "name" => "Qualified" }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("stage" => { "id" => 7, "name" => "Qualified" })
      )

      stage = client.stages.create(3, name: "Qualified")

      expect(stage).to eq("id" => 7, "name" => "Qualified")
      expect(
        a_request(:post, "https://api.getgist.com/pipelines/3/stages").with(body: { "name" => "Qualified" }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot pipeline_id" do
      expect do
        client.stages.create(nil, name: "Qualified")
      end.to raise_error(ArgumentError, "pipeline_id is required")
      expect do
        client.stages.create(".", name: "Qualified")
      end.to raise_error(ArgumentError, "pipeline_id is invalid")
    end
  end

  describe "#update" do
    it "patches attributes and unwraps the stage envelope" do
      stub_request(:patch, "https://api.getgist.com/pipelines/3/stages/7").with(
        body: { "name" => "Won" }.to_json
      ).to_return(
        status: 200,
        body: JSON.generate("stage" => { "id" => 7, "name" => "Won" })
      )

      stage = client.stages.update(3, 7, name: "Won")

      expect(stage).to eq("id" => 7, "name" => "Won")
      expect(
        a_request(:patch, "https://api.getgist.com/pipelines/3/stages/7").with(body: { "name" => "Won" }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot pipeline_id or id" do
      expect { client.stages.update(nil, 7, name: "Won") }.to raise_error(ArgumentError, "pipeline_id is required")
      expect { client.stages.update(".", 7, name: "Won") }.to raise_error(ArgumentError, "pipeline_id is invalid")
      expect { client.stages.update(3, nil, name: "Won") }.to raise_error(ArgumentError, "id is required")
      expect { client.stages.update(3, ".", name: "Won") }.to raise_error(ArgumentError, "id is invalid")
    end
  end

  describe "#delete" do
    it "deletes a stage by id and unwraps the stage envelope" do
      stub_request(:delete, "https://api.getgist.com/pipelines/3/stages/7").to_return(
        status: 200,
        body: JSON.generate("stage" => { "id" => 7, "deleted" => true })
      )

      result = client.stages.delete(3, 7)

      expect(result).to eq("id" => 7, "deleted" => true)
      expect(a_request(:delete, "https://api.getgist.com/pipelines/3/stages/7")).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot pipeline_id or id" do
      expect { client.stages.delete(nil, 7) }.to raise_error(ArgumentError, "pipeline_id is required")
      expect { client.stages.delete(".", 7) }.to raise_error(ArgumentError, "pipeline_id is invalid")
      expect { client.stages.delete(3, nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.stages.delete(3, ".") }.to raise_error(ArgumentError, "id is invalid")
    end
  end

  describe "HTTP 200 error body" do
    it "raises UnprocessableEntityError when a write returns errors" do
      stub_request(:post, "https://api.getgist.com/pipelines/3/stages").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect do
        client.stages.create(3, name: "Qualified")
      end.to raise_error(GistAPI::UnprocessableEntityError)
    end
  end
end
