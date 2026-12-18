# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Teams do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:teams) { client.teams }

  describe "#list" do
    it "unwraps teams into a List" do
      stub_request(:get, "https://api.getgist.com/teams").to_return(
        status: 200,
        body: JSON.generate(
          "teams" => [{ "id" => 1, "name" => "Support" }],
          "pages" => { "next" => "https://api.getgist.com/teams?page=2" }
        )
      )

      list = teams.list

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 1, "name" => "Support" }])
      expect(list.next_page?).to be(true)
      expect(a_request(:get, "https://api.getgist.com/teams")).to have_been_made.once
    end
  end

  describe "#find" do
    it "fetches a team by id and unwraps the team envelope" do
      stub_request(:get, "https://api.getgist.com/teams/5").to_return(
        status: 200,
        body: JSON.generate("team" => { "id" => 5, "name" => "Support" })
      )

      team = teams.find(5)

      expect(team).to eq("id" => 5, "name" => "Support")
      expect(a_request(:get, "https://api.getgist.com/teams/5")).to have_been_made.once
    end

    it "returns the whole body when the response has no team key" do
      stub_request(:get, "https://api.getgist.com/teams/5").to_return(
        status: 200,
        body: JSON.generate("id" => 5, "name" => "Support")
      )

      expect(client.teams.find(5)).to eq("id" => 5, "name" => "Support")
    end

    it "raises ArgumentError for a nil id" do
      expect { teams.find(nil) }.to raise_error(ArgumentError, "id is required")
    end

    it "raises ArgumentError for a blank id" do
      expect { teams.find(" ") }.to raise_error(ArgumentError, "id is required")
      expect { teams.find("") }.to raise_error(ArgumentError, "id is required")
    end

    it "percent-encodes the id in the path" do
      stub_request(:get, "https://api.getgist.com/teams/a%2Fb").to_return(
        status: 200,
        body: JSON.generate("team" => { "id" => "a/b" })
      )

      result = teams.find("a/b")

      expect(result).to eq("id" => "a/b")
      expect(a_request(:get, "https://api.getgist.com/teams/a%2Fb")).to have_been_made.once
    end
  end
end
