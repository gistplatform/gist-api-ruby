# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Ideas do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:idea) do
    {
      "id" => 42,
      "title" => "Export reports as CSV",
      "description" => "Download the filtered report.",
      "status" => "open",
      "created_at" => "2026-12-01T09:00:00.000Z",
      "updated_at" => "2026-12-01T09:00:00.000Z"
    }
  end
  let(:preview) do
    {
      "topic_id" => 42,
      "idea" => "open",
      "next_idea" => "in_progress",
      "post" => "planned",
      "next_post" => "planned",
      "state" => "published",
      "live_title" => "Export reports as CSV",
      "can_update_both" => true,
      "notification" => "none",
      "review" => "review-token-42",
      "stops_release" => false,
      "shared_release" => false
    }
  end

  describe "#list" do
    it "requests ideas with filters and returns an ideas List" do
      url = "https://api.getgist.com/ideas?q=export+report&status=open&page=2&per_page=20"
      page = { "first" => url, "last" => url }
      stub_request(:get, url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(
          status: 200,
          body: JSON.generate("ideas" => [idea], "total_count" => 1, "pages" => page)
        )

      list = client.ideas.list(q: "export report", status: "open", page: 2, per_page: 20)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([idea])
      expect(list.pages).to eq(page)
      expect(list.next_page?).to be(false)
      expect(
        a_request(:get, url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.once
      expect(
        a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
      ).to have_been_made.once
    end

    it "retains filters across pages.next and stops at a blank ideas page" do
      first_url = "https://api.getgist.com/ideas?q=export+report&status=open&page=1&per_page=1"
      next_url = "https://api.getgist.com/ideas?q=export+report&status=open&page=2&per_page=1"
      stub_request(:get, first_url).to_return(
        status: 200,
        body: JSON.generate(
          "ideas" => [idea],
          "total_count" => 1,
          "pages" => { "first" => first_url, "next" => next_url }
        )
      )
      stub_request(:get, next_url).to_return(
        status: 200,
        body: JSON.generate("ideas" => [], "total_count" => 1, "pages" => {})
      )

      first_page = client.ideas.list(q: "export report", status: "open", page: 1, per_page: 1)

      expect(first_page.to_a).to eq([idea])
      expect(first_page.pages).to eq("first" => first_url, "next" => next_url)
      expect(first_page.next_page?).to be(true)
      expect(a_request(:get, next_url)).not_to have_been_made

      last_page = first_page.next_page

      expect(last_page).to be_a(GistAPI::List)
      expect(last_page).to be_empty
      expect(last_page.to_a).to eq([])
      expect(last_page.pages).to eq({})
      expect(last_page.next_page?).to be(false)
      expect(last_page.next_page).to be_nil
      expect(a_request(:get, first_url)).to have_been_made.once
      expect(a_request(:get, next_url)).to have_been_made.once
    end
  end

  describe "#find" do
    it "fetches an idea by id and unwraps the idea envelope" do
      url = "https://api.getgist.com/ideas/42"
      stub_request(:get, url).to_return(
        status: 200,
        body: JSON.generate("idea" => idea, "extra" => "ignored")
      )

      result = client.ideas.find(42)

      expect(result).to eq(idea)
      expect(a_request(:get, url)).to have_been_made.once
      expect(
        a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
      ).to have_been_made.once
    end

    it "keeps idea ID 42 separate from linked post ID 7" do
      idea_url = "https://api.getgist.com/ideas/42"
      post_id_url = "https://api.getgist.com/ideas/7"
      errors = {
        "errors" => [
          {
            "code" => "not_found", "field" => "id", "value" => "7",
            "message" => "Couldn't find Idea"
          }
        ]
      }
      stub_request(:get, idea_url).to_return(status: 200, body: JSON.generate("idea" => idea))
      stub_request(:get, post_id_url).to_return(status: 404, body: JSON.generate(errors))

      expect(client.ideas.find(42)).to eq(idea)
      expect { client.ideas.find(7) }.to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Idea")
      end
      expect(a_request(:get, idea_url)).to have_been_made.once
      expect(a_request(:get, post_id_url)).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/posts/})).not_to have_been_made
    end
  end

  describe "#create" do
    it "posts flat idea attributes and unwraps the idea envelope" do
      url = "https://api.getgist.com/ideas"
      payload = {
        "title" => "Export reports as CSV",
        "description" => "Download the filtered report."
      }
      stub_request(:post, url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate("idea" => idea))

      result = client.ideas.create(
        title: "Export reports as CSV", description: "Download the filtered report."
      )

      expect(result).to eq(idea)
      expect(
        a_request(:post, url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
    end

    it "surfaces a hidden workspace 404" do
      url = "https://api.getgist.com/ideas"
      payload = { "title" => "Roadmap" }
      error_body = {
        "errors" => [
          { "code" => "not_found", "field" => nil, "value" => nil, "message" => "Couldn't find Idea" }
        ]
      }
      stub_request(:post, url).with(body: JSON.generate(payload)).to_return(
        status: 404, body: JSON.generate(error_body)
      )

      expect { client.ideas.create(title: "Roadmap") }.to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Idea")
      end
      expect(a_request(:post, url).with(body: JSON.generate(payload))).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/ideas/})).not_to have_been_made
    end
  end

  describe "#update" do
    it "patches flat idea attributes and unwraps the idea envelope" do
      url = "https://api.getgist.com/ideas/42"
      payload = {
        "title" => "Export filtered reports as CSV",
        "description" => "Download the selected rows."
      }
      updated = idea.merge(
        "title" => "Export filtered reports as CSV",
        "description" => "Download the selected rows."
      )
      stub_request(:patch, url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate("idea" => updated))

      result = client.ideas.update(
        42, title: "Export filtered reports as CSV", description: "Download the selected rows."
      )

      expect(result).to eq(updated)
      expect(
        a_request(:patch, url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
    end

    it "clears description with explicit null and preserves description when omitted" do
      url = "https://api.getgist.com/ideas/42"
      null_payload = { "description" => nil }
      omitted_payload = { "title" => "Export filtered reports as CSV" }
      without_description = idea.merge("description" => nil)
      renamed = idea.merge("title" => "Export filtered reports as CSV")
      stub_request(:patch, url)
        .with(body: JSON.generate(null_payload))
        .to_return(status: 200, body: JSON.generate("idea" => without_description))
      stub_request(:patch, url)
        .with(body: JSON.generate(omitted_payload))
        .to_return(status: 200, body: JSON.generate("idea" => renamed))
      attrs = { title: "Export filtered reports as CSV" }

      null_result = client.ideas.update(42, description: nil)
      omitted_result = client.ideas.update(42, attrs)

      expect(null_result["description"]).to be_nil
      expect(omitted_result["description"]).to eq("Download the filtered report.")
      expect(attrs).to eq(title: "Export filtered reports as CSV")
      expect(
        a_request(:patch, url).with(body: JSON.generate(null_payload))
      ).to have_been_made.once
      expect(
        a_request(:patch, url).with(body: JSON.generate(omitted_payload))
      ).to have_been_made.once
      expect(a_request(:patch, url).with(body: '{"description":null}')).to have_been_made.once
    end
  end

  describe "#status_preview" do
    it "posts status and unwraps the review preview" do
      url = "https://api.getgist.com/ideas/42/status_preview"
      payload = { "status" => "in_progress" }
      stub_request(:post, url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate("preview" => preview))

      result = client.ideas.status_preview(42, status: "in_progress")

      expect(result).to eq(preview)
      expect(result["review"]).to eq("review-token-42")
      expect(result["next_idea"]).to eq("in_progress")
      expect(
        a_request(:post, url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
      expect(a_request(:post, "https://api.getgist.com/ideas/42/change_status")).not_to have_been_made
    end

    it "preserves explicit false update_both and returns a review without writing" do
      url = "https://api.getgist.com/ideas/42/status_preview"
      attrs = { status: "in_progress", update_both: false }
      payload = { "status" => "in_progress", "update_both" => false }
      stub_request(:post, url)
        .with(body: JSON.generate(payload), headers: { "Content-Type" => "application/json" })
        .to_return(status: 200, body: JSON.generate("preview" => preview))

      result = client.ideas.status_preview(42, attrs)

      expect(result).to eq(preview)
      expect(result["review"]).to eq("review-token-42")
      expect(result["can_update_both"]).to be(true)
      expect(result).not_to have_key("version")
      expect(attrs).to eq(status: "in_progress", update_both: false)
      expect(
        a_request(:post, url).with do |request|
          request.body == JSON.generate(payload) &&
            JSON.parse(request.body).keys.sort == %w[status update_both]
        end
      ).to have_been_made.once
      expect(a_request(:post, "https://api.getgist.com/ideas/42/change_status")).not_to have_been_made
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/posts})).not_to have_been_made
    end
  end

  describe "#change_status" do
    it "applies a caller-approved review and unwraps the updated idea" do
      url = "https://api.getgist.com/ideas/42/change_status"
      payload = { "status" => "in_progress", "review" => "review-token-42" }
      updated = idea.merge("status" => "in_progress", "updated_at" => "2026-12-29T12:00:00.000Z")
      stub_request(:post, url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate("idea" => updated, "extra" => "ignored"))

      result = client.ideas.change_status(42, status: "in_progress", review: "review-token-42")

      expect(result).to eq(updated)
      expect(result["status"]).to eq("in_progress")
      expect(
        a_request(:post, url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
      expect(a_request(:post, "https://api.getgist.com/ideas/42/status_preview")).not_to have_been_made
      expect(a_request(:any, "https://api.getgist.com/ideas/42")).not_to have_been_made
    end

    it "rejects a stale review with 409 and never refreshes or resubmits" do
      url = "https://api.getgist.com/ideas/42/change_status"
      payload = { "status" => "in_progress", "review" => "stale-review-token" }
      conflict = {
        "errors" => [
          {
            "code" => "not_valid", "field" => "post", "value" => nil,
            "message" => "Feedback changed or already exists"
          }
        ]
      }
      stub_request(:post, url).with(body: JSON.generate(payload)).to_return(
        status: 409, body: JSON.generate(conflict)
      )
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)

      expect { retrying.ideas.change_status(42, status: "in_progress", review: "stale-review-token") }
        .to raise_error(GistAPI::ApiError) do |error|
        expect(error.class).to eq(GistAPI::ApiError)
        expect(error.status).to eq(409)
        expect(error.code).to eq("not_valid")
        expect(error.message).to eq("Feedback changed or already exists")
        expect(error.errors).to eq(conflict["errors"])
      end
      expect(
        a_request(:post, url).with(body: JSON.generate(payload))
      ).to have_been_made.once
      expect(a_request(:post, "https://api.getgist.com/ideas/42/status_preview")).not_to have_been_made
      expect(a_request(:any, "https://api.getgist.com/ideas/42")).not_to have_been_made
    end
  end

  describe "idea validation, permissions and retries" do
    it "exposes a stable ideas resource without leaking credentials" do
      expect(client.ideas).to be_a(described_class)
      expect(client.ideas).to be(client.ideas)
      expect(client.inspect).not_to include("tok")
    end

    it "rejects invalid ids and non-hash attributes before any request" do
      [nil, "", " ", ".", ".."].each do |invalid|
        message = [nil, "", " "].include?(invalid) ? "id is required" : "id is invalid"
        expect { client.ideas.find(invalid) }.to raise_error(ArgumentError, message)
        expect { client.ideas.update(invalid, title: "Changed") }
          .to raise_error(ArgumentError, message)
        expect { client.ideas.status_preview(invalid, status: "planned") }
          .to raise_error(ArgumentError, message)
        expect { client.ideas.change_status(invalid, status: "planned", review: "review") }
          .to raise_error(ArgumentError, message)
      end
      expect { client.ideas.create("bad") }.to raise_error(ArgumentError, "attributes must be a Hash")
      expect { client.ideas.update(42, "bad") }
        .to raise_error(ArgumentError, "attributes must be a Hash")
      expect { client.ideas.status_preview(42, "bad") }
        .to raise_error(ArgumentError, "attributes must be a Hash")
      expect { client.ideas.change_status(42, "bad") }
        .to raise_error(ArgumentError, "attributes must be a Hash")
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end

    it "maps scope, read-only, hidden workspace and validation errors" do
      auth_url = "https://api.getgist.com/ideas?q=private"
      hidden_url = "https://api.getgist.com/ideas?q=hidden"
      create_url = "https://api.getgist.com/ideas"
      update_url = "https://api.getgist.com/ideas/42"
      list_url = "https://api.getgist.com/ideas?status=unknown"
      preview_url = "https://api.getgist.com/ideas/42/status_preview"
      change_url = "https://api.getgist.com/ideas/42/change_status"
      find_url = "https://api.getgist.com/ideas/99"
      forbidden = {
        "errors" => [{ "code" => "action_forbidden", "message" => "Feedback access denied" }]
      }
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }]
      }
      stub_request(:get, auth_url).to_return(
        status: 401,
        body: JSON.generate(
          "errors" => [
            { "code" => "authentication_failed", "message" => "Access token is missing in the request" }
          ]
        )
      )
      stub_request(:get, hidden_url).to_return(
        status: 404,
        body: JSON.generate(
          "errors" => [
            { "code" => "not_found", "field" => nil, "value" => nil, "message" => "Couldn't find Idea" }
          ]
        )
      )
      stub_request(:post, create_url).with(body: '{"title":""}').to_return(
        status: 422, body: JSON.generate(invalid)
      )
      stub_request(:post, create_url).with(body: '{"title":"Denied"}').to_return(
        status: 403, body: JSON.generate(forbidden)
      )
      stub_request(:patch, update_url).with(body: '{"title":"Denied"}').to_return(
        status: 403, body: JSON.generate(forbidden)
      )
      stub_request(:get, list_url).to_return(status: 422, body: JSON.generate(invalid))
      stub_request(:post, preview_url).with(body: '{"status":"planned"}').to_return(
        status: 403, body: JSON.generate(forbidden)
      )
      stub_request(:post, change_url).with(body: '{"status":"planned"}').to_return(
        status: 403,
        body: JSON.generate(
          "errors" => [{ "code" => "action_forbidden", "message" => "This API key is read only" }]
        )
      )
      stub_request(:get, find_url).to_return(
        status: 404,
        body: JSON.generate(
          "errors" => [
            { "code" => "not_found", "field" => nil, "value" => nil, "message" => "Couldn't find Idea" }
          ]
        )
      )

      expect { client.ideas.list(q: "private") }.to raise_error(GistAPI::AuthenticationError) do |error|
        expect(error.status).to eq(401)
        expect(error.code).to eq("authentication_failed")
        expect(error.message).to eq("Access token is missing in the request")
      end
      expect { client.ideas.list(q: "hidden") }.to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Idea")
      end
      expect { client.ideas.create(title: "") }.to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      expect { client.ideas.create(title: "Denied") }.to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("Feedback access denied")
      end
      expect { client.ideas.update(42, title: "Denied") }.to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("Feedback access denied")
      end
      expect { client.ideas.list(status: "unknown") }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("invalid_record")
          expect(error.message).to eq("Invalid Feedback parameters")
        end
      expect { client.ideas.status_preview(42, status: "planned") }
        .to raise_error(GistAPI::PermissionError) do |error|
          expect(error.status).to eq(403)
          expect(error.code).to eq("action_forbidden")
          expect(error.message).to eq("Feedback access denied")
        end
      expect { client.ideas.change_status(42, status: "planned") }
        .to raise_error(GistAPI::PermissionError) do |error|
          expect(error.status).to eq(403)
          expect(error.code).to eq("action_forbidden")
          expect(error.message).to eq("This API key is read only")
        end
      expect { client.ideas.find(99) }.to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Idea")
      end
      [auth_url, hidden_url, list_url, preview_url, change_url, find_url].each do |url|
        expect(a_request(:any, url)).to have_been_made.once
      end
      expect(
        a_request(:post, create_url).with(body: '{"title":""}')
      ).to have_been_made.once
      expect(
        a_request(:post, create_url).with(body: '{"title":"Denied"}')
      ).to have_been_made.once
      expect(
        a_request(:patch, update_url).with(body: '{"title":"Denied"}')
      ).to have_been_made.once
    end

    it "requires explicit caller approval between preview and change" do
      preview_url = "https://api.getgist.com/ideas/42/status_preview"
      change_url = "https://api.getgist.com/ideas/42/change_status"
      update_url = "https://api.getgist.com/ideas/42"
      planned_preview = preview.merge("next_idea" => "planned")
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }]
      }
      conflict = {
        "errors" => [
          {
            "code" => "not_valid", "field" => "post", "value" => nil,
            "message" => "Feedback changed or already exists"
          }
        ]
      }
      stub_request(:post, preview_url).with(body: '{"status":"planned"}').to_return(
        status: 200, body: JSON.generate("preview" => planned_preview)
      )
      stub_request(:post, preview_url).with(body: '{"status":"planned","update_both":true}').to_return(
        status: 409, body: JSON.generate(conflict)
      )
      stub_request(:post, change_url).with(body: '{"status":"planned"}').to_return(
        status: 422, body: JSON.generate(invalid)
      )
      approved_body = { "status" => "planned", "review" => "review-token-42" }
      stub_request(:post, change_url).with(body: JSON.generate(approved_body)).to_return(
        status: 200, body: JSON.generate("idea" => idea.merge("status" => "planned"))
      )
      stub_request(:patch, update_url).with(body: '{"title":"Changed","status":"shipped"}').to_return(
        status: 422, body: JSON.generate(invalid)
      )

      reviewed = client.ideas.status_preview(42, status: "planned")

      expect { client.ideas.status_preview(42, status: "planned", update_both: true) }
        .to raise_error(GistAPI::ApiError) do |error|
          expect(error.class).to eq(GistAPI::ApiError)
          expect(error.status).to eq(409)
          expect(error.code).to eq("not_valid")
          expect(error.message).to eq("Feedback changed or already exists")
        end
      expect { client.ideas.change_status(42, status: "planned") }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("invalid_record")
          expect(error.message).to eq("Invalid Feedback parameters")
        end
      changed = client.ideas.change_status(42, status: "planned", review: reviewed["review"])
      expect(changed["status"]).to eq("planned")
      expect { client.ideas.update(42, title: "Changed", status: "shipped") }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.message).to eq("Invalid Feedback parameters")
        end
      expect(a_request(:post, preview_url).with(body: '{"status":"planned"}')).to have_been_made.once
      expect(
        a_request(:post, preview_url).with(body: '{"status":"planned","update_both":true}')
      ).to have_been_made.once
      expect(a_request(:post, change_url).with(body: '{"status":"planned"}')).to have_been_made.once
      expect(
        a_request(:post, change_url).with(body: JSON.generate(approved_body))
      ).to have_been_made.once
      expect(a_request(:patch, update_url)).to have_been_made.once
    end

    it "retries 429 writes and transient GET failures without replaying ambiguous writes" do
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      list_url = "https://api.getgist.com/ideas?q=retry"
      create_url = "https://api.getgist.com/ideas"
      update_url = "https://api.getgist.com/ideas/42"
      preview_url = "https://api.getgist.com/ideas/42/status_preview"
      change_url = "https://api.getgist.com/ideas/42/change_status"
      create_payload = { "title" => "Retry" }
      stub_request(:get, list_url)
        .to_return(status: 503, body: JSON.generate("status" => "error", "errors" => "Unavailable"))
        .then.to_return(
          status: 200,
          body: JSON.generate("ideas" => [], "total_count" => 0, "pages" => {})
        )
      stub_request(:post, create_url)
        .with(body: JSON.generate(create_payload))
        .to_return(status: 429, body: JSON.generate("message" => "Too many requests"))
        .then.to_return(status: 200, body: JSON.generate("idea" => idea))
      stub_request(:patch, update_url).with(body: '{"title":"Lost"}').to_return(
        status: 503, body: JSON.generate("status" => "error", "errors" => "Unavailable")
      )
      stub_request(:post, preview_url).with(body: '{"status":"planned"}').to_return(
        status: 503, body: JSON.generate("status" => "error", "errors" => "Unavailable")
      )
      stub_request(:post, change_url)
        .with(body: '{"status":"planned","review":"lost-review"}')
        .to_raise(Net::ReadTimeout)

      expect(retrying.ideas.list(q: "retry").to_a).to eq([])
      expect(retrying.ideas.create(title: "Retry")).to eq(idea)
      expect { retrying.ideas.update(42, title: "Lost") }.to raise_error(GistAPI::ServerError) do |error|
        expect(error.status).to eq(503)
        expect(error.message).to eq("Unavailable")
      end
      expect { retrying.ideas.status_preview(42, status: "planned") }
        .to raise_error(GistAPI::ServerError) do |error|
          expect(error.status).to eq(503)
          expect(error.message).to eq("Unavailable")
        end
      expect { retrying.ideas.change_status(42, status: "planned", review: "lost-review") }
        .to raise_error(GistAPI::ConnectionError) do |error|
          expect(error.cause).to be_a(Net::ReadTimeout)
        end
      expect(a_request(:get, list_url)).to have_been_made.twice
      expect(
        a_request(:post, create_url).with(body: JSON.generate(create_payload))
      ).to have_been_made.twice
      expect(a_request(:patch, update_url)).to have_been_made.once
      expect(a_request(:post, preview_url)).to have_been_made.once
      expect(a_request(:post, change_url)).to have_been_made.once
    end
  end
end
