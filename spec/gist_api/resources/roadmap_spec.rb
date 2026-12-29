# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Roadmap do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:post) do
    {
      "id" => 7,
      "title" => "Export filtered reports",
      "body_html" => "<p>Download the selected rows.</p>",
      "board_id" => 3,
      "status" => "planned",
      "votes" => 12,
      "published_at" => "2026-12-20T10:00:00.000Z"
    }
  end
  let(:second_post) do
    post.merge("id" => 8, "title" => "Scheduled exports", "status" => "in_progress")
  end

  describe "#list" do
    it "filters live roadmap rows by board and status and returns a roadmap List" do
      url = "https://api.getgist.com/roadmap?board_id=3&status=planned&page=2&per_page=20"
      page = {
        "first" => "https://api.getgist.com/roadmap?board_id=3&status=planned&page=1&per_page=20",
        "last" => url
      }
      stub_request(:get, url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(
          status: 200,
          body: JSON.generate("roadmap" => [post], "total_count" => 1, "pages" => page)
        )

      list = client.roadmap.list(board_id: 3, status: "planned", page: 2, per_page: 20)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([post])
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

    it "follows roadmap pages lazily, validates filters, allows read-only keys and retries GET" do
      base = "https://api.getgist.com"
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      first_url = "#{base}/roadmap?board_id=3&status=planned&page=1&per_page=1"
      next_url = "#{base}/roadmap?board_id=3&status=planned&page=2&per_page=1"
      board_filter_url = "#{base}/roadmap?board_id=03"
      status_filter_url = "#{base}/roadmap?status=blocked"
      unknown_filter_url = "#{base}/roadmap?q=export"
      readonly_url = "#{base}/roadmap?board_id=3"
      retry_url = "#{base}/roadmap?page=1"
      first_pages = { "first" => first_url, "next" => next_url, "last" => next_url }
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }]
      }
      unavailable = { "status" => "error", "errors" => "Unavailable" }
      stub_request(:get, first_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(
          status: 200,
          body: JSON.generate("roadmap" => [post], "total_count" => 2, "pages" => first_pages)
        )
      stub_request(:get, next_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(
          status: 200,
          body: JSON.generate("roadmap" => [second_post], "total_count" => 2, "pages" => {})
        )
      [board_filter_url, status_filter_url, unknown_filter_url].each do |url|
        stub_request(:get, url)
          .with(headers: { "Authorization" => "Bearer tok" })
          .to_return(status: 422, body: JSON.generate(invalid))
      end
      stub_request(:get, readonly_url)
        .with(headers: { "Authorization" => "Bearer sk-gist-read-only" })
        .to_return(
          status: 200,
          body: JSON.generate("roadmap" => [post], "total_count" => 1, "pages" => {})
        )
      stub_request(:get, retry_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 503, body: JSON.generate(unavailable))
        .then.to_return(
          status: 200,
          body: JSON.generate("roadmap" => [post], "total_count" => 1, "pages" => {})
        )

      first_page = client.roadmap.list(board_id: 3, status: "planned", page: 1, per_page: 1)

      expect(first_page.to_a).to eq([post])
      expect(first_page.pages).to eq(first_pages)
      expect(first_page.next_page?).to be(true)
      expect(a_request(:get, next_url)).not_to have_been_made

      last_page = first_page.next_page

      expect(last_page).to be_a(GistAPI::List)
      expect(last_page.to_a).to eq([second_post])
      expect(last_page.pages).to eq({})
      expect(last_page.next_page?).to be(false)
      expect(last_page.next_page).to be_nil

      expect { client.roadmap.list(board_id: "03") }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      expect { client.roadmap.list(status: "blocked") }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      expect { client.roadmap.list(q: "export") }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      readonly_list = readonly.roadmap.list(board_id: 3)

      expect(readonly_list.to_a).to eq([post])
      expect(readonly_list.pages).to eq({})
      expect(retrying.roadmap.list(page: 1).to_a).to eq([post])
      expect(a_request(:get, first_url)).to have_been_made.once
      expect(a_request(:get, next_url)).to have_been_made.once
      expect(a_request(:get, board_filter_url)).to have_been_made.once
      expect(a_request(:get, status_filter_url)).to have_been_made.once
      expect(a_request(:get, unknown_filter_url)).to have_been_made.once
      expect(
        a_request(:get, readonly_url)
          .with(headers: { "Authorization" => "Bearer sk-gist-read-only" })
      ).to have_been_made.once
      expect(
        a_request(:get, retry_url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.twice
      {
        first_url => 1,
        next_url => 1,
        board_filter_url => 1,
        status_filter_url => 1,
        unknown_filter_url => 1,
        readonly_url => 1,
        retry_url => 2
      }.each do |url, count|
        expect(
          a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
        ).to have_been_made.times(count)
      end
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(8)
      expect(a_request(:post, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/(boards|posts|ideas)})).not_to have_been_made
    end
  end

  describe "#find" do
    it "fetches a live roadmap post by public post ID and unwraps the post envelope" do
      url = "https://api.getgist.com/roadmap/7"
      stub_request(:get, url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(
          status: 200,
          body: JSON.generate("post" => post, "extra" => "ignored")
        )

      result = client.roadmap.find(7)

      expect(result).to eq(post)
      expect(
        a_request(:get, url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.once
      expect(
        a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/(posts|ideas)})).not_to have_been_made
      expect(a_request(:post, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end

    it "returns 404 for unpublished posts without draft lookup and covers ids, encoding, permission and retries" do
      base = "https://api.getgist.com"
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      oauth = GistAPI::Client.new(access_token: "oauth-no-ideas")
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      missing_url = "#{base}/roadmap/8"
      encoded_url = "#{base}/roadmap/bad%2Eid"
      readonly_url = "#{base}/roadmap/7"
      denied_url = "#{base}/roadmap/7"
      retry_url = "#{base}/roadmap/9"
      missing = {
        "errors" => [
          { "code" => "not_found", "field" => nil, "value" => nil,
            "message" => "Couldn't find Public_roadmap" }
        ]
      }
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }]
      }
      forbidden = {
        "errors" => [{ "code" => "action_forbidden", "message" => "Feedback access denied" }]
      }
      unavailable = { "status" => "error", "errors" => "Unavailable" }
      retried_post = post.merge("id" => 9, "title" => "Post 9")
      stub_request(:get, missing_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 404, body: JSON.generate(missing))
      stub_request(:get, encoded_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 422, body: JSON.generate(invalid))
      stub_request(:get, readonly_url)
        .with(headers: { "Authorization" => "Bearer sk-gist-read-only" })
        .to_return(status: 200, body: JSON.generate("post" => post))
      stub_request(:get, denied_url)
        .with(headers: { "Authorization" => "Bearer oauth-no-ideas" })
        .to_return(status: 403, body: JSON.generate(forbidden))
      stub_request(:get, retry_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 503, body: JSON.generate(unavailable))
        .then.to_return(status: 200, body: JSON.generate("post" => retried_post))

      [nil, "", " ", ".", ".."].each do |invalid_id|
        message = [nil, "", " "].include?(invalid_id) ? "post_id is required" : "post_id is invalid"
        expect { client.roadmap.find(invalid_id) }.to raise_error(ArgumentError, message)
      end
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made

      expect(client.roadmap).to be_a(described_class)
      expect(client.roadmap).to be(client.roadmap)
      expect { client.roadmap.find(8) }.to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Public_roadmap")
        expect(error.full_message).not_to include("tok")
      end
      expect { client.roadmap.find("bad.id") }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      expect(readonly.roadmap.find(7)).to eq(post)
      expect { oauth.roadmap.find(7) }.to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("Feedback access denied")
        expect(error.full_message).not_to include("oauth-no-ideas")
      end
      expect(retrying.roadmap.find(9)).to eq(retried_post)
      [client, readonly, oauth, retrying].each do |instance|
        expect(instance.inspect).not_to include("tok", "sk-gist-read-only", "oauth-no-ideas")
        expect(instance.roadmap.inspect).not_to include("tok", "sk-gist-read-only", "oauth-no-ideas")
      end

      expect(
        a_request(:get, missing_url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.once
      expect(
        a_request(:get, encoded_url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.once
      expect(
        a_request(:get, readonly_url)
          .with(headers: { "Authorization" => "Bearer sk-gist-read-only" })
      ).to have_been_made.once
      expect(
        a_request(:get, denied_url)
          .with(headers: { "Authorization" => "Bearer oauth-no-ideas" })
      ).to have_been_made.once
      expect(
        a_request(:get, retry_url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.twice
      {
        missing_url => 1,
        encoded_url => 1,
        readonly_url => 2,
        retry_url => 2
      }.each do |url, count|
        expect(
          a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
        ).to have_been_made.times(count)
      end
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(6)
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/(posts|ideas)})).not_to have_been_made
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:post, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end
  end
end
