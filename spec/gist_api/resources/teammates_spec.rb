# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Teammates do
  let(:transport) do
    GistAPI::Transport.new(
      access_token: "tok",
      base_url: "https://api.getgist.com",
      open_timeout: 5,
      read_timeout: 30,
      max_retries: 2
    )
  end
  let(:teammates) { described_class.new(transport) }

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
end
