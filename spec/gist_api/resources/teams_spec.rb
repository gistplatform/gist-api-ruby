# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Teams do
  let(:transport) do
    GistAPI::Transport.new(
      access_token: "tok",
      base_url: "https://api.getgist.com",
      open_timeout: 5,
      read_timeout: 30,
      max_retries: 2
    )
  end
  let(:teams) { described_class.new(transport) }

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

  describe GistAPI::Resources::Base do
    subject(:base) { described_class.new(transport) }

    it "builds percent-encoded paths" do
      expect(base.send(:path, "teams")).to eq("/teams")
      expect(base.send(:path, "teams", "a/b c")).to eq("/teams/a%2Fb%20c")
    end

    it "requires a non-blank id" do
      expect(base.send(:require_id!, 5)).to eq(5)
      expect { base.send(:require_id!, nil) }.to raise_error(ArgumentError, "id is required")
      expect { base.send(:require_id!, "  ", "team_id") }.to raise_error(ArgumentError, "team_id is required")
    end

    it "merges attributes and stringifies top-level keys" do
      hash = { "name" => "Ada", nested: { inner: 1 } }

      result = base.send(:attributes, hash, { id: 5 })

      expect(result).to eq("name" => "Ada", "nested" => { inner: 1 }, "id" => 5)
      expect(base.send(:attributes, nil, { name: "Ada" })).to eq("name" => "Ada")
      expect { base.send(:attributes, [], {}) }.to raise_error(ArgumentError, "attributes must be a Hash")
    end

    it "unwraps an envelope only when the body has the key" do
      expect(base.send(:unwrap, { "team" => { "id" => 1 } }, "team")).to eq("id" => 1)
      expect(base.send(:unwrap, { "id" => 1 }, "team")).to eq("id" => 1)
      expect(base.send(:unwrap, { "id" => 1 }, nil)).to eq("id" => 1)
      expect(base.send(:unwrap, nil, "team")).to be_nil
      expect(base.send(:unwrap, { "team" => nil }, "team")).to be_nil
    end

    it "posts and unwraps a response envelope" do
      stub_request(:post, "https://api.getgist.com/contacts").to_return(
        status: 201,
        body: JSON.generate("contact" => { "id" => 9 })
      )

      result = base.send(:http_post, "/contacts", { name: "Ada" }, envelope: "contact")

      expect(result).to eq("id" => 9)
      expect(
        a_request(:post, "https://api.getgist.com/contacts")
          .with(body: JSON.generate(name: "Ada"), headers: { "Content-Type" => "application/json" })
      ).to have_been_made.once
    end

    it "patches and unwraps a response envelope" do
      stub_request(:patch, "https://api.getgist.com/contacts/9").to_return(
        status: 200,
        body: JSON.generate("contact" => { "id" => 9, "name" => "Grace" })
      )

      result = base.send(:http_patch, "/contacts/9", { name: "Grace" }, envelope: "contact")

      expect(result).to eq("id" => 9, "name" => "Grace")
      expect(
        a_request(:patch, "https://api.getgist.com/contacts/9")
          .with(body: JSON.generate(name: "Grace"))
      ).to have_been_made.once
    end

    it "deletes with query and body and unwraps a response envelope" do
      stub_request(:delete, "https://api.getgist.com/contacts?force=true").to_return(
        status: 200,
        body: JSON.generate("deleted" => true)
      )

      result = base.send(
        :http_delete,
        "/contacts",
        query: { force: true, skip: nil },
        body: { ids: [9] },
        envelope: "deleted"
      )

      expect(result).to be(true)
      expect(
        a_request(:delete, "https://api.getgist.com/contacts?force=true")
          .with(body: JSON.generate(ids: [9]))
      ).to have_been_made.once
    end
  end
end
