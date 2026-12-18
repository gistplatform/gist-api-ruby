# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Teammates do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:teammates) { client.teammates }

  describe "#list" do
    it "unwraps teammates into a List" do
      stub_request(:get, "https://api.getgist.com/teammates").to_return(
        status: 200,
        body: JSON.generate(
          "teammates" => [{ "id" => 3, "name" => "Ada" }],
          "pages" => {}
        )
      )

      list = teammates.list

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 3, "name" => "Ada" }])
      expect(list.next_page?).to be(false)
      expect(a_request(:get, "https://api.getgist.com/teammates")).to have_been_made.once
    end
  end

  describe "#find" do
    it "fetches a teammate by id and unwraps the teammate envelope" do
      stub_request(:get, "https://api.getgist.com/teammates/5").to_return(
        status: 200,
        body: JSON.generate("teammate" => { "id" => 5, "name" => "Ada" })
      )

      teammate = teammates.find(5)

      expect(teammate).to eq("id" => 5, "name" => "Ada")
      expect(a_request(:get, "https://api.getgist.com/teammates/5")).to have_been_made.once
    end

    it "raises ArgumentError for a nil id" do
      expect { teammates.find(nil) }.to raise_error(ArgumentError, "id is required")
    end

    it "raises ArgumentError for a blank id" do
      expect { teammates.find(" ") }.to raise_error(ArgumentError, "id is required")
    end

    it "percent-encodes the id in the path" do
      stub_request(:get, "https://api.getgist.com/teammates/a%2Fb").to_return(
        status: 200,
        body: JSON.generate("teammate" => { "id" => "a/b" })
      )

      result = teammates.find("a/b")

      expect(result).to eq("id" => "a/b")
      expect(a_request(:get, "https://api.getgist.com/teammates/a%2Fb")).to have_been_made.once
    end
  end

  describe "#find_by" do
    it "fetches a teammate by email and unwraps the teammate envelope" do
      stub_request(:get, "https://api.getgist.com/teammates?email=a%40example.com").to_return(
        status: 200,
        body: JSON.generate("teammate" => { "id" => 5, "email" => "a@example.com" })
      )

      teammate = teammates.find_by(email: "a@example.com")

      expect(teammate).to eq("id" => 5, "email" => "a@example.com")
      expect(
        a_request(:get, "https://api.getgist.com/teammates?email=a%40example.com")
      ).to have_been_made.once
    end

    it "raises NotFoundError when no teammate matches" do
      stub_request(:get, "https://api.getgist.com/teammates?email=missing%40example.com").to_return(
        status: 404,
        body: JSON.generate("errors" => [{ "code" => "not_found", "message" => "Couldn't find Teammate" }])
      )

      expect { teammates.find_by(email: "missing@example.com") }
        .to raise_error(GistAPI::NotFoundError, "Couldn't find Teammate")
    end

    it "raises ArgumentError for a blank email" do
      [nil, "", "   "].each do |email|
        expect { teammates.find_by(email: email) }
          .to raise_error(ArgumentError, "email must not be blank")
      end
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/teammates})).not_to have_been_made
    end
  end
end
