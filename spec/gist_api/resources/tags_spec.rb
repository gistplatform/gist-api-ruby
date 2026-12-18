# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Tags do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#list" do
    it "requests tags with query params and returns a List" do
      stub_request(:get, "https://api.getgist.com/tags?page=2").to_return(
        status: 200,
        body: JSON.generate(
          "tags" => [{ "id" => 1, "name" => "VIP" }],
          "pages" => {}
        )
      )

      list = client.tags.list(page: 2)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 1, "name" => "VIP" }])
      expect(a_request(:get, "https://api.getgist.com/tags?page=2")).to have_been_made.once
    end
  end

  describe "#create" do
    it "posts the name and unwraps the tag envelope" do
      stub_request(:post, "https://api.getgist.com/tags").with(
        body: { "name" => "VIP" }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("tag" => { "id" => 4, "name" => "VIP" })
      )

      tag = client.tags.create(name: "VIP")

      expect(tag).to eq("id" => 4, "name" => "VIP")
      expect(
        a_request(:post, "https://api.getgist.com/tags")
          .with(body: { "name" => "VIP" }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError for a blank name" do
      expect { client.tags.create(name: " ") }.to raise_error(ArgumentError, "name is required")
    end
  end

  describe "#update" do
    it "posts the id and name and unwraps the tag envelope" do
      stub_request(:post, "https://api.getgist.com/tags").with(
        body: '{"id":5,"name":"VIP"}'
      ).to_return(
        status: 200,
        body: JSON.generate("tag" => { "id" => 5, "name" => "VIP" })
      )

      tag = client.tags.update(5, name: "VIP")

      expect(tag).to eq("id" => 5, "name" => "VIP")
      expect(
        a_request(:post, "https://api.getgist.com/tags")
          .with(body: '{"id":5,"name":"VIP"}')
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil id" do
      expect { client.tags.update(nil, name: "VIP") }.to raise_error(ArgumentError, "id is required")
    end

    it "raises ArgumentError for a blank name" do
      expect { client.tags.update(5, name: " ") }.to raise_error(ArgumentError, "name is required")
    end
  end

  describe "#tag_contacts" do
    it "posts the name, contacts and optional id and unwraps the tag envelope" do
      stub_request(:post, "https://api.getgist.com/tags").with(
        body: '{"name":"VIP","contacts":[{"email":"a@x.com"}],"id":5}'
      ).to_return(
        status: 200,
        body: JSON.generate("tag" => { "id" => 5, "name" => "VIP" })
      )

      tag = client.tags.tag_contacts(name: "VIP", contacts: [{ email: "a@x.com" }], id: 5)

      expect(tag).to eq("id" => 5, "name" => "VIP")
      expect(
        a_request(:post, "https://api.getgist.com/tags")
          .with(body: '{"name":"VIP","contacts":[{"email":"a@x.com"}],"id":5}')
      ).to have_been_made.once
    end

    it "omits id when it is nil" do
      stub_request(:post, "https://api.getgist.com/tags").with(
        body: { "name" => "VIP", "contacts" => [{ "email" => "a@x.com" }] }.to_json
      ).to_return(
        status: 200,
        body: JSON.generate("tag" => { "id" => 5, "name" => "VIP" })
      )

      tag = client.tags.tag_contacts(name: "VIP", contacts: [{ email: "a@x.com" }])

      expect(tag).to eq("id" => 5, "name" => "VIP")
      expect(
        a_request(:post, "https://api.getgist.com/tags")
          .with(body: { "name" => "VIP", "contacts" => [{ "email" => "a@x.com" }] }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError for an empty contacts array" do
      expect do
        client.tags.tag_contacts(name: "a", contacts: [])
      end.to raise_error(ArgumentError, "contacts must be a non-empty Array")
    end

    it "raises ArgumentError when a contact is not a Hash" do
      expect do
        client.tags.tag_contacts(name: "VIP", contacts: ["a@x.com"])
      end.to raise_error(ArgumentError, "each contact must be a Hash")
    end

    it "raises ArgumentError for a blank name" do
      expect do
        client.tags.tag_contacts(name: " ", contacts: [{ email: "a@x.com" }])
      end.to raise_error(ArgumentError, "name is required")
    end
  end

  describe "#untag_contacts" do
    it "posts stringified contacts with untag true and unwraps the tag envelope" do
      stub_request(:post, "https://api.getgist.com/tags").with(
        body: '{"name":"VIP","contacts":[{"email":"a@x.com","untag":true}],"id":5}'
      ).to_return(
        status: 200,
        body: JSON.generate("tag" => { "id" => 5, "name" => "VIP" })
      )

      tag = client.tags.untag_contacts(name: "VIP", contacts: [{ email: "a@x.com" }], id: 5)

      expect(tag).to eq("id" => 5, "name" => "VIP")
      expect(
        a_request(:post, "https://api.getgist.com/tags")
          .with(body: '{"name":"VIP","contacts":[{"email":"a@x.com","untag":true}],"id":5}')
      ).to have_been_made.once
    end

    it "adds untag true to every contact" do
      stub_request(:post, "https://api.getgist.com/tags").with(
        body: '{"name":"VIP","contacts":[{"email":"a@x.com","untag":true},{"email":"b@x.com","untag":true}]}'
      ).to_return(
        status: 200,
        body: JSON.generate("tag" => { "id" => 5, "name" => "VIP" })
      )

      tag = client.tags.untag_contacts(
        name: "VIP",
        contacts: [{ "email" => "a@x.com" }, { email: "b@x.com" }]
      )

      expect(tag).to eq("id" => 5, "name" => "VIP")
      expect(
        a_request(:post, "https://api.getgist.com/tags").with(
          body: '{"name":"VIP","contacts":[{"email":"a@x.com","untag":true},{"email":"b@x.com","untag":true}]}'
        )
      ).to have_been_made.once
    end

    it "raises ArgumentError for a non-array contacts value" do
      expect do
        client.tags.untag_contacts(name: "a", contacts: "x")
      end.to raise_error(ArgumentError, "contacts must be a non-empty Array")
    end

    it "raises ArgumentError when a contact is not a Hash" do
      expect do
        client.tags.untag_contacts(name: "VIP", contacts: ["a@x.com"])
      end.to raise_error(ArgumentError, "each contact must be a Hash")
    end
  end

  describe "#delete" do
    it "deletes a tag by id and unwraps the tag envelope" do
      stub_request(:delete, "https://api.getgist.com/tags/5").to_return(
        status: 200,
        body: JSON.generate("tag" => { "id" => 5, "deleted" => true })
      )

      result = client.tags.delete(5)

      expect(result).to eq("id" => 5, "deleted" => true)
      expect(a_request(:delete, "https://api.getgist.com/tags/5")).to have_been_made.once
    end

    it "raises ArgumentError for a blank id" do
      expect { client.tags.delete("") }.to raise_error(ArgumentError, "id is required")
    end
  end
end
