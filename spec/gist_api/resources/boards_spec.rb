# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Boards do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:board) { { "id" => 3, "name" => "Feature requests" } }
  let(:second_board) { { "id" => 4, "name" => "Integrations" } }

  describe "#list" do
    it "pages boards with paging-only parameters and returns a boards List" do
      url = "https://api.getgist.com/boards?page=2&per_page=20"
      page = {
        "first" => "https://api.getgist.com/boards?page=1&per_page=20",
        "last" => "https://api.getgist.com/boards?page=2&per_page=20"
      }
      stub_request(:get, url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(
          status: 200,
          body: JSON.generate("boards" => [board], "total_count" => 1, "pages" => page)
        )

      list = client.boards.list(page: 2, per_page: 20)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([board])
      expect(list.pages).to eq(page)
      expect(list.next_page?).to be(false)
      expect(list).not_to respond_to(:total_count)
      expect(
        a_request(:get, url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.once
      expect(
        a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
      ).to have_been_made.once
      expect(
        a_request(:get, url).with(
          headers: {
            "Accept" => "application/json",
            "User-Agent" => %r{\Agist_api/#{Regexp.escape(GistAPI::VERSION)} ruby/}
          }
        )
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
    end

    it "follows board pages lazily, rejects filters and malformed paging, and allows read-only keys" do
      base = "https://api.getgist.com"
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      first_url = "#{base}/boards?page=1&per_page=1"
      next_url = "#{base}/boards?page=2&per_page=1"
      filter_url = "#{base}/boards?q=Feature+requests&board_id=3"
      paging_url = "#{base}/boards?page=02"
      readonly_url = "#{base}/boards?per_page=1"
      first_pages = { "first" => first_url, "next" => next_url, "last" => next_url }
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }]
      }
      stub_request(:get, first_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(
          status: 200,
          body: JSON.generate("boards" => [board], "total_count" => 2, "pages" => first_pages)
        )
      stub_request(:get, next_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(
          status: 200,
          body: JSON.generate("boards" => [second_board], "total_count" => 2, "pages" => {})
        )
      [filter_url, paging_url].each do |url|
        stub_request(:get, url)
          .with(headers: { "Authorization" => "Bearer tok" })
          .to_return(status: 422, body: JSON.generate(invalid))
      end
      stub_request(:get, readonly_url)
        .with(headers: { "Authorization" => "Bearer sk-gist-read-only" })
        .to_return(
          status: 200,
          body: JSON.generate("boards" => [board], "total_count" => 1, "pages" => {})
        )

      first_page = client.boards.list(page: 1, per_page: 1)

      expect(first_page.to_a).to eq([board])
      expect(first_page.pages).to eq(first_pages)
      expect(first_page.next_page?).to be(true)
      expect(a_request(:get, next_url)).not_to have_been_made

      last_page = first_page.next_page

      expect(last_page).to be_a(GistAPI::List)
      expect(last_page.to_a).to eq([second_board])
      expect(last_page.pages).to eq({})
      expect(last_page.next_page?).to be(false)
      expect(last_page.next_page).to be_nil

      expect { client.boards.list(q: "Feature requests", board_id: 3) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      expect { client.boards.list(page: "02") }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      readonly_list = readonly.boards.list(per_page: 1)

      expect(readonly_list).to be_a(GistAPI::List)
      expect(readonly_list.to_a).to eq([board])
      expect(readonly_list.pages).to eq({})
      expect(a_request(:get, first_url)).to have_been_made.once
      expect(a_request(:get, next_url)).to have_been_made.once
      expect(a_request(:get, filter_url)).to have_been_made.once
      expect(a_request(:get, paging_url)).to have_been_made.once
      expect(
        a_request(:get, readonly_url)
          .with(headers: { "Authorization" => "Bearer sk-gist-read-only" })
      ).to have_been_made.once
      [first_url, next_url, filter_url, paging_url, readonly_url].each do |url|
        expect(
          a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
        ).to have_been_made.once
      end
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(5)
    end
  end

  describe "#find" do
    it "fetches a board by id and unwraps the board envelope" do
      url = "https://api.getgist.com/boards/3"
      stub_request(:get, url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(
          status: 200,
          body: JSON.generate("board" => board, "extra" => "ignored")
        )

      result = client.boards.find(3)

      expect(result).to eq(board)
      expect(
        a_request(:get, url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.once
      expect(
        a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:post, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end

    it "allows read-only finds, rejects invalid ids, encodes paths and surfaces 404, permission and retry rules" do
      base = "https://api.getgist.com"
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      oauth = GistAPI::Client.new(access_token: "oauth-no-ideas")
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      readonly_url = "#{base}/boards/3"
      denied_url = "#{base}/boards/4"
      missing_url = "#{base}/boards/99"
      encoded_url = "#{base}/boards/b%2F1%20%2B%40%2Ev1"
      retry_url = "#{base}/boards/5"
      forbidden = {
        "errors" => [{ "code" => "action_forbidden", "message" => "Feedback access denied" }]
      }
      missing = {
        "errors" => [
          { "code" => "not_found", "field" => nil, "value" => nil,
            "message" => "Couldn't find Public_roadmap" }
        ]
      }
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }]
      }
      unavailable = { "status" => "error", "errors" => "Unavailable" }
      stub_request(:get, readonly_url)
        .with(headers: { "Authorization" => "Bearer sk-gist-read-only" })
        .to_return(status: 200, body: JSON.generate("board" => board))
      stub_request(:get, denied_url)
        .with(headers: { "Authorization" => "Bearer oauth-no-ideas" })
        .to_return(status: 403, body: JSON.generate(forbidden))
      stub_request(:get, missing_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 404, body: JSON.generate(missing))
      stub_request(:get, encoded_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 422, body: JSON.generate(invalid))
      stub_request(:get, retry_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 503, body: JSON.generate(unavailable))
        .then.to_return(status: 200, body: JSON.generate("board" => board.merge("id" => 5)))

      [nil, "", " ", ".", ".."].each do |invalid_id|
        message = [nil, "", " "].include?(invalid_id) ? "id is required" : "id is invalid"
        expect { client.boards.find(invalid_id) }.to raise_error(ArgumentError, message)
      end
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made

      expect(client.boards).to be_a(described_class)
      expect(client.boards).to be(client.boards)
      expect(readonly.boards.find(3)).to eq(board)
      expect { oauth.boards.find(4) }.to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("Feedback access denied")
        expect(error.full_message).not_to include("oauth-no-ideas")
      end
      expect { client.boards.find(99) }.to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Public_roadmap")
        expect(error.full_message).not_to include("tok")
      end
      expect { client.boards.find("b/1 +@.v1") }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      expect(retrying.boards.find(5)).to eq(board.merge("id" => 5))
      [client, readonly, oauth, retrying].each do |instance|
        expect(instance.inspect).not_to include("tok", "sk-gist-read-only", "oauth-no-ideas")
        expect(instance.boards.inspect).not_to include("tok", "sk-gist-read-only", "oauth-no-ideas")
      end

      expect(
        a_request(:get, readonly_url)
          .with(headers: { "Authorization" => "Bearer sk-gist-read-only" })
      ).to have_been_made.once
      expect(
        a_request(:get, denied_url)
          .with(headers: { "Authorization" => "Bearer oauth-no-ideas" })
      ).to have_been_made.once
      expect(
        a_request(:get, missing_url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.once
      expect(
        a_request(:get, encoded_url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.once
      expect(
        a_request(:get, retry_url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.twice
      {
        readonly_url => 1,
        denied_url => 1,
        missing_url => 1,
        encoded_url => 1,
        retry_url => 2
      }.each do |url, count|
        expect(
          a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
        ).to have_been_made.times(count)
      end
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(6)
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/(posts|ideas)})).not_to have_been_made
      expect(a_request(:post, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end
  end
end
