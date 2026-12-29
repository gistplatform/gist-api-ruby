# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Posts do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:base) { "https://api.getgist.com" }
  let(:draft_post) do
    {
      "id" => 7,
      "idea_id" => 42,
      "state" => "draft",
      "version" => 2,
      "status" => "planned",
      "draft" => {
        "title" => "Export filtered report",
        "body_html" => "<p>Download the selected rows.</p>",
        "board_id" => 3,
        "assignee_id" => 5
      },
      "live" => nil,
      "votes" => 12
    }
  end
  let(:second_draft_post) do
    draft_post.merge(
      "id" => 9,
      "idea_id" => 58,
      "draft" => draft_post["draft"].merge("title" => "Scheduled exports")
    )
  end
  let(:live_post) do
    {
      "id" => 8,
      "idea_id" => 57,
      "state" => "published",
      "version" => 4,
      "status" => "in_progress",
      "draft" => {
        "title" => "Scheduled exports",
        "body_html" => "<p>Run exports on a schedule.</p>",
        "board_id" => 3,
        "assignee_id" => nil
      },
      "live" => {
        "title" => "Scheduled exports",
        "body_html" => "<p>Run exports on a schedule.</p>",
        "board_id" => 3,
        "assignee_id" => nil
      },
      "votes" => 8
    }
  end
  let(:published_post) do
    draft_post.merge(
      "state" => "published",
      "version" => 3,
      "live" => draft_post["draft"]
    )
  end
  let(:unpublished_post) do
    live_post.merge(
      "state" => "unpublished",
      "version" => 5
    )
  end
  let(:post_preview) do
    {
      "post" => draft_post,
      "status" => "planned",
      "idea_status" => "open",
      "audience" => {
        "news_center_id" => nil,
        "ideas_on" => true,
        "roadmap_on" => true,
        "show_considering" => false,
        "site_live" => false
      },
      "names" => [],
      "image_alts" => [],
      "links" => [],
      "images" => 0,
      "review" => "post-review-token-7"
    }
  end
  let(:status_preview) do
    {
      "topic_id" => 57,
      "idea" => "planned",
      "next_idea" => "planned",
      "post" => "in_progress",
      "next_post" => "planned",
      "state" => "published",
      "live_title" => "Scheduled exports",
      "can_update_both" => true,
      "notification" => "followers",
      "review" => "status-review-token-8",
      "stops_release" => false,
      "shared_release" => false
    }
  end

  describe "#list" do
    it "filters private posts by state and idea ID and returns a posts List" do
      url = "#{base}/posts?state=draft&idea_id=42&page=2&per_page=20"
      page = {
        "first" => "#{base}/posts?state=draft&idea_id=42&page=1&per_page=20",
        "last" => url
      }
      stub_request(:get, url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(
          status: 200,
          body: JSON.generate("posts" => [draft_post], "total_count" => 1, "pages" => page)
        )

      list = client.posts.list(state: "draft", idea_id: 42, page: 2, per_page: 20)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([draft_post])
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
      expect(a_request(:post, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:patch, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end

    it "follows filtered pages, denies read-only and OAuth GETs, rejects bad filters and retries GET" do
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      oauth = GistAPI::Client.new(access_token: "oauth-no-publish")
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      first_url = "#{base}/posts?state=draft&idea_id=42&page=1&per_page=1"
      next_url = "#{base}/posts?state=draft&idea_id=42&page=2&per_page=1"
      readonly_url = "#{base}/posts?state=draft"
      oauth_url = "#{base}/posts?idea_id=42"
      state_url = "#{base}/posts?state=open"
      filter_url = "#{base}/posts?q=export"
      idea_url = "#{base}/posts?idea_id=03"
      page_url = "#{base}/posts?page=02"
      retry_url = "#{base}/posts?page=1"
      first_pages = { "first" => first_url, "next" => next_url, "last" => next_url }
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }]
      }
      forbidden = {
        "errors" => [{ "code" => "action_forbidden", "message" => "Feedback access denied" }]
      }
      unavailable = { "status" => "error", "errors" => "Unavailable" }
      stub_request(:get, first_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(
          status: 200,
          body: JSON.generate(
            "posts" => [draft_post], "total_count" => 2, "pages" => first_pages
          )
        )
      stub_request(:get, next_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(
          status: 200,
          body: JSON.generate(
            "posts" => [second_draft_post], "total_count" => 2, "pages" => {}
          )
        )
      stub_request(:get, readonly_url)
        .with(headers: { "Authorization" => "Bearer sk-gist-read-only" })
        .to_return(status: 403, body: JSON.generate(forbidden))
      stub_request(:get, oauth_url)
        .with(headers: { "Authorization" => "Bearer oauth-no-publish" })
        .to_return(status: 403, body: JSON.generate(forbidden))
      [state_url, filter_url, idea_url, page_url].each do |url|
        stub_request(:get, url)
          .with(headers: { "Authorization" => "Bearer tok" })
          .to_return(status: 422, body: JSON.generate(invalid))
      end
      stub_request(:get, retry_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 503, body: JSON.generate(unavailable))
        .then.to_return(
          status: 200,
          body: JSON.generate("posts" => [draft_post], "total_count" => 1, "pages" => {})
        )

      first_page = client.posts.list(state: "draft", idea_id: 42, page: 1, per_page: 1)

      expect(first_page.to_a).to eq([draft_post])
      expect(first_page.pages).to eq(first_pages)
      expect(first_page.next_page?).to be(true)
      expect(a_request(:get, next_url)).not_to have_been_made

      last_page = first_page.next_page

      expect(last_page).to be_a(GistAPI::List)
      expect(last_page.to_a).to eq([second_draft_post])
      expect(last_page.pages).to eq({})
      expect(last_page.next_page?).to be(false)
      expect(last_page.next_page).to be_nil

      expect { readonly.posts.list(state: "draft") }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("Feedback access denied")
        expect(error.full_message).not_to include("sk-gist-read-only")
      end
      expect { oauth.posts.list(idea_id: 42) }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("Feedback access denied")
        expect(error.full_message).not_to include("oauth-no-publish")
      end
      [
        -> { client.posts.list(state: "open") },
        -> { client.posts.list(q: "export") },
        -> { client.posts.list(idea_id: "03") },
        -> { client.posts.list(page: "02") }
      ].each do |call|
        expect(&call).to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("invalid_record")
          expect(error.message).to eq("Invalid Feedback parameters")
        end
      end
      expect(retrying.posts.list(page: 1).to_a).to eq([draft_post])

      expect(a_request(:get, first_url)).to have_been_made.once
      expect(a_request(:get, next_url)).to have_been_made.once
      expect(
        a_request(:get, readonly_url)
          .with(headers: { "Authorization" => "Bearer sk-gist-read-only" })
      ).to have_been_made.once
      expect(
        a_request(:get, oauth_url)
          .with(headers: { "Authorization" => "Bearer oauth-no-publish" })
      ).to have_been_made.once
      expect(a_request(:get, state_url)).to have_been_made.once
      expect(a_request(:get, filter_url)).to have_been_made.once
      expect(a_request(:get, idea_url)).to have_been_made.once
      expect(a_request(:get, page_url)).to have_been_made.once
      expect(
        a_request(:get, retry_url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.twice
      {
        first_url => 1,
        next_url => 1,
        readonly_url => 1,
        oauth_url => 1,
        state_url => 1,
        filter_url => 1,
        idea_url => 1,
        page_url => 1,
        retry_url => 2
      }.each do |url, count|
        expect(
          a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
        ).to have_been_made.times(count)
      end
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(10)
      expect(a_request(:post, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:patch, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end
  end

  describe "#find" do
    it "fetches a draft post by id and unwraps the post envelope" do
      url = "#{base}/posts/7"
      stub_request(:get, url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(
          status: 200,
          body: JSON.generate("post" => draft_post, "extra" => "ignored")
        )

      result = client.posts.find(7)

      expect(result).to eq(draft_post)
      expect(result["state"]).to eq("draft")
      expect(result["live"]).to be_nil
      expect(result["draft"]).to eq(draft_post["draft"])
      expect(
        a_request(:get, url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.once
      expect(
        a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:post, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:patch, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(
        a_request(:any, %r{/posts/[^/]+/(preview|publish|unpublish|status_preview|change_status)})
      ).not_to have_been_made
    end

    it "returns the live payload, denies read-only and OAuth GETs, and covers missing ids, encoding and retries" do
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      oauth = GistAPI::Client.new(access_token: "oauth-no-publish")
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      live_url = "#{base}/posts/8"
      readonly_url = "#{base}/posts/7"
      missing_url = "#{base}/posts/99"
      encoded_url = "#{base}/posts/p%2F1%20%2B%40%2Ev1"
      retry_url = "#{base}/posts/9"
      forbidden = {
        "errors" => [{ "code" => "action_forbidden", "message" => "Feedback access denied" }]
      }
      missing = {
        "errors" => [
          { "code" => "not_found", "field" => nil, "value" => nil, "message" => "Couldn't find Post" }
        ]
      }
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }]
      }
      unavailable = { "status" => "error", "errors" => "Unavailable" }
      retried_post = live_post.merge("id" => 9)
      stub_request(:get, live_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 200, body: JSON.generate("post" => live_post))
      stub_request(:get, readonly_url)
        .with(headers: { "Authorization" => "Bearer sk-gist-read-only" })
        .to_return(status: 403, body: JSON.generate(forbidden))
      stub_request(:get, readonly_url)
        .with(headers: { "Authorization" => "Bearer oauth-no-publish" })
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
        .then.to_return(status: 200, body: JSON.generate("post" => retried_post))

      [nil, "", " ", ".", ".."].each do |invalid_id|
        message = [nil, "", " "].include?(invalid_id) ? "id is required" : "id is invalid"
        expect { client.posts.find(invalid_id) }.to raise_error(ArgumentError, message)
      end
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made

      expect(client.posts).to be_a(described_class)
      expect(client.posts).to be(client.posts)
      live_result = client.posts.find(8)

      expect(live_result).to eq(live_post)
      expect(live_result["state"]).to eq("published")
      expect(live_result["draft"]).to eq(live_post["draft"])
      expect(live_result["live"]).to eq(live_post["live"])
      expect { readonly.posts.find(7) }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("Feedback access denied")
        expect(error.full_message).not_to include("sk-gist-read-only")
      end
      expect { oauth.posts.find(7) }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("Feedback access denied")
        expect(error.full_message).not_to include("oauth-no-publish")
      end
      expect { client.posts.find(99) }
        .to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Post")
        expect(error.full_message).not_to include("tok")
      end
      expect { client.posts.find("p/1 +@.v1") }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      expect(retrying.posts.find(9)).to eq(retried_post)
      [client, readonly, oauth, retrying].each do |instance|
        expect(instance.inspect).not_to include("tok", "sk-gist-read-only", "oauth-no-publish")
        expect(instance.posts.inspect).not_to include(
          "tok", "sk-gist-read-only", "oauth-no-publish"
        )
      end

      expect(
        a_request(:get, live_url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.once
      expect(
        a_request(:get, readonly_url)
          .with(headers: { "Authorization" => "Bearer sk-gist-read-only" })
      ).to have_been_made.once
      expect(
        a_request(:get, readonly_url)
          .with(headers: { "Authorization" => "Bearer oauth-no-publish" })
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
        live_url => 1,
        readonly_url => 2,
        missing_url => 1,
        encoded_url => 1,
        retry_url => 2
      }.each do |url, count|
        expect(
          a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
        ).to have_been_made.times(count)
      end
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(7)
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:post, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:patch, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(
        a_request(:any, %r{/posts/[^/]+/(preview|publish|unpublish|status_preview|change_status)})
      ).not_to have_been_made
    end
  end

  describe "#create" do
    it "creates a draft from an idea id and unwraps the post envelope" do
      url = "#{base}/posts"
      payload = { "idea_id" => 42 }
      headers = {
        "Authorization" => "Bearer tok",
        "Content-Type" => "application/json"
      }
      stub_request(:post, url)
        .with(body: JSON.generate(payload), headers: headers)
        .to_return(status: 200, body: JSON.generate("post" => draft_post))

      result = client.posts.create(idea_id: 42)

      expect(result).to eq(draft_post)
      expect(result["state"]).to eq("draft")
      expect(
        a_request(:post, url).with(body: JSON.generate(payload), headers: headers)
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:patch, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(
        a_request(:any, %r{/posts/[^/]+/(preview|publish|unpublish|status_preview|change_status)})
      ).not_to have_been_made
    end

    it "rejects duplicate ideas, validates attributes, enforces permissions and applies write retry rules" do
      url = "#{base}/posts"
      headers = {
        "Authorization" => "Bearer tok",
        "Content-Type" => "application/json"
      }
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      oauth = GistAPI::Client.new(access_token: "oauth-no-publish")
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      conflict = {
        "errors" => [
          {
            "code" => "not_valid", "field" => "post", "value" => nil,
            "message" => "Feedback changed or already exists"
          }
        ]
      }
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }]
      }
      readonly_error = {
        "errors" => [{ "code" => "action_forbidden", "message" => "This API key is read only" }]
      }
      forbidden = {
        "errors" => [{ "code" => "action_forbidden", "message" => "Feedback access denied" }]
      }
      unavailable = { "status" => "error", "errors" => "Unavailable" }
      attrs = { idea_id: 42 }
      stub_request(:post, url)
        .with(body: JSON.generate(attrs), headers: headers)
        .to_return(status: 409, body: JSON.generate(conflict))
      [{}, { idea_id: "03" }, { idea_id: 43, title: "New" }].each do |payload|
        stub_request(:post, url)
          .with(body: JSON.generate(payload), headers: headers)
          .to_return(status: 422, body: JSON.generate(invalid))
      end
      stub_request(:post, url)
        .with(
          body: JSON.generate(idea_id: 44),
          headers: { "Authorization" => "Bearer sk-gist-read-only", "Content-Type" => "application/json" }
        )
        .to_return(status: 403, body: JSON.generate(readonly_error))
      stub_request(:post, url)
        .with(
          body: JSON.generate(idea_id: 45),
          headers: { "Authorization" => "Bearer oauth-no-publish", "Content-Type" => "application/json" }
        )
        .to_return(status: 403, body: JSON.generate(forbidden))
      created_post = draft_post.merge("id" => 10, "idea_id" => 57)
      stub_request(:post, url)
        .with(body: JSON.generate(idea_id: 57), headers: headers)
        .to_return(status: 429, body: JSON.generate("message" => "Too many requests"))
        .then.to_return(status: 200, body: JSON.generate("post" => created_post))
      stub_request(:post, url)
        .with(body: JSON.generate(idea_id: 58), headers: headers)
        .to_return(status: 503, body: JSON.generate(unavailable))
      stub_request(:post, url)
        .with(body: JSON.generate(idea_id: 59), headers: headers)
        .to_raise(Net::ReadTimeout)

      expect(client.posts).to be_a(described_class)
      expect(client.posts).to be(client.posts)
      expect { client.posts.create("bad") }
        .to raise_error(ArgumentError, "attributes must be a Hash")
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made

      expect { retrying.posts.create(attrs) }.to raise_error(GistAPI::ApiError) do |error|
        expect(error.class).to eq(GistAPI::ApiError)
        expect(error.status).to eq(409)
        expect(error.code).to eq("not_valid")
        expect(error.message).to eq("Feedback changed or already exists")
        expect(error.errors).to eq(conflict["errors"])
        expect(error.full_message).not_to include("tok")
      end
      expect(attrs).to eq(idea_id: 42)
      [{}, { idea_id: "03" }, { idea_id: 43, title: "New" }].each do |payload|
        expect { retrying.posts.create(payload) }
          .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("invalid_record")
          expect(error.message).to eq("Invalid Feedback parameters")
        end
      end
      expect { readonly.posts.create(idea_id: 44) }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("This API key is read only")
        expect(error.full_message).not_to include("sk-gist-read-only")
      end
      expect { oauth.posts.create(idea_id: 45) }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("Feedback access denied")
        expect(error.full_message).not_to include("oauth-no-publish")
      end
      expect(retrying.posts.create(idea_id: 57)).to eq(created_post)
      expect { retrying.posts.create(idea_id: 58) }
        .to raise_error(GistAPI::ServerError) do |error|
        expect(error.status).to eq(503)
        expect(error.message).to eq("Unavailable")
      end
      expect { retrying.posts.create(idea_id: 59) }
        .to raise_error(GistAPI::ConnectionError) do |error|
        expect(error.cause).to be_a(Net::ReadTimeout)
      end
      [client, retrying, readonly, oauth].each do |instance|
        expect(instance.inspect).not_to include("tok", "sk-gist-read-only", "oauth-no-publish")
        expect(instance.posts.inspect).not_to include(
          "tok", "sk-gist-read-only", "oauth-no-publish"
        )
      end

      expect(
        a_request(:post, url).with(body: JSON.generate(attrs), headers: headers)
      ).to have_been_made.once
      [{}, { idea_id: "03" }, { idea_id: 43, title: "New" }].each do |payload|
        expect(
          a_request(:post, url).with(body: JSON.generate(payload), headers: headers)
        ).to have_been_made.once
      end
      expect(
        a_request(:post, url)
          .with(
            body: JSON.generate(idea_id: 44),
            headers: { "Authorization" => "Bearer sk-gist-read-only",
                       "Content-Type" => "application/json" }
          )
      ).to have_been_made.once
      expect(
        a_request(:post, url)
          .with(
            body: JSON.generate(idea_id: 45),
            headers: { "Authorization" => "Bearer oauth-no-publish",
                       "Content-Type" => "application/json" }
          )
      ).to have_been_made.once
      expect(
        a_request(:post, url).with(body: JSON.generate(idea_id: 57), headers: headers)
      ).to have_been_made.twice
      expect(
        a_request(:post, url).with(body: JSON.generate(idea_id: 58), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, url).with(body: JSON.generate(idea_id: 59), headers: headers)
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(10)
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:patch, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(
        a_request(:any, %r{/posts/[^/]+/(preview|publish|unpublish|status_preview|change_status)})
      ).not_to have_been_made
    end
  end

  describe "#update" do
    it "replaces the full versioned draft and unwraps the updated post envelope" do
      url = "#{base}/posts/7"
      payload = {
        "title" => "Export filtered reports",
        "body_html" => "<p>Download the selected rows.</p>",
        "board_id" => 3,
        "assignee_id" => 5,
        "version" => 2
      }
      headers = {
        "Authorization" => "Bearer tok",
        "Content-Type" => "application/json"
      }
      updated_post = draft_post.merge(
        "version" => 3,
        "draft" => {
          "title" => "Export filtered reports",
          "body_html" => "<p>Download the selected rows.</p>",
          "board_id" => 3,
          "assignee_id" => 5
        }
      )
      stub_request(:patch, url)
        .with(body: JSON.generate(payload), headers: headers)
        .to_return(status: 200, body: JSON.generate("post" => updated_post))

      result = client.posts.update(
        7,
        title: "Export filtered reports",
        body_html: "<p>Download the selected rows.</p>",
        board_id: 3,
        assignee_id: 5,
        version: 2
      )

      expect(result).to eq(updated_post)
      expect(result["version"]).to eq(3)
      expect(
        a_request(:patch, url).with(body: JSON.generate(payload), headers: headers)
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:post, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(
        a_request(:any, %r{/posts/[^/]+/(preview|publish|unpublish|status_preview|change_status)})
      ).not_to have_been_made
    end

    it "preserves explicit nulls, rejects partial or stale drafts and applies encoding, permissions and retries" do
      url = "#{base}/posts/7"
      encoded_url = "#{base}/posts/p%2F1%20%2B%40%2Ev1"
      headers = {
        "Authorization" => "Bearer tok",
        "Content-Type" => "application/json"
      }
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      oauth = GistAPI::Client.new(access_token: "oauth-no-publish")
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      attrs = {
        title: "Export filtered reports",
        body_html: "<p>Download the selected rows.</p>",
        board_id: nil,
        assignee_id: nil,
        version: 3
      }
      payload = {
        "title" => "Export filtered reports",
        "body_html" => "<p>Download the selected rows.</p>",
        "board_id" => nil,
        "assignee_id" => nil,
        "version" => 3
      }
      null_post = draft_post.merge(
        "version" => 4,
        "draft" => {
          "title" => "Export filtered reports",
          "body_html" => "<p>Download the selected rows.</p>",
          "board_id" => nil,
          "assignee_id" => nil
        }
      )
      conflict = {
        "errors" => [
          {
            "code" => "not_valid", "field" => "post", "value" => nil,
            "message" => "Feedback changed or already exists"
          }
        ]
      }
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }]
      }
      readonly_error = {
        "errors" => [{ "code" => "action_forbidden", "message" => "This API key is read only" }]
      }
      forbidden = {
        "errors" => [{ "code" => "action_forbidden", "message" => "Feedback access denied" }]
      }
      missing = {
        "errors" => [
          { "code" => "not_found", "field" => nil, "value" => nil, "message" => "Couldn't find Post" }
        ]
      }
      unavailable = { "status" => "error", "errors" => "Unavailable" }
      bad_version = payload.merge("version" => "3")
      with_extra = payload.merge("extra" => true)
      stale_payload = payload.merge("version" => 1)
      permission_payload = payload.merge("version" => 5)
      stub_request(:patch, url)
        .with(body: JSON.generate(payload), headers: headers)
        .to_return(status: 200, body: JSON.generate("post" => null_post))
      stub_request(:patch, encoded_url)
        .with(body: JSON.generate(payload), headers: headers)
        .to_return(status: 422, body: JSON.generate(invalid))
      stub_request(:patch, url)
        .with(body: '{"title":"Only title"}', headers: headers)
        .to_return(status: 422, body: JSON.generate(invalid))
      stub_request(:patch, url)
        .with(body: JSON.generate(bad_version), headers: headers)
        .to_return(status: 422, body: JSON.generate(invalid))
      stub_request(:patch, url)
        .with(body: JSON.generate(with_extra), headers: headers)
        .to_return(status: 422, body: JSON.generate(invalid))
      stub_request(:patch, url)
        .with(body: JSON.generate(stale_payload), headers: headers)
        .to_return(status: 409, body: JSON.generate(conflict))
      stub_request(:patch, url)
        .with(
          body: JSON.generate(permission_payload),
          headers: { "Authorization" => "Bearer sk-gist-read-only",
                     "Content-Type" => "application/json" }
        )
        .to_return(status: 403, body: JSON.generate(readonly_error))
      stub_request(:patch, url)
        .with(
          body: JSON.generate(permission_payload),
          headers: { "Authorization" => "Bearer oauth-no-publish",
                     "Content-Type" => "application/json" }
        )
        .to_return(status: 403, body: JSON.generate(forbidden))
      stub_request(:patch, "#{base}/posts/99")
        .with(body: JSON.generate(stale_payload), headers: headers)
        .to_return(status: 404, body: JSON.generate(missing))
      retried_post = null_post.merge("id" => 8)
      stub_request(:patch, "#{base}/posts/8")
        .with(body: JSON.generate(payload), headers: headers)
        .to_return(status: 429, body: JSON.generate("message" => "Too many requests"))
        .then.to_return(status: 200, body: JSON.generate("post" => retried_post))
      stub_request(:patch, "#{base}/posts/9")
        .with(body: JSON.generate(payload), headers: headers)
        .to_return(status: 503, body: JSON.generate(unavailable))
      stub_request(:patch, "#{base}/posts/10")
        .with(body: JSON.generate(payload), headers: headers)
        .to_raise(Net::ReadTimeout)

      expect(client.posts).to be_a(described_class)
      expect(client.posts).to be(client.posts)
      [nil, "", " ", ".", ".."].each do |invalid_id|
        message = [nil, "", " "].include?(invalid_id) ? "id is required" : "id is invalid"
        expect { client.posts.update(invalid_id, attrs) }.to raise_error(ArgumentError, message)
      end
      expect { client.posts.update(7, "bad") }
        .to raise_error(ArgumentError, "attributes must be a Hash")
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made

      result = client.posts.update(7, attrs)

      expect(result).to eq(null_post)
      expect(result["version"]).to eq(4)
      expect(result["draft"]["board_id"]).to be_nil
      expect(result["draft"]["assignee_id"]).to be_nil
      expect(attrs).to eq(
        title: "Export filtered reports",
        body_html: "<p>Download the selected rows.</p>",
        board_id: nil,
        assignee_id: nil,
        version: 3
      )
      expect(
        a_request(:patch, url).with(
          body: '{"title":"Export filtered reports","body_html":"<p>Download the selected rows.</p>",' \
                '"board_id":null,"assignee_id":null,"version":3}',
          headers: headers
        )
      ).to have_been_made.once
      expect { client.posts.update("p/1 +@.v1", attrs) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      expect { client.posts.update(7, title: "Only title") }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      expect { client.posts.update(7, attrs.merge(version: "3")) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      expect { client.posts.update(7, attrs.merge(extra: true)) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      expect { retrying.posts.update(7, attrs.merge(version: 1)) }
        .to raise_error(GistAPI::ApiError) do |error|
        expect(error.class).to eq(GistAPI::ApiError)
        expect(error.status).to eq(409)
        expect(error.code).to eq("not_valid")
        expect(error.message).to eq("Feedback changed or already exists")
        expect(error.errors).to eq(conflict["errors"])
        expect(error.full_message).not_to include("tok")
      end
      expect { readonly.posts.update(7, attrs.merge(version: 5)) }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("This API key is read only")
        expect(error.full_message).not_to include("sk-gist-read-only")
      end
      expect { oauth.posts.update(7, attrs.merge(version: 5)) }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("Feedback access denied")
        expect(error.full_message).not_to include("oauth-no-publish")
      end
      expect { client.posts.update(99, attrs.merge(version: 1)) }
        .to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Post")
        expect(error.full_message).not_to include("tok")
      end
      expect(retrying.posts.update(8, attrs)).to eq(retried_post)
      expect { retrying.posts.update(9, attrs) }
        .to raise_error(GistAPI::ServerError) do |error|
        expect(error.status).to eq(503)
        expect(error.message).to eq("Unavailable")
      end
      expect { retrying.posts.update(10, attrs) }
        .to raise_error(GistAPI::ConnectionError) do |error|
        expect(error.cause).to be_a(Net::ReadTimeout)
      end
      [client, retrying, readonly, oauth].each do |instance|
        expect(instance.inspect).not_to include("tok", "sk-gist-read-only", "oauth-no-publish")
        expect(instance.posts.inspect).not_to include(
          "tok", "sk-gist-read-only", "oauth-no-publish"
        )
      end

      expect(a_request(:patch, url)).to have_been_made.times(7)
      expect(
        a_request(:patch, url).with(body: JSON.generate(payload), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:patch, encoded_url).with(body: JSON.generate(payload), headers: headers)
      ).to have_been_made.once
      expect(a_request(:patch, url).with(body: '{"title":"Only title"}', headers: headers))
        .to have_been_made.once
      expect(
        a_request(:patch, url).with(body: JSON.generate(bad_version), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:patch, url).with(body: JSON.generate(with_extra), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:patch, url).with(body: JSON.generate(stale_payload), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:patch, url)
          .with(
            body: JSON.generate(permission_payload),
            headers: { "Authorization" => "Bearer sk-gist-read-only",
                       "Content-Type" => "application/json" }
          )
      ).to have_been_made.once
      expect(
        a_request(:patch, url)
          .with(
            body: JSON.generate(permission_payload),
            headers: { "Authorization" => "Bearer oauth-no-publish",
                       "Content-Type" => "application/json" }
          )
      ).to have_been_made.once
      expect(
        a_request(:patch, "#{base}/posts/99")
          .with(body: JSON.generate(stale_payload), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:patch, "#{base}/posts/8")
          .with(body: JSON.generate(payload), headers: headers)
      ).to have_been_made.twice
      expect(
        a_request(:patch, "#{base}/posts/9")
          .with(body: JSON.generate(payload), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:patch, "#{base}/posts/10")
          .with(body: JSON.generate(payload), headers: headers)
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(13)
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:post, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(
        a_request(:any, %r{/posts/[^/]+/(preview|publish|unpublish|status_preview|change_status)})
      ).not_to have_been_made
    end
  end

  describe "#preview" do
    it "previews the versioned status and unwraps the review without publishing" do
      url = "#{base}/posts/7/preview"
      attrs = { version: 2, status: "planned" }
      payload = { "version" => 2, "status" => "planned" }
      headers = {
        "Authorization" => "Bearer tok",
        "Content-Type" => "application/json"
      }
      stub_request(:post, url)
        .with(body: JSON.generate(payload), headers: headers)
        .to_return(
          status: 200,
          body: JSON.generate("preview" => post_preview, "extra" => "ignored")
        )

      result = client.posts.preview(7, attrs)

      expect(result).to eq(post_preview)
      expect(result["review"]).to eq("post-review-token-7")
      expect(result["post"]).to eq(draft_post)
      expect(result["status"]).to eq("planned")
      expect(result["idea_status"]).to eq("open")
      expect(attrs).to eq(version: 2, status: "planned")
      expect(
        a_request(:post, url).with(body: JSON.generate(payload), headers: headers)
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:patch, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(
        a_request(:any, %r{/posts/[^/]+/(publish|unpublish|status_preview|change_status)})
      ).not_to have_been_made
    end

    it "validates preview inputs, encodes path ids, enforces permissions and applies write retry rules" do
      url = "#{base}/posts/7/preview"
      encoded_url = "#{base}/posts/p%2F1%20%2B%40%2Ev1/preview"
      headers = {
        "Authorization" => "Bearer tok",
        "Content-Type" => "application/json"
      }
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      oauth = GistAPI::Client.new(access_token: "oauth-no-publish")
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      preview_body = { "version" => 2, "status" => "planned" }
      invalid_bodies = [
        { "status" => "planned" },
        { "version" => "2", "status" => "planned" },
        { "version" => 2, "status" => "planned", "review" => "post-review-token-7" },
        { "version" => 2, "status" => "blocked" }
      ]
      stale_body = { "version" => 1, "status" => "planned" }
      conflict = {
        "errors" => [
          {
            "code" => "not_valid", "field" => "post", "value" => nil,
            "message" => "Feedback changed or already exists"
          }
        ]
      }
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }]
      }
      readonly_error = {
        "errors" => [{ "code" => "action_forbidden", "message" => "This API key is read only" }]
      }
      forbidden = {
        "errors" => [{ "code" => "action_forbidden", "message" => "Feedback access denied" }]
      }
      missing = {
        "errors" => [
          { "code" => "not_found", "field" => nil, "value" => nil, "message" => "Couldn't find Post" }
        ]
      }
      unavailable = { "status" => "error", "errors" => "Unavailable" }
      stub_request(:post, encoded_url)
        .with(body: JSON.generate(preview_body), headers: headers)
        .to_return(status: 422, body: JSON.generate(invalid))
      invalid_bodies.each do |payload|
        stub_request(:post, url)
          .with(body: JSON.generate(payload), headers: headers)
          .to_return(status: 422, body: JSON.generate(invalid))
      end
      stub_request(:post, url)
        .with(body: JSON.generate(stale_body), headers: headers)
        .to_return(status: 409, body: JSON.generate(conflict))
      stub_request(:post, "#{base}/posts/99/preview")
        .with(body: JSON.generate(preview_body), headers: headers)
        .to_return(status: 404, body: JSON.generate(missing))
      permission_body = { "version" => 5, "status" => "planned" }
      stub_request(:post, url)
        .with(
          body: JSON.generate(permission_body),
          headers: { "Authorization" => "Bearer sk-gist-read-only",
                     "Content-Type" => "application/json" }
        )
        .to_return(status: 403, body: JSON.generate(readonly_error))
      stub_request(:post, url)
        .with(
          body: JSON.generate(permission_body),
          headers: { "Authorization" => "Bearer oauth-no-publish",
                     "Content-Type" => "application/json" }
        )
        .to_return(status: 403, body: JSON.generate(forbidden))
      retry_body = { "version" => 6, "status" => "planned" }
      stub_request(:post, url)
        .with(body: JSON.generate(retry_body), headers: headers)
        .to_return(status: 429, body: JSON.generate("message" => "Too many requests"))
        .then.to_return(status: 200, body: JSON.generate("preview" => post_preview))
      fail_body = { "version" => 7, "status" => "planned" }
      stub_request(:post, url)
        .with(body: JSON.generate(fail_body), headers: headers)
        .to_return(status: 503, body: JSON.generate(unavailable))
      timeout_body = { "version" => 8, "status" => "planned" }
      stub_request(:post, url)
        .with(body: JSON.generate(timeout_body), headers: headers)
        .to_raise(Net::ReadTimeout)

      expect(client.posts).to be_a(described_class)
      expect(client.posts).to be(client.posts)
      [nil, "", " ", ".", ".."].each do |invalid_id|
        message = [nil, "", " "].include?(invalid_id) ? "id is required" : "id is invalid"
        expect { client.posts.preview(invalid_id, version: 2, status: "planned") }
          .to raise_error(ArgumentError, message)
      end
      expect { client.posts.preview(7, "bad") }
        .to raise_error(ArgumentError, "attributes must be a Hash")
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made

      expect { client.posts.preview("p/1 +@.v1", version: 2, status: "planned") }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      invalid_bodies.each do |payload|
        expect { client.posts.preview(7, payload) }
          .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("invalid_record")
          expect(error.message).to eq("Invalid Feedback parameters")
        end
      end
      expect { retrying.posts.preview(7, version: 1, status: "planned") }
        .to raise_error(GistAPI::ApiError) do |error|
        expect(error.class).to eq(GistAPI::ApiError)
        expect(error.status).to eq(409)
        expect(error.code).to eq("not_valid")
        expect(error.message).to eq("Feedback changed or already exists")
        expect(error.errors).to eq(conflict["errors"])
        expect(error.full_message).not_to include("tok")
      end
      expect { client.posts.preview(99, version: 2, status: "planned") }
        .to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Post")
      end
      expect { readonly.posts.preview(7, version: 5, status: "planned") }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("This API key is read only")
        expect(error.full_message).not_to include("sk-gist-read-only")
      end
      expect { oauth.posts.preview(7, version: 5, status: "planned") }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("Feedback access denied")
        expect(error.full_message).not_to include("oauth-no-publish")
      end
      expect(retrying.posts.preview(7, version: 6, status: "planned")).to eq(post_preview)
      expect { retrying.posts.preview(7, version: 7, status: "planned") }
        .to raise_error(GistAPI::ServerError) do |error|
        expect(error.status).to eq(503)
        expect(error.message).to eq("Unavailable")
      end
      expect { retrying.posts.preview(7, version: 8, status: "planned") }
        .to raise_error(GistAPI::ConnectionError) do |error|
        expect(error.cause).to be_a(Net::ReadTimeout)
      end
      [client, retrying, readonly, oauth].each do |instance|
        expect(instance.inspect).not_to include("tok", "sk-gist-read-only", "oauth-no-publish")
        expect(instance.posts.inspect).not_to include(
          "tok", "sk-gist-read-only", "oauth-no-publish"
        )
      end

      expect(
        a_request(:post, encoded_url).with(body: JSON.generate(preview_body), headers: headers)
      ).to have_been_made.once
      invalid_bodies.each do |payload|
        expect(
          a_request(:post, url).with(body: JSON.generate(payload), headers: headers)
        ).to have_been_made.once
      end
      expect(
        a_request(:post, url).with(body: JSON.generate(stale_body), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, "#{base}/posts/99/preview")
          .with(body: JSON.generate(preview_body), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, url)
          .with(
            body: JSON.generate(permission_body),
            headers: { "Authorization" => "Bearer sk-gist-read-only",
                       "Content-Type" => "application/json" }
          )
      ).to have_been_made.once
      expect(
        a_request(:post, url)
          .with(
            body: JSON.generate(permission_body),
            headers: { "Authorization" => "Bearer oauth-no-publish",
                       "Content-Type" => "application/json" }
          )
      ).to have_been_made.once
      expect(
        a_request(:post, url).with(body: JSON.generate(retry_body), headers: headers)
      ).to have_been_made.twice
      expect(
        a_request(:post, url).with(body: JSON.generate(fail_body), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, url).with(body: JSON.generate(timeout_body), headers: headers)
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(13)
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:patch, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(
        a_request(:any, %r{/posts/[^/]+/(publish|unpublish|status_preview|change_status)})
      ).not_to have_been_made
    end
  end

  describe "#publish" do
    it "publishes the reviewed version and unwraps the published post envelope" do
      url = "#{base}/posts/7/publish"
      attrs = { version: 2, status: "planned", review: "post-review-token-7" }
      payload = { "version" => 2, "status" => "planned", "review" => "post-review-token-7" }
      headers = {
        "Authorization" => "Bearer tok",
        "Content-Type" => "application/json"
      }
      stub_request(:post, url)
        .with(body: JSON.generate(payload), headers: headers)
        .to_return(
          status: 200,
          body: JSON.generate("post" => published_post, "extra" => "ignored")
        )

      result = client.posts.publish(7, attrs)

      expect(result).to eq(published_post)
      expect(result["state"]).to eq("published")
      expect(result["version"]).to eq(3)
      expect(result["status"]).to eq("planned")
      expect(result["live"]).to eq(draft_post["draft"])
      expect(attrs).to eq(version: 2, status: "planned", review: "post-review-token-7")
      expect(
        a_request(:post, url).with(body: JSON.generate(payload), headers: headers)
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:patch, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(
        a_request(:any, %r{/posts/[^/]+/(preview|unpublish|status_preview|change_status)})
      ).not_to have_been_made
    end

    it "rejects stale or mismatched reviews and versions, validates inputs, enforces permissions " \
       "and applies write retry rules" do
      url = "#{base}/posts/7/publish"
      encoded_url = "#{base}/posts/p%2F1%20%2B%40%2Ev1/publish"
      headers = {
        "Authorization" => "Bearer tok",
        "Content-Type" => "application/json"
      }
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      oauth = GistAPI::Client.new(access_token: "oauth-no-publish")
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      publish_body = { "version" => 2, "status" => "planned", "review" => "post-review-token-7" }
      invalid_bodies = [
        { "version" => 2, "status" => "planned" },
        { "version" => 2, "status" => "planned", "review" => "   " },
        { "version" => 2, "status" => "planned", "review" => "post-review-token-7",
          "extra" => true },
        { "version" => "2", "status" => "planned", "review" => "post-review-token-7" },
        { "version" => 2, "status" => "blocked", "review" => "post-review-token-7" }
      ]
      stale_review_body = { "version" => 2, "status" => "planned", "review" => "stale-review" }
      stale_version_body = { "version" => 1, "status" => "planned",
                             "review" => "post-review-token-7" }
      mismatch_body = { "version" => 2, "status" => "in_progress",
                        "review" => "post-review-token-7" }
      conflict = {
        "errors" => [
          {
            "code" => "not_valid", "field" => "post", "value" => nil,
            "message" => "Feedback changed or already exists"
          }
        ]
      }
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }]
      }
      readonly_error = {
        "errors" => [{ "code" => "action_forbidden", "message" => "This API key is read only" }]
      }
      forbidden = {
        "errors" => [{ "code" => "action_forbidden", "message" => "Feedback access denied" }]
      }
      missing = {
        "errors" => [
          { "code" => "not_found", "field" => nil, "value" => nil, "message" => "Couldn't find Post" }
        ]
      }
      unavailable = { "status" => "error", "errors" => "Unavailable" }
      stub_request(:post, encoded_url)
        .with(body: JSON.generate(publish_body), headers: headers)
        .to_return(status: 422, body: JSON.generate(invalid))
      invalid_bodies.each do |payload|
        stub_request(:post, url)
          .with(body: JSON.generate(payload), headers: headers)
          .to_return(status: 422, body: JSON.generate(invalid))
      end
      [stale_review_body, stale_version_body, mismatch_body].each do |payload|
        stub_request(:post, url)
          .with(body: JSON.generate(payload), headers: headers)
          .to_return(status: 409, body: JSON.generate(conflict))
      end
      stub_request(:post, "#{base}/posts/99/publish")
        .with(body: JSON.generate(publish_body), headers: headers)
        .to_return(status: 404, body: JSON.generate(missing))
      permission_body = { "version" => 5, "status" => "planned",
                          "review" => "post-review-token-7" }
      stub_request(:post, url)
        .with(
          body: JSON.generate(permission_body),
          headers: { "Authorization" => "Bearer sk-gist-read-only",
                     "Content-Type" => "application/json" }
        )
        .to_return(status: 403, body: JSON.generate(readonly_error))
      stub_request(:post, url)
        .with(
          body: JSON.generate(permission_body),
          headers: { "Authorization" => "Bearer oauth-no-publish",
                     "Content-Type" => "application/json" }
        )
        .to_return(status: 403, body: JSON.generate(forbidden))
      retry_body = { "version" => 6, "status" => "planned", "review" => "post-review-token-7" }
      stub_request(:post, url)
        .with(body: JSON.generate(retry_body), headers: headers)
        .to_return(status: 429, body: JSON.generate("message" => "Too many requests"))
        .then.to_return(status: 200, body: JSON.generate("post" => published_post))
      fail_body = { "version" => 7, "status" => "planned", "review" => "post-review-token-7" }
      stub_request(:post, url)
        .with(body: JSON.generate(fail_body), headers: headers)
        .to_return(status: 503, body: JSON.generate(unavailable))
      timeout_body = { "version" => 8, "status" => "planned", "review" => "post-review-token-7" }
      stub_request(:post, url)
        .with(body: JSON.generate(timeout_body), headers: headers)
        .to_raise(Net::ReadTimeout)

      expect(client.posts).to be_a(described_class)
      expect(client.posts).to be(client.posts)
      [nil, "", " ", ".", ".."].each do |invalid_id|
        message = [nil, "", " "].include?(invalid_id) ? "id is required" : "id is invalid"
        expect do
          client.posts.publish(invalid_id, version: 2, status: "planned", review: "post-review-token-7")
        end.to raise_error(ArgumentError, message)
      end
      expect { client.posts.publish(7, "bad") }
        .to raise_error(ArgumentError, "attributes must be a Hash")
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made

      attrs = { version: 2, status: "planned", review: "post-review-token-7" }
      expect { client.posts.publish("p/1 +@.v1", attrs) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      invalid_bodies.each do |payload|
        expect { client.posts.publish(7, payload) }
          .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("invalid_record")
          expect(error.message).to eq("Invalid Feedback parameters")
        end
      end
      [
        -> { retrying.posts.publish(7, version: 2, status: "planned", review: "stale-review") },
        -> { retrying.posts.publish(7, version: 1, status: "planned", review: "post-review-token-7") },
        -> { retrying.posts.publish(7, version: 2, status: "in_progress", review: "post-review-token-7") }
      ].each do |call|
        expect(&call).to raise_error(GistAPI::ApiError) do |error|
          expect(error.class).to eq(GistAPI::ApiError)
          expect(error.status).to eq(409)
          expect(error.code).to eq("not_valid")
          expect(error.message).to eq("Feedback changed or already exists")
          expect(error.errors).to eq(conflict["errors"])
          expect(error.full_message).not_to include("tok")
        end
      end
      expect { client.posts.publish(99, version: 2, status: "planned", review: "post-review-token-7") }
        .to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Post")
      end
      expect { readonly.posts.publish(7, version: 5, status: "planned", review: "post-review-token-7") }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("This API key is read only")
        expect(error.full_message).not_to include("sk-gist-read-only")
      end
      expect { oauth.posts.publish(7, version: 5, status: "planned", review: "post-review-token-7") }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("Feedback access denied")
        expect(error.full_message).not_to include("oauth-no-publish")
      end
      expect(retrying.posts.publish(7, version: 6, status: "planned", review: "post-review-token-7"))
        .to eq(published_post)
      expect { retrying.posts.publish(7, version: 7, status: "planned", review: "post-review-token-7") }
        .to raise_error(GistAPI::ServerError) do |error|
        expect(error.status).to eq(503)
        expect(error.message).to eq("Unavailable")
      end
      expect { retrying.posts.publish(7, version: 8, status: "planned", review: "post-review-token-7") }
        .to raise_error(GistAPI::ConnectionError) do |error|
        expect(error.cause).to be_a(Net::ReadTimeout)
      end
      [client, retrying, readonly, oauth].each do |instance|
        expect(instance.inspect).not_to include("tok", "sk-gist-read-only", "oauth-no-publish")
        expect(instance.posts.inspect).not_to include(
          "tok", "sk-gist-read-only", "oauth-no-publish"
        )
      end

      expect(
        a_request(:post, encoded_url).with(body: JSON.generate(publish_body), headers: headers)
      ).to have_been_made.once
      invalid_bodies.each do |payload|
        expect(
          a_request(:post, url).with(body: JSON.generate(payload), headers: headers)
        ).to have_been_made.once
      end
      [stale_review_body, stale_version_body, mismatch_body].each do |payload|
        expect(
          a_request(:post, url).with(body: JSON.generate(payload), headers: headers)
        ).to have_been_made.once
      end
      expect(
        a_request(:post, "#{base}/posts/99/publish")
          .with(body: JSON.generate(publish_body), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, url)
          .with(
            body: JSON.generate(permission_body),
            headers: { "Authorization" => "Bearer sk-gist-read-only",
                       "Content-Type" => "application/json" }
          )
      ).to have_been_made.once
      expect(
        a_request(:post, url)
          .with(
            body: JSON.generate(permission_body),
            headers: { "Authorization" => "Bearer oauth-no-publish",
                       "Content-Type" => "application/json" }
          )
      ).to have_been_made.once
      expect(
        a_request(:post, url).with(body: JSON.generate(retry_body), headers: headers)
      ).to have_been_made.twice
      expect(
        a_request(:post, url).with(body: JSON.generate(fail_body), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, url).with(body: JSON.generate(timeout_body), headers: headers)
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(16)
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:patch, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(
        a_request(:any, %r{/posts/[^/]+/(preview|unpublish|status_preview|change_status)})
      ).not_to have_been_made
    end
  end

  describe "#unpublish" do
    it "unpublishes the expected version and unwraps the unpublished post envelope" do
      url = "#{base}/posts/8/unpublish"
      attrs = { version: 4 }
      payload = { "version" => 4 }
      headers = {
        "Authorization" => "Bearer tok",
        "Content-Type" => "application/json"
      }
      stub_request(:post, url)
        .with(body: JSON.generate(payload), headers: headers)
        .to_return(
          status: 200,
          body: JSON.generate("post" => unpublished_post, "extra" => "ignored")
        )

      result = client.posts.unpublish(8, attrs)

      expect(result).to eq(unpublished_post)
      expect(result["state"]).to eq("unpublished")
      expect(result["version"]).to eq(5)
      expect(result["status"]).to eq("in_progress")
      expect(result["draft"]).to eq(live_post["draft"])
      expect(result["live"]).to eq(live_post["live"])
      expect(attrs).to eq(version: 4)
      expect(
        a_request(:post, url).with(body: JSON.generate(payload), headers: headers)
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:patch, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(
        a_request(:any, %r{/posts/[^/]+/(preview|publish|status_preview|change_status)})
      ).not_to have_been_made
    end

    it "sends only version, validates inputs, enforces permissions and never retries an uncertain unpublish" do
      url = "#{base}/posts/8/unpublish"
      encoded_url = "#{base}/posts/p%2F1%20%2B%40%2Ev1/unpublish"
      headers = {
        "Authorization" => "Bearer tok",
        "Content-Type" => "application/json"
      }
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      oauth = GistAPI::Client.new(access_token: "oauth-no-publish")
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      unpublish_body = { "version" => 4 }
      invalid_bodies = [
        {},
        { "version" => "4" },
        { "version" => 4, "status" => "planned" },
        { "version" => 4, "review" => "post-review-token-7" }
      ]
      stale_body = { "version" => 3 }
      draft_body = { "version" => 2 }
      conflict = {
        "errors" => [
          {
            "code" => "not_valid", "field" => "post", "value" => nil,
            "message" => "Feedback changed or already exists"
          }
        ]
      }
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }]
      }
      readonly_error = {
        "errors" => [{ "code" => "action_forbidden", "message" => "This API key is read only" }]
      }
      forbidden = {
        "errors" => [{ "code" => "action_forbidden", "message" => "Feedback access denied" }]
      }
      missing = {
        "errors" => [
          { "code" => "not_found", "field" => nil, "value" => nil, "message" => "Couldn't find Post" }
        ]
      }
      unavailable = { "status" => "error", "errors" => "Unavailable" }
      stub_request(:post, encoded_url)
        .with(body: JSON.generate(unpublish_body), headers: headers)
        .to_return(status: 422, body: JSON.generate(invalid))
      invalid_bodies.each do |payload|
        stub_request(:post, url)
          .with(body: JSON.generate(payload), headers: headers)
          .to_return(status: 422, body: JSON.generate(invalid))
      end
      stub_request(:post, url)
        .with(body: JSON.generate(stale_body), headers: headers)
        .to_return(status: 409, body: JSON.generate(conflict))
      stub_request(:post, "#{base}/posts/7/unpublish")
        .with(body: JSON.generate(draft_body), headers: headers)
        .to_return(status: 409, body: JSON.generate(conflict))
      stub_request(:post, "#{base}/posts/99/unpublish")
        .with(body: JSON.generate(unpublish_body), headers: headers)
        .to_return(status: 404, body: JSON.generate(missing))
      permission_body = { "version" => 5 }
      stub_request(:post, url)
        .with(
          body: JSON.generate(permission_body),
          headers: { "Authorization" => "Bearer sk-gist-read-only",
                     "Content-Type" => "application/json" }
        )
        .to_return(status: 403, body: JSON.generate(readonly_error))
      stub_request(:post, url)
        .with(
          body: JSON.generate(permission_body),
          headers: { "Authorization" => "Bearer oauth-no-publish",
                     "Content-Type" => "application/json" }
        )
        .to_return(status: 403, body: JSON.generate(forbidden))
      retry_body = { "version" => 6 }
      stub_request(:post, url)
        .with(body: JSON.generate(retry_body), headers: headers)
        .to_return(status: 429, body: JSON.generate("message" => "Too many requests"))
        .then.to_return(status: 200, body: JSON.generate("post" => unpublished_post))
      fail_body = { "version" => 7 }
      stub_request(:post, url)
        .with(body: JSON.generate(fail_body), headers: headers)
        .to_return(status: 503, body: JSON.generate(unavailable))
      timeout_body = { "version" => 8 }
      stub_request(:post, url)
        .with(body: JSON.generate(timeout_body), headers: headers)
        .to_raise(Net::ReadTimeout)

      expect(client.posts).to be_a(described_class)
      expect(client.posts).to be(client.posts)
      [nil, "", " ", ".", ".."].each do |invalid_id|
        message = [nil, "", " "].include?(invalid_id) ? "id is required" : "id is invalid"
        expect { client.posts.unpublish(invalid_id, version: 4) }
          .to raise_error(ArgumentError, message)
      end
      expect { client.posts.unpublish(8, "bad") }
        .to raise_error(ArgumentError, "attributes must be a Hash")
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made

      expect { client.posts.unpublish("p/1 +@.v1", version: 4) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      invalid_bodies.each do |payload|
        expect { client.posts.unpublish(8, payload) }
          .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("invalid_record")
          expect(error.message).to eq("Invalid Feedback parameters")
        end
      end
      expect { retrying.posts.unpublish(8, version: 3) }
        .to raise_error(GistAPI::ApiError) do |error|
        expect(error.class).to eq(GistAPI::ApiError)
        expect(error.status).to eq(409)
        expect(error.code).to eq("not_valid")
        expect(error.message).to eq("Feedback changed or already exists")
        expect(error.errors).to eq(conflict["errors"])
        expect(error.full_message).not_to include("tok")
      end
      expect { client.posts.unpublish(7, version: 2) }
        .to raise_error(GistAPI::ApiError) do |error|
        expect(error.class).to eq(GistAPI::ApiError)
        expect(error.status).to eq(409)
        expect(error.code).to eq("not_valid")
        expect(error.message).to eq("Feedback changed or already exists")
      end
      expect { client.posts.unpublish(99, version: 4) }
        .to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Post")
      end
      expect { readonly.posts.unpublish(8, version: 5) }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("This API key is read only")
        expect(error.full_message).not_to include("sk-gist-read-only")
      end
      expect { oauth.posts.unpublish(8, version: 5) }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("Feedback access denied")
        expect(error.full_message).not_to include("oauth-no-publish")
      end
      expect(retrying.posts.unpublish(8, version: 6)).to eq(unpublished_post)
      expect { retrying.posts.unpublish(8, version: 7) }
        .to raise_error(GistAPI::ServerError) do |error|
        expect(error.status).to eq(503)
        expect(error.message).to eq("Unavailable")
      end
      expect { retrying.posts.unpublish(8, version: 8) }
        .to raise_error(GistAPI::ConnectionError) do |error|
        expect(error.cause).to be_a(Net::ReadTimeout)
      end
      [client, retrying, readonly, oauth].each do |instance|
        expect(instance.inspect).not_to include("tok", "sk-gist-read-only", "oauth-no-publish")
        expect(instance.posts.inspect).not_to include(
          "tok", "sk-gist-read-only", "oauth-no-publish"
        )
      end

      expect(
        a_request(:post, encoded_url)
          .with(body: JSON.generate(unpublish_body), headers: headers)
      ).to have_been_made.once
      invalid_bodies.each do |payload|
        expect(
          a_request(:post, url).with(body: JSON.generate(payload), headers: headers)
        ).to have_been_made.once
      end
      expect(
        a_request(:post, url).with(body: JSON.generate(stale_body), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, "#{base}/posts/7/unpublish")
          .with(body: JSON.generate(draft_body), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, "#{base}/posts/99/unpublish")
          .with(body: JSON.generate(unpublish_body), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, url)
          .with(
            body: JSON.generate(permission_body),
            headers: { "Authorization" => "Bearer sk-gist-read-only",
                       "Content-Type" => "application/json" }
          )
      ).to have_been_made.once
      expect(
        a_request(:post, url)
          .with(
            body: JSON.generate(permission_body),
            headers: { "Authorization" => "Bearer oauth-no-publish",
                       "Content-Type" => "application/json" }
          )
      ).to have_been_made.once
      expect(
        a_request(:post, url).with(body: JSON.generate(retry_body), headers: headers)
      ).to have_been_made.twice
      expect(
        a_request(:post, url).with(body: JSON.generate(fail_body), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, url).with(body: JSON.generate(timeout_body), headers: headers)
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(14)
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:patch, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(
        a_request(:any, %r{/posts/[^/]+/(preview|publish|status_preview|change_status)})
      ).not_to have_been_made
    end
  end

  describe "#status_preview" do
    it "previews a status change with explicit false update_both and unwraps the preview" do
      url = "#{base}/posts/8/status_preview"
      attrs = { version: 4, status: "planned", update_both: false }
      payload = { "version" => 4, "status" => "planned", "update_both" => false }
      headers = {
        "Authorization" => "Bearer tok",
        "Content-Type" => "application/json"
      }
      stub_request(:post, url)
        .with(body: JSON.generate(payload), headers: headers)
        .to_return(
          status: 200,
          body: JSON.generate("preview" => status_preview, "extra" => "ignored")
        )

      result = client.posts.status_preview(8, attrs)

      expect(result).to eq(status_preview)
      expect(result["review"]).to eq("status-review-token-8")
      expect(result["next_post"]).to eq("planned")
      expect(result["state"]).to eq("published")
      expect(result["can_update_both"]).to be(true)
      expect(attrs).to eq(version: 4, status: "planned", update_both: false)
      expect(
        a_request(:post, url).with(body: JSON.generate(payload), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, url).with do |request|
          request.body == JSON.generate(payload) &&
            JSON.parse(request.body)["update_both"].equal?(false)
        end
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:patch, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(
        a_request(:any, %r{/posts/[^/]+/(preview|publish|unpublish|change_status)})
      ).not_to have_been_made
    end

    it "requires version and status, preserves update_both rules, enforces permissions and applies write retry rules" do
      url = "#{base}/posts/8/status_preview"
      encoded_url = "#{base}/posts/p%2F1%20%2B%40%2Ev1/status_preview"
      headers = {
        "Authorization" => "Bearer tok",
        "Content-Type" => "application/json"
      }
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      oauth = GistAPI::Client.new(access_token: "oauth-no-publish")
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      status_body = { "version" => 4, "status" => "planned", "update_both" => false }
      invalid_bodies = [
        { "status" => "planned", "update_both" => false },
        { "version" => 0, "status" => "planned", "update_both" => false },
        { "version" => 4, "status" => "planned", "update_both" => "no" },
        { "version" => 4, "status" => "planned", "update_both" => false,
          "review" => "status-review-token-8" },
        { "version" => 4, "status" => "blocked", "update_both" => false }
      ]
      stale_body = { "version" => 3, "status" => "planned", "update_both" => false }
      draft_body = { "version" => 2, "status" => "planned", "update_both" => false }
      both_body = { "version" => 4, "status" => "planned", "update_both" => true }
      conflict = {
        "errors" => [
          {
            "code" => "not_valid", "field" => "post", "value" => nil,
            "message" => "Feedback changed or already exists"
          }
        ]
      }
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }]
      }
      readonly_error = {
        "errors" => [{ "code" => "action_forbidden", "message" => "This API key is read only" }]
      }
      forbidden = {
        "errors" => [{ "code" => "action_forbidden", "message" => "Feedback access denied" }]
      }
      missing = {
        "errors" => [
          { "code" => "not_found", "field" => nil, "value" => nil, "message" => "Couldn't find Post" }
        ]
      }
      unavailable = { "status" => "error", "errors" => "Unavailable" }
      stub_request(:post, encoded_url)
        .with(body: JSON.generate(status_body), headers: headers)
        .to_return(status: 422, body: JSON.generate(invalid))
      invalid_bodies.each do |payload|
        stub_request(:post, url)
          .with(body: JSON.generate(payload), headers: headers)
          .to_return(status: 422, body: JSON.generate(invalid))
      end
      [stale_body, both_body].each do |payload|
        stub_request(:post, url)
          .with(body: JSON.generate(payload), headers: headers)
          .to_return(status: 409, body: JSON.generate(conflict))
      end
      stub_request(:post, "#{base}/posts/7/status_preview")
        .with(body: JSON.generate(draft_body), headers: headers)
        .to_return(status: 409, body: JSON.generate(conflict))
      stub_request(:post, "#{base}/posts/99/status_preview")
        .with(body: JSON.generate(status_body), headers: headers)
        .to_return(status: 404, body: JSON.generate(missing))
      permission_body = { "version" => 5, "status" => "planned", "update_both" => false }
      stub_request(:post, url)
        .with(
          body: JSON.generate(permission_body),
          headers: { "Authorization" => "Bearer sk-gist-read-only",
                     "Content-Type" => "application/json" }
        )
        .to_return(status: 403, body: JSON.generate(readonly_error))
      stub_request(:post, url)
        .with(
          body: JSON.generate(permission_body),
          headers: { "Authorization" => "Bearer oauth-no-publish",
                     "Content-Type" => "application/json" }
        )
        .to_return(status: 403, body: JSON.generate(forbidden))
      retry_body = { "version" => 6, "status" => "planned", "update_both" => false }
      stub_request(:post, url)
        .with(body: JSON.generate(retry_body), headers: headers)
        .to_return(status: 429, body: JSON.generate("message" => "Too many requests"))
        .then.to_return(status: 200, body: JSON.generate("preview" => status_preview))
      fail_body = { "version" => 7, "status" => "planned", "update_both" => false }
      stub_request(:post, url)
        .with(body: JSON.generate(fail_body), headers: headers)
        .to_return(status: 503, body: JSON.generate(unavailable))
      timeout_body = { "version" => 8, "status" => "planned", "update_both" => false }
      stub_request(:post, url)
        .with(body: JSON.generate(timeout_body), headers: headers)
        .to_raise(Net::ReadTimeout)

      expect(client.posts).to be_a(described_class)
      expect(client.posts).to be(client.posts)
      [nil, "", " ", ".", ".."].each do |invalid_id|
        message = [nil, "", " "].include?(invalid_id) ? "id is required" : "id is invalid"
        expect { client.posts.status_preview(invalid_id, version: 4, status: "planned") }
          .to raise_error(ArgumentError, message)
      end
      expect { client.posts.status_preview(8, "bad") }
        .to raise_error(ArgumentError, "attributes must be a Hash")
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made

      call = lambda do
        client.posts.status_preview("p/1 +@.v1", version: 4, status: "planned", update_both: false)
      end
      expect(&call).to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      invalid_bodies.each do |payload|
        expect { client.posts.status_preview(8, payload) }
          .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("invalid_record")
          expect(error.message).to eq("Invalid Feedback parameters")
        end
      end
      expect { retrying.posts.status_preview(8, version: 3, status: "planned", update_both: false) }
        .to raise_error(GistAPI::ApiError) do |error|
        expect(error.class).to eq(GistAPI::ApiError)
        expect(error.status).to eq(409)
        expect(error.code).to eq("not_valid")
        expect(error.message).to eq("Feedback changed or already exists")
        expect(error.errors).to eq(conflict["errors"])
        expect(error.full_message).not_to include("tok")
      end
      expect { client.posts.status_preview(7, version: 2, status: "planned", update_both: false) }
        .to raise_error(GistAPI::ApiError) do |error|
        expect(error.class).to eq(GistAPI::ApiError)
        expect(error.status).to eq(409)
        expect(error.code).to eq("not_valid")
        expect(error.message).to eq("Feedback changed or already exists")
      end
      expect { client.posts.status_preview(8, version: 4, status: "planned", update_both: true) }
        .to raise_error(GistAPI::ApiError) do |error|
        expect(error.class).to eq(GistAPI::ApiError)
        expect(error.status).to eq(409)
        expect(error.code).to eq("not_valid")
        expect(error.message).to eq("Feedback changed or already exists")
      end
      expect { client.posts.status_preview(99, version: 4, status: "planned", update_both: false) }
        .to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Post")
      end
      expect { readonly.posts.status_preview(8, version: 5, status: "planned", update_both: false) }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("This API key is read only")
        expect(error.full_message).not_to include("sk-gist-read-only")
      end
      expect { oauth.posts.status_preview(8, version: 5, status: "planned", update_both: false) }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("Feedback access denied")
        expect(error.full_message).not_to include("oauth-no-publish")
      end
      expect(retrying.posts.status_preview(8, version: 6, status: "planned", update_both: false))
        .to eq(status_preview)
      expect { retrying.posts.status_preview(8, version: 7, status: "planned", update_both: false) }
        .to raise_error(GistAPI::ServerError) do |error|
        expect(error.status).to eq(503)
        expect(error.message).to eq("Unavailable")
      end
      expect { retrying.posts.status_preview(8, version: 8, status: "planned", update_both: false) }
        .to raise_error(GistAPI::ConnectionError) do |error|
        expect(error.cause).to be_a(Net::ReadTimeout)
      end
      [client, retrying, readonly, oauth].each do |instance|
        expect(instance.inspect).not_to include("tok", "sk-gist-read-only", "oauth-no-publish")
        expect(instance.posts.inspect).not_to include(
          "tok", "sk-gist-read-only", "oauth-no-publish"
        )
      end

      expect(
        a_request(:post, encoded_url)
          .with(body: JSON.generate(status_body), headers: headers)
      ).to have_been_made.once
      invalid_bodies.each do |payload|
        expect(
          a_request(:post, url).with(body: JSON.generate(payload), headers: headers)
        ).to have_been_made.once
      end
      [stale_body, both_body].each do |payload|
        expect(
          a_request(:post, url).with(body: JSON.generate(payload), headers: headers)
        ).to have_been_made.once
      end
      expect(
        a_request(:post, "#{base}/posts/7/status_preview")
          .with(body: JSON.generate(draft_body), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, "#{base}/posts/99/status_preview")
          .with(body: JSON.generate(status_body), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, url)
          .with(
            body: JSON.generate(permission_body),
            headers: { "Authorization" => "Bearer sk-gist-read-only",
                       "Content-Type" => "application/json" }
          )
      ).to have_been_made.once
      expect(
        a_request(:post, url)
          .with(
            body: JSON.generate(permission_body),
            headers: { "Authorization" => "Bearer oauth-no-publish",
                       "Content-Type" => "application/json" }
          )
      ).to have_been_made.once
      expect(
        a_request(:post, url).with(body: JSON.generate(retry_body), headers: headers)
      ).to have_been_made.twice
      expect(
        a_request(:post, url).with(body: JSON.generate(fail_body), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, url).with(body: JSON.generate(timeout_body), headers: headers)
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(16)
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:patch, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(
        a_request(:any, %r{/posts/[^/]+/(preview|publish|unpublish|change_status)})
      ).not_to have_been_made
    end
  end

  describe "#change_status" do
    it "applies the caller-approved status change and unwraps the updated post" do
      url = "#{base}/posts/8/change_status"
      attrs = {
        version: 4,
        status: "planned",
        update_both: false,
        review: "status-review-token-8"
      }
      payload = {
        "version" => 4,
        "status" => "planned",
        "update_both" => false,
        "review" => "status-review-token-8"
      }
      changed_post = live_post.merge("status" => "planned", "version" => 5)
      headers = {
        "Authorization" => "Bearer tok",
        "Content-Type" => "application/json"
      }
      stub_request(:post, url)
        .with(body: JSON.generate(payload), headers: headers)
        .to_return(
          status: 200,
          body: JSON.generate("post" => changed_post, "extra" => "ignored")
        )

      result = client.posts.change_status(8, attrs)

      expect(result).to eq(changed_post)
      expect(result["state"]).to eq("published")
      expect(result["version"]).to eq(5)
      expect(result["status"]).to eq("planned")
      expect(result["draft"]).to eq(live_post["draft"])
      expect(result["live"]).to eq(live_post["live"])
      expect(attrs).to eq(
        version: 4, status: "planned", update_both: false, review: "status-review-token-8"
      )
      expect(
        a_request(:post, url).with(body: JSON.generate(payload), headers: headers)
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:patch, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(
        a_request(:any, %r{/posts/[^/]+/(preview|publish|unpublish|status_preview)})
      ).not_to have_been_made
    end

    it "rejects missing or stale reviews and versions, validates inputs, enforces permissions " \
       "and applies write retry rules" do
      url = "#{base}/posts/8/change_status"
      encoded_url = "#{base}/posts/p%2F1%20%2B%40%2Ev1/change_status"
      headers = {
        "Authorization" => "Bearer tok",
        "Content-Type" => "application/json"
      }
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      oauth = GistAPI::Client.new(access_token: "oauth-no-publish")
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      change_body = {
        "version" => 4,
        "status" => "planned",
        "update_both" => false,
        "review" => "status-review-token-8"
      }
      invalid_bodies = [
        { "status" => "planned" },
        { "version" => 4, "status" => "planned", "review" => "   " },
        { "version" => "4", "status" => "planned", "review" => "status-review-token-8" },
        { "version" => 4, "status" => "planned", "review" => "status-review-token-8",
          "extra" => true },
        { "version" => 4, "status" => "blocked", "review" => "status-review-token-8" }
      ]
      stale_review_body = {
        "version" => 4, "status" => "planned", "update_both" => false,
        "review" => "stale-status-review"
      }
      stale_version_body = {
        "version" => 3, "status" => "planned", "update_both" => false,
        "review" => "status-review-token-8"
      }
      mismatch_body = {
        "version" => 4, "status" => "in_progress", "update_both" => false,
        "review" => "status-review-token-8"
      }
      draft_body = {
        "version" => 2, "status" => "planned", "update_both" => false,
        "review" => "status-review-token-7"
      }
      changed_post = live_post.merge("status" => "planned", "version" => 5)
      conflict = {
        "errors" => [
          {
            "code" => "not_valid", "field" => "post", "value" => nil,
            "message" => "Feedback changed or already exists"
          }
        ]
      }
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }]
      }
      readonly_error = {
        "errors" => [{ "code" => "action_forbidden", "message" => "This API key is read only" }]
      }
      forbidden = {
        "errors" => [{ "code" => "action_forbidden", "message" => "Feedback access denied" }]
      }
      missing = {
        "errors" => [
          { "code" => "not_found", "field" => nil, "value" => nil, "message" => "Couldn't find Post" }
        ]
      }
      unavailable = { "status" => "error", "errors" => "Unavailable" }
      stub_request(:post, encoded_url)
        .with(body: JSON.generate(change_body), headers: headers)
        .to_return(status: 422, body: JSON.generate(invalid))
      invalid_bodies.each do |payload|
        stub_request(:post, url)
          .with(body: JSON.generate(payload), headers: headers)
          .to_return(status: 422, body: JSON.generate(invalid))
      end
      [stale_review_body, stale_version_body, mismatch_body].each do |payload|
        stub_request(:post, url)
          .with(body: JSON.generate(payload), headers: headers)
          .to_return(status: 409, body: JSON.generate(conflict))
      end
      stub_request(:post, "#{base}/posts/7/change_status")
        .with(body: JSON.generate(draft_body), headers: headers)
        .to_return(status: 409, body: JSON.generate(conflict))
      stub_request(:post, "#{base}/posts/99/change_status")
        .with(body: JSON.generate(change_body), headers: headers)
        .to_return(status: 404, body: JSON.generate(missing))
      permission_body = {
        "version" => 5, "status" => "planned", "update_both" => false,
        "review" => "status-review-token-8"
      }
      stub_request(:post, url)
        .with(
          body: JSON.generate(permission_body),
          headers: { "Authorization" => "Bearer sk-gist-read-only",
                     "Content-Type" => "application/json" }
        )
        .to_return(status: 403, body: JSON.generate(readonly_error))
      stub_request(:post, url)
        .with(
          body: JSON.generate(permission_body),
          headers: { "Authorization" => "Bearer oauth-no-publish",
                     "Content-Type" => "application/json" }
        )
        .to_return(status: 403, body: JSON.generate(forbidden))
      retry_body = {
        "version" => 6, "status" => "planned", "update_both" => false,
        "review" => "status-review-token-8"
      }
      stub_request(:post, url)
        .with(body: JSON.generate(retry_body), headers: headers)
        .to_return(status: 429, body: JSON.generate("message" => "Too many requests"))
        .then.to_return(status: 200, body: JSON.generate("post" => changed_post))
      fail_body = {
        "version" => 7, "status" => "planned", "update_both" => false,
        "review" => "status-review-token-8"
      }
      stub_request(:post, url)
        .with(body: JSON.generate(fail_body), headers: headers)
        .to_return(status: 503, body: JSON.generate(unavailable))
      timeout_body = {
        "version" => 8, "status" => "planned", "update_both" => false,
        "review" => "status-review-token-8"
      }
      stub_request(:post, url)
        .with(body: JSON.generate(timeout_body), headers: headers)
        .to_raise(Net::ReadTimeout)

      expect(client.posts).to be_a(described_class)
      expect(client.posts).to be(client.posts)
      [nil, "", " ", ".", ".."].each do |invalid_id|
        message = [nil, "", " "].include?(invalid_id) ? "id is required" : "id is invalid"
        expect do
          client.posts.change_status(
            invalid_id,
            version: 4,
            status: "planned",
            update_both: false,
            review: "status-review-token-8"
          )
        end.to raise_error(ArgumentError, message)
      end
      expect { client.posts.change_status(8, "bad") }
        .to raise_error(ArgumentError, "attributes must be a Hash")
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made

      attrs = {
        version: 4,
        status: "planned",
        update_both: false,
        review: "status-review-token-8"
      }
      expect { client.posts.change_status("p/1 +@.v1", attrs) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      invalid_bodies.each do |payload|
        expect { client.posts.change_status(8, payload) }
          .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("invalid_record")
          expect(error.message).to eq("Invalid Feedback parameters")
        end
      end
      expect(
        a_request(:post, url).with(body: '{"status":"planned"}', headers: headers)
      ).to have_been_made.once
      [
        lambda do
          retrying.posts.change_status(
            8, version: 4, status: "planned", update_both: false, review: "stale-status-review"
          )
        end,
        lambda do
          retrying.posts.change_status(
            8, version: 3, status: "planned", update_both: false, review: "status-review-token-8"
          )
        end,
        lambda do
          retrying.posts.change_status(
            8, version: 4, status: "in_progress", update_both: false, review: "status-review-token-8"
          )
        end
      ].each do |call|
        expect(&call).to raise_error(GistAPI::ApiError) do |error|
          expect(error.class).to eq(GistAPI::ApiError)
          expect(error.status).to eq(409)
          expect(error.code).to eq("not_valid")
          expect(error.message).to eq("Feedback changed or already exists")
          expect(error.errors).to eq(conflict["errors"])
          expect(error.full_message).not_to include("tok")
        end
      end
      call = lambda do
        client.posts.change_status(
          7, version: 2, status: "planned", update_both: false, review: "status-review-token-7"
        )
      end
      expect(&call).to raise_error(GistAPI::ApiError) do |error|
        expect(error.class).to eq(GistAPI::ApiError)
        expect(error.status).to eq(409)
        expect(error.code).to eq("not_valid")
        expect(error.message).to eq("Feedback changed or already exists")
      end
      call = lambda do
        client.posts.change_status(
          99, version: 4, status: "planned", update_both: false, review: "status-review-token-8"
        )
      end
      expect(&call).to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Post")
      end
      call = lambda do
        readonly.posts.change_status(
          8, version: 5, status: "planned", update_both: false, review: "status-review-token-8"
        )
      end
      expect(&call).to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("This API key is read only")
        expect(error.full_message).not_to include("sk-gist-read-only")
      end
      call = lambda do
        oauth.posts.change_status(
          8, version: 5, status: "planned", update_both: false, review: "status-review-token-8"
        )
      end
      expect(&call).to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("Feedback access denied")
        expect(error.full_message).not_to include("oauth-no-publish")
      end
      retried = retrying.posts.change_status(
        8, version: 6, status: "planned", update_both: false, review: "status-review-token-8"
      )
      expect(retried).to eq(changed_post)
      call = lambda do
        retrying.posts.change_status(
          8, version: 7, status: "planned", update_both: false, review: "status-review-token-8"
        )
      end
      expect(&call).to raise_error(GistAPI::ServerError) do |error|
        expect(error.status).to eq(503)
        expect(error.message).to eq("Unavailable")
      end
      call = lambda do
        retrying.posts.change_status(
          8, version: 8, status: "planned", update_both: false, review: "status-review-token-8"
        )
      end
      expect(&call).to raise_error(GistAPI::ConnectionError) do |error|
        expect(error.cause).to be_a(Net::ReadTimeout)
      end
      [client, retrying, readonly, oauth].each do |instance|
        expect(instance.inspect).not_to include("tok", "sk-gist-read-only", "oauth-no-publish")
        expect(instance.posts.inspect).not_to include(
          "tok", "sk-gist-read-only", "oauth-no-publish"
        )
      end

      expect(
        a_request(:post, encoded_url).with(body: JSON.generate(change_body), headers: headers)
      ).to have_been_made.once
      invalid_bodies.each do |payload|
        expect(
          a_request(:post, url).with(body: JSON.generate(payload), headers: headers)
        ).to have_been_made.once
      end
      [stale_review_body, stale_version_body, mismatch_body].each do |payload|
        expect(
          a_request(:post, url).with(body: JSON.generate(payload), headers: headers)
        ).to have_been_made.once
      end
      expect(
        a_request(:post, "#{base}/posts/7/change_status")
          .with(body: JSON.generate(draft_body), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, "#{base}/posts/99/change_status")
          .with(body: JSON.generate(change_body), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, url)
          .with(
            body: JSON.generate(permission_body),
            headers: { "Authorization" => "Bearer sk-gist-read-only",
                       "Content-Type" => "application/json" }
          )
      ).to have_been_made.once
      expect(
        a_request(:post, url)
          .with(
            body: JSON.generate(permission_body),
            headers: { "Authorization" => "Bearer oauth-no-publish",
                       "Content-Type" => "application/json" }
          )
      ).to have_been_made.once
      expect(
        a_request(:post, url).with(body: JSON.generate(retry_body), headers: headers)
      ).to have_been_made.twice
      expect(
        a_request(:post, url).with(body: JSON.generate(fail_body), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, url).with(body: JSON.generate(timeout_body), headers: headers)
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(17)
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:patch, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(
        a_request(:any, %r{/posts/[^/]+/(preview|publish|unpublish|status_preview)})
      ).not_to have_been_made
    end
  end
end
