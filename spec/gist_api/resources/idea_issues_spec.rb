# frozen_string_literal: true

RSpec.describe GistAPI::Resources::IdeaIssues do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:list_url) { "https://api.getgist.com/ideas/42/issues" }
  let(:search_url) { "https://api.getgist.com/ideas/42/issues/search" }
  let(:linear_issue) do
    {
      "id" => 7,
      "provider" => "linear",
      "identifier" => "ENG-7",
      "title" => "Export reports",
      "url" => "https://linear.app/acme/issue/ENG-7",
      "state" => "In Progress",
      "state_type" => "started",
      "sync" => false,
      "updated_at" => "2026-12-01T09:00:00.000Z"
    }
  end
  let(:external_issue) do
    linear_issue.merge(
      "id" => 8,
      "provider" => "app-27",
      "external_id" => "ext-7",
      "identifier" => "ENG-7",
      "url" => "https://issues.example/E-7"
    )
  end
  let(:github_issue) do
    linear_issue.merge(
      "id" => 9,
      "provider" => "github",
      "identifier" => "acme/widgets#8",
      "url" => "https://github.com/acme/widgets/issues/8"
    )
  end
  let(:jira_issue) do
    linear_issue.merge(
      "id" => 10,
      "provider" => "jira",
      "identifier" => "ENG-7",
      "url" => "https://acme.atlassian.net/browse/ENG-7"
    )
  end
  let(:provider_summary) do
    {
      "provider" => "app-27",
      "name" => "Acme Issues",
      "revision" => "r1",
      "states" => %w[open started],
      "enabled" => true,
      "mapping" => {}
    }
  end
  let(:github_destination) do
    { "repository" => "acme/widgets", "repository_id" => "33", "visibility" => "private" }
  end
  let(:jira_destination) do
    {
      "site_id" => "site-1",
      "project_id" => "100",
      "project_name" => "ENG",
      "issue_type_id" => "10001",
      "issue_type_name" => "Task",
      "create_enabled" => true,
      "required_fields" => [],
      "revision" => "jira-r1"
    }
  end
  let(:updated_list) do
    {
      "issues" => [linear_issue, external_issue, github_issue, jira_issue],
      "providers" => [provider_summary],
      "github_destination" => github_destination,
      "jira_destination" => jira_destination,
      "extra" => "kept"
    }
  end

  describe "#list" do
    it "fetches the whole issues body without paging or unwrapping" do
      body = { "issues" => [linear_issue] }
      stub_request(:get, list_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 200, body: JSON.generate(body))

      result = client.idea_issues.list(42)

      expect(result).to eq(body)
      expect(result).not_to be_a(GistAPI::List)
      expect(result).not_to respond_to(:next_page)
      expect(
        a_request(:get, list_url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.once
      expect(
        a_request(:get, list_url).with { |request| !request.headers.key?("Content-Type") }
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
    end

    it "preserves providers and destinations metadata alongside issues" do
      stub_request(:get, list_url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 200, body: JSON.generate(updated_list))

      result = client.idea_issues.list(42)

      expect(result).to eq(updated_list)
      expect(result["providers"]).to eq([provider_summary])
      expect(result["github_destination"]).to eq(github_destination)
      expect(result["jira_destination"]).to eq(jira_destination)
      expect(result["extra"]).to eq("kept")
      expect(result).not_to be_a(GistAPI::List)
      expect(result).not_to respond_to(:next_page)
      expect(
        a_request(:get, list_url).with(headers: { "Authorization" => "Bearer tok" })
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
    end
  end

  describe "#search" do
    it "posts provider and query and returns the whole issues body" do
      payload = { "provider" => "app-27", "query" => "Export report" }
      issue = {
        "external_id" => "ext-7",
        "identifier" => "ENG-7",
        "title" => "Export report",
        "url" => "https://issues.example/E-7",
        "state" => "Open",
        "state_type" => "open"
      }
      body = { "issues" => [issue] }
      stub_request(:post, search_url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate(body))

      result = client.idea_issues.search(42, provider: "app-27", query: "Export report")

      expect(result).to eq(body)
      expect(result).not_to be_a(GistAPI::List)
      expect(result).not_to respond_to(:next_page)
      expect(
        a_request(:post, search_url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
    end

    it "works with a read-only key as a single POST and never paginates" do
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      attrs = { "provider" => "app-27", "query" => "Export" }
      payload = { "provider" => "app-27", "query" => "Export" }
      second_issue = external_issue.merge("id" => 12, "external_id" => "ext-12", "identifier" => "ENG-12")
      body = { "issues" => [external_issue, second_issue], "providers" => [provider_summary], "extra" => "kept" }
      stub_request(:post, search_url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer sk-gist-read-only", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate(body))

      result = readonly.idea_issues.search(42, attrs)

      expect(result).to eq(body)
      expect(result["issues"].map { |issue| issue["external_id"] }).to eq(%w[ext-7 ext-12])
      expect(result).not_to be_a(GistAPI::List)
      expect(result).not_to respond_to(:next_page)
      expect(attrs).to eq("provider" => "app-27", "query" => "Export")
      expect(
        a_request(:post, search_url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer sk-gist-read-only", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end
  end

  describe "#create" do
    it "links a Linear issue with one POST and returns the whole updated list result" do
      payload = { "identifier" => "ENG-7" }
      body = { "issues" => [linear_issue], "jira_destination" => { "revision" => "jira-r1", "required_fields" => [] } }
      stub_request(:post, list_url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate(body))

      result = client.idea_issues.create(42, identifier: "ENG-7")

      expect(result).to eq(body)
      expect(result["jira_destination"]).to eq("revision" => "jira-r1", "required_fields" => [])
      expect(result).not_to be_a(GistAPI::List)
      expect(result).not_to respond_to(:next_page)
      expect(
        a_request(:post, list_url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end

    it "links and creates across Linear, GitHub, Jira and external providers " \
       "and surfaces stale and reused-key conflicts" do
      headers = { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
      stub_create = lambda do |payload, status: 200, body: updated_list|
        stub_request(:post, list_url)
          .with(body: JSON.generate(payload), headers: headers)
          .to_return(status: status, body: JSON.generate(body))
      end

      linear_payload = {
        "title" => "Export reports",
        "request_id" => "create-1",
        "confirm" => true,
        "destination" => "linear-destination-v1",
        "projects_developer_app_id" => 9
      }
      linear_attrs = {
        title: "Export reports",
        request_id: "create-1",
        confirm: true,
        destination: "linear-destination-v1",
        projects_developer_app_id: 9
      }
      stub_create.call(linear_payload)
      expect(client.idea_issues.create(42, linear_attrs)).to eq(updated_list)
      expect(linear_attrs).to eq(
        title: "Export reports",
        request_id: "create-1",
        confirm: true,
        destination: "linear-destination-v1",
        projects_developer_app_id: 9
      )

      github_link_payload = { "provider" => "github", "identifier" => "#8", "github_revision" => "gh-r1" }
      stub_create.call(github_link_payload)
      github_link = client.idea_issues.create(
        42, provider: "github", identifier: "#8", github_revision: "gh-r1"
      )
      expect(github_link).to eq(updated_list)
      destination = github_link.fetch("github_destination")

      github_create_payload = {
        "provider" => "github",
        "title" => "Export reports",
        "request_id" => "gh-1",
        "confirm" => true,
        "repository" => destination.fetch("repository"),
        "repository_id" => destination.fetch("repository_id"),
        "visibility" => destination.fetch("visibility")
      }
      stub_create.call(github_create_payload)
      expect(
        client.idea_issues.create(
          42, provider: "github", title: "Export reports", request_id: "gh-1", confirm: true,
              repository: destination.fetch("repository"), repository_id: destination.fetch("repository_id"),
              visibility: destination.fetch("visibility")
        )
      ).to eq(updated_list)

      jira_link_payload = {
        "provider" => "jira",
        "identifier" => "ENG-7",
        "jira_revision" => "jira-r1",
        "confirm" => true
      }
      stub_create.call(jira_link_payload)
      expect(
        client.idea_issues.create(
          42, provider: "jira", identifier: "ENG-7", jira_revision: "jira-r1", confirm: true
        )
      ).to eq(updated_list)

      jira_fields = { "priority" => "3", "customfield_1" => 2.5 }
      jira_create_payload = {
        "provider" => "jira",
        "title" => "Export reports",
        "request_id" => "jira-1",
        "confirm" => true,
        "jira_revision" => "jira-r1",
        "fields" => jira_fields
      }
      stub_create.call(jira_create_payload)
      expect(
        client.idea_issues.create(
          42, provider: "jira", title: "Export reports", request_id: "jira-1", confirm: true,
              jira_revision: "jira-r1", fields: jira_fields
        )
      ).to eq(updated_list)
      expect(jira_fields).to eq("priority" => "3", "customfield_1" => 2.5)

      external_link_payload = {
        "provider" => "app-27",
        "provider_revision" => "r1",
        "identifier" => "stable-id",
        "confirm" => true
      }
      stub_create.call(external_link_payload)
      expect(
        client.idea_issues.create(
          42, provider: "app-27", provider_revision: "r1", identifier: "stable-id", confirm: true
        )
      ).to eq(updated_list)

      external_create_payload = {
        "provider" => "app-27",
        "provider_revision" => "r1",
        "title" => "Export reports",
        "request_id" => "app-1",
        "confirm" => true
      }
      stub_create.call(external_create_payload)
      expect(
        client.idea_issues.create(
          42, provider: "app-27", provider_revision: "r1", title: "Export reports",
              request_id: "app-1", confirm: true
        )
      ).to eq(updated_list)

      conflict = {
        "errors" => [
          {
            "code" => "not_valid", "field" => "issue", "value" => nil,
            "message" => "Check the linked issues and request ID"
          }
        ]
      }
      stale_payload = {
        "provider" => "jira",
        "title" => "Export reports",
        "request_id" => "jira-2",
        "confirm" => true,
        "jira_revision" => "jira-stale",
        "fields" => {}
      }
      reused_payload = {
        "provider" => "app-27",
        "provider_revision" => "r1",
        "title" => "Different title",
        "request_id" => "app-1",
        "confirm" => true
      }
      stub_create.call(stale_payload, status: 409, body: conflict)
      stub_create.call(reused_payload, status: 409, body: conflict)
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)

      stale_attrs = {
        provider: "jira", title: "Export reports", request_id: "jira-2", confirm: true,
        jira_revision: "jira-stale", fields: {}
      }
      reused_attrs = {
        provider: "app-27", provider_revision: "r1", title: "Different title",
        request_id: "app-1", confirm: true
      }

      expect { retrying.idea_issues.create(42, stale_attrs) }
        .to raise_error(GistAPI::ApiError) do |error|
        expect(error.class).to eq(GistAPI::ApiError)
        expect(error.status).to eq(409)
        expect(error.code).to eq("not_valid")
        expect(error.message).to eq("Check the linked issues and request ID")
        expect(error.errors).to eq(conflict["errors"])
      end
      expect { retrying.idea_issues.create(42, reused_attrs) }
        .to raise_error(GistAPI::ApiError) do |error|
        expect(error.class).to eq(GistAPI::ApiError)
        expect(error.status).to eq(409)
        expect(error.code).to eq("not_valid")
        expect(error.message).to eq("Check the linked issues and request ID")
      end

      [
        linear_payload, github_link_payload, github_create_payload, jira_link_payload, jira_create_payload,
        external_link_payload, external_create_payload, stale_payload, reused_payload
      ].each do |payload|
        expect(
          a_request(:post, list_url).with(body: JSON.generate(payload), headers: headers)
        ).to have_been_made.once
      end
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(9)
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end
  end

  describe "idea validation, permissions and retries" do
    it "exposes a stable idea_issues resource without leaking credentials" do
      expect(client.idea_issues).to be_a(described_class)
      expect(client.idea_issues).to be(client.idea_issues)
      expect(client.inspect).not_to include("tok")
    end

    it "rejects invalid ids and non-hash attributes before any request" do
      [nil, "", " ", ".", ".."].each do |invalid|
        message = [nil, "", " "].include?(invalid) ? "idea_id is required" : "idea_id is invalid"
        expect { client.idea_issues.list(invalid) }.to raise_error(ArgumentError, message)
        expect { client.idea_issues.search(invalid, provider: "app-27", query: "Export") }
          .to raise_error(ArgumentError, message)
        expect { client.idea_issues.create(invalid, identifier: "ENG-7") }
          .to raise_error(ArgumentError, message)
      end
      expect { client.idea_issues.search(42, "bad") }.to raise_error(ArgumentError, "attributes must be a Hash")
      expect { client.idea_issues.create(42, "bad") }.to raise_error(ArgumentError, "attributes must be a Hash")
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end

    it "percent-encodes the idea_id path segment once" do
      url = "https://api.getgist.com/ideas/a%2Fb/issues"
      stub_request(:get, url).to_return(status: 200, body: JSON.generate("issues" => []))

      expect(client.idea_issues.list("a/b")).to eq("issues" => [])
      expect(a_request(:get, url)).to have_been_made.once
    end

    it "maps scope, read-only, hidden workspace, validation and provider errors" do
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      read_only_url = "https://api.getgist.com/ideas/42/issues"
      oauth_create_url = "https://api.getgist.com/ideas/43/issues"
      oauth_search_url = "https://api.getgist.com/ideas/44/issues/search"
      hidden_url = "https://api.getgist.com/ideas/45/issues"
      invalid_search_url = "https://api.getgist.com/ideas/46/issues/search"
      invalid_create_url = "https://api.getgist.com/ideas/47/issues"
      nested_create_url = "https://api.getgist.com/ideas/48/issues"
      auth_url = "https://api.getgist.com/ideas/49/issues"
      provider_url = "https://api.getgist.com/ideas/50/issues"
      error_200_url = "https://api.getgist.com/ideas/51/issues"
      preserved_url = "https://api.getgist.com/ideas/52/issues"
      forbidden = {
        "errors" => [{ "code" => "action_forbidden", "message" => "Feedback access denied" }]
      }
      read_only_error = {
        "errors" => [{ "code" => "action_forbidden", "message" => "This API key is read only" }]
      }
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }]
      }
      not_found = {
        "errors" => [
          { "code" => "not_found", "field" => nil, "value" => nil, "message" => "Couldn't find Idea_issue" }
        ]
      }
      unavailable = {
        "errors" => [
          { "code" => "service_unavailable", "message" => "The issue provider is temporarily unavailable" }
        ]
      }
      confirm_false_payload = {
        "provider" => "jira", "identifier" => "ENG-7", "jira_revision" => "jira-r1", "confirm" => false
      }
      nested_fields = { "team" => [1] }
      nested_payload = {
        "provider" => "jira", "title" => "Export", "request_id" => "jira-1", "confirm" => true,
        "jira_revision" => "jira-r1", "fields" => nested_fields
      }
      stub_request(:post, read_only_url)
        .with(body: JSON.generate("identifier" => "ENG-7"))
        .to_return(status: 403, body: JSON.generate(read_only_error))
      stub_request(:post, oauth_create_url)
        .with(body: JSON.generate("identifier" => "ENG-7"))
        .to_return(status: 403, body: JSON.generate(forbidden))
      stub_request(:post, oauth_search_url)
        .with(body: JSON.generate("provider" => "app-27", "query" => "Export"))
        .to_return(status: 403, body: JSON.generate(forbidden))
      stub_request(:get, hidden_url).to_return(status: 404, body: JSON.generate(not_found))
      stub_request(:post, invalid_search_url)
        .with(body: JSON.generate("provider" => "linear", "query" => "Export"))
        .to_return(status: 422, body: JSON.generate(invalid))
      stub_request(:post, invalid_create_url)
        .with(body: JSON.generate(confirm_false_payload))
        .to_return(status: 422, body: JSON.generate(invalid))
      stub_request(:post, nested_create_url)
        .with(body: JSON.generate(nested_payload))
        .to_return(status: 422, body: JSON.generate(invalid))
      stub_request(:get, auth_url).to_return(
        status: 401,
        body: JSON.generate(
          "errors" => [
            { "code" => "authentication_failed", "message" => "Access token is missing in the request" }
          ]
        )
      )
      stub_request(:post, provider_url)
        .with(body: JSON.generate("identifier" => "ENG-7"))
        .to_return(status: 503, body: JSON.generate(unavailable))
      stub_request(:get, error_200_url).to_return(
        status: 200, body: JSON.generate("errors" => ["Something went wrong. Please try again later."])
      )
      preserved = { "issues" => [], "errors" => ["partial note"], "extra" => "kept" }
      stub_request(:get, preserved_url).to_return(status: 200, body: JSON.generate(preserved))

      expect { readonly.idea_issues.create(42, identifier: "ENG-7") }
        .to raise_error(GistAPI::PermissionError) do |error|
          expect(error.status).to eq(403)
          expect(error.code).to eq("action_forbidden")
          expect(error.message).to eq("This API key is read only")
        end
      expect { client.idea_issues.create(43, identifier: "ENG-7") }
        .to raise_error(GistAPI::PermissionError) do |error|
          expect(error.status).to eq(403)
          expect(error.code).to eq("action_forbidden")
          expect(error.message).to eq("Feedback access denied")
        end
      expect { client.idea_issues.search(44, provider: "app-27", query: "Export") }
        .to raise_error(GistAPI::PermissionError) do |error|
          expect(error.status).to eq(403)
          expect(error.code).to eq("action_forbidden")
          expect(error.message).to eq("Feedback access denied")
        end
      expect { client.idea_issues.list(45) }.to raise_error(GistAPI::NotFoundError) do |error|
        expect(error.status).to eq(404)
        expect(error.code).to eq("not_found")
        expect(error.message).to eq("Couldn't find Idea_issue")
      end
      expect { client.idea_issues.search(46, provider: "linear", query: "Export") }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("invalid_record")
          expect(error.message).to eq("Invalid Feedback parameters")
        end
      confirm_false_attrs = {
        provider: "jira", identifier: "ENG-7", jira_revision: "jira-r1", confirm: false
      }
      expect { client.idea_issues.create(47, confirm_false_attrs) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.code).to eq("invalid_record")
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      expect(
        a_request(:post, invalid_create_url).with do |request|
          request.body == JSON.generate(confirm_false_payload) && JSON.parse(request.body)["confirm"] == false
        end
      ).to have_been_made.once
      nested_attrs = {
        provider: "jira", title: "Export", request_id: "jira-1", confirm: true,
        jira_revision: "jira-r1", fields: nested_fields
      }
      expect { client.idea_issues.create(48, nested_attrs) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
        expect(error.status).to eq(422)
        expect(error.message).to eq("Invalid Feedback parameters")
      end
      expect(nested_fields).to eq("team" => [1])
      expect { client.idea_issues.list(49) }.to raise_error(GistAPI::AuthenticationError) do |error|
        expect(error.status).to eq(401)
        expect(error.code).to eq("authentication_failed")
        expect(error.message).to eq("Access token is missing in the request")
      end
      expect { client.idea_issues.create(50, identifier: "ENG-7") }
        .to raise_error(GistAPI::ServerError) do |error|
          expect(error.status).to eq(503)
          expect(error.code).to eq("service_unavailable")
          expect(error.message).to eq("The issue provider is temporarily unavailable")
        end
      expect { client.idea_issues.list(51) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(200)
          expect(error.message).to eq("Something went wrong. Please try again later.")
        end
      expect(client.idea_issues.list(52)).to eq(preserved)
      urls = [
        [read_only_url, :post], [oauth_create_url, :post], [oauth_search_url, :post], [hidden_url, :get],
        [invalid_search_url, :post], [invalid_create_url, :post], [nested_create_url, :post], [auth_url, :get],
        [provider_url, :post], [error_200_url, :get], [preserved_url, :get]
      ]
      urls.each do |url, method|
        expect(a_request(method, url)).to have_been_made.once
      end
    end

    it "retries GET list and 429 writes without replaying search or ambiguous writes" do
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      list_url = "https://api.getgist.com/ideas/42/issues"
      search_url = "https://api.getgist.com/ideas/42/issues/search"
      create_url = "https://api.getgist.com/ideas/42/issues"
      unavailable = { "status" => "error", "errors" => "Unavailable" }
      stub_request(:get, list_url)
        .to_return(status: 503, body: JSON.generate(unavailable))
        .then.to_return(status: 200, body: JSON.generate("issues" => []))
      search_payload = { "provider" => "app-27", "query" => "lost" }
      stub_request(:post, search_url)
        .with(body: JSON.generate(search_payload))
        .to_return(status: 503, body: JSON.generate(unavailable))
      failed_create_payload = { "identifier" => "ENG-7" }
      stub_request(:post, create_url)
        .with(body: JSON.generate(failed_create_payload))
        .to_return(status: 503, body: JSON.generate(unavailable))
      timeout_payload = { "identifier" => "ENG-8" }
      stub_request(:post, create_url)
        .with(body: JSON.generate(timeout_payload))
        .to_raise(Net::ReadTimeout)
      retry_payload = { "identifier" => "ENG-9" }
      stub_request(:post, create_url)
        .with(body: JSON.generate(retry_payload))
        .to_return(status: 429, body: JSON.generate("message" => "Too many requests"))
        .then.to_return(status: 200, body: JSON.generate("issues" => [linear_issue]))

      expect(retrying.idea_issues.list(42)).to eq("issues" => [])
      expect { retrying.idea_issues.search(42, provider: "app-27", query: "lost") }
        .to raise_error(GistAPI::ServerError) do |error|
          expect(error.status).to eq(503)
          expect(error.message).to eq("Unavailable")
        end
      expect { retrying.idea_issues.create(42, identifier: "ENG-7") }
        .to raise_error(GistAPI::ServerError) do |error|
          expect(error.status).to eq(503)
          expect(error.message).to eq("Unavailable")
        end
      expect { retrying.idea_issues.create(42, identifier: "ENG-8") }
        .to raise_error(GistAPI::ConnectionError) do |error|
          expect(error.cause).to be_a(Net::ReadTimeout)
        end
      expect(retrying.idea_issues.create(42, identifier: "ENG-9")).to eq("issues" => [linear_issue])
      expect(a_request(:get, list_url)).to have_been_made.twice
      expect(
        a_request(:post, search_url).with(body: JSON.generate(search_payload))
      ).to have_been_made.once
      expect(
        a_request(:post, create_url).with(body: JSON.generate(failed_create_payload))
      ).to have_been_made.once
      expect(
        a_request(:post, create_url).with(body: JSON.generate(timeout_payload))
      ).to have_been_made.once
      expect(
        a_request(:post, create_url).with(body: JSON.generate(retry_payload))
      ).to have_been_made.twice
    end
  end

  describe "#update" do
    it "patches sync false with explicit confirmation and returns the whole updated list result" do
      url = "https://api.getgist.com/ideas/42/issues/7"
      payload = { "sync" => false, "confirm" => true }
      headers = { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
      stub_request(:patch, url)
        .with(body: JSON.generate(payload), headers: headers)
        .to_return(status: 200, body: JSON.generate(updated_list))

      result = client.idea_issues.update(42, 7, sync: false, confirm: true)

      expect(result).to eq(updated_list)
      expect(result["providers"]).to eq([provider_summary])
      expect(result["github_destination"]).to eq(github_destination)
      expect(result["jira_destination"]).to eq(jira_destination)
      expect(result["extra"]).to eq("kept")
      expect(result).not_to be_a(GistAPI::List)
      expect(result).not_to respond_to(:next_page)
      expect(
        a_request(:patch, url).with(body: JSON.generate(payload), headers: headers)
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end

    it "maps missing permission and read-only refusals without retrying" do
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      read_only_url = "https://api.getgist.com/ideas/42/issues/7"
      denied_url = "https://api.getgist.com/ideas/43/issues/7"
      payload = { "sync" => true, "confirm" => true }
      read_only_error = {
        "errors" => [{ "code" => "action_forbidden", "message" => "This API key is read only" }]
      }
      forbidden = {
        "errors" => [{ "code" => "action_forbidden", "message" => "Feedback access denied" }]
      }
      stub_request(:patch, read_only_url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer sk-gist-read-only", "Content-Type" => "application/json" }
        )
        .to_return(status: 403, body: JSON.generate(read_only_error))
      stub_request(:patch, denied_url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 403, body: JSON.generate(forbidden))

      expect { readonly.idea_issues.update(42, 7, sync: true, confirm: true) }
        .to raise_error(GistAPI::PermissionError) do |error|
          expect(error.status).to eq(403)
          expect(error.code).to eq("action_forbidden")
          expect(error.message).to eq("This API key is read only")
        end
      expect { client.idea_issues.update(43, 7, sync: true, confirm: true) }
        .to raise_error(GistAPI::PermissionError) do |error|
          expect(error.status).to eq(403)
          expect(error.code).to eq("action_forbidden")
          expect(error.message).to eq("Feedback access denied")
        end
      expect(
        a_request(:patch, read_only_url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer sk-gist-read-only", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
      expect(
        a_request(:patch, denied_url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.twice
    end
  end

  describe "#refresh" do
    it "posts no attributes and returns the whole updated list result" do
      url = "https://api.getgist.com/ideas/42/issues/7/refresh"
      stub_request(:post, url)
        .with(headers: { "Authorization" => "Bearer tok" })
        .to_return(status: 200, body: JSON.generate(updated_list))

      result = client.idea_issues.refresh(42, 7)

      expect(result).to eq(updated_list)
      expect(result["providers"]).to eq([provider_summary])
      expect(result["github_destination"]).to eq(github_destination)
      expect(result["jira_destination"]).to eq(jira_destination)
      expect(result["extra"]).to eq("kept")
      expect(result).not_to be_a(GistAPI::List)
      expect(result).not_to respond_to(:next_page)
      expect(
        a_request(:post, url).with do |request|
          request.body.to_s.empty? &&
            !request.headers.key?("Content-Type") &&
            request.headers["Authorization"] == "Bearer tok" &&
            request.uri.query.nil?
        end
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end

    it "makes one POST and surfaces provider 503 without retry" do
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      url = "https://api.getgist.com/ideas/42/issues/8/refresh"
      unavailable = {
        "errors" => [
          { "code" => "service_unavailable", "message" => "The issue provider is temporarily unavailable" }
        ]
      }
      stub_request(:post, url).to_return(status: 503, body: JSON.generate(unavailable))

      expect { retrying.idea_issues.refresh(42, 8) }
        .to raise_error(GistAPI::ServerError) do |error|
          expect(error.status).to eq(503)
          expect(error.code).to eq("service_unavailable")
          expect(error.message).to eq("The issue provider is temporarily unavailable")
        end
      expect(
        a_request(:post, url).with do |request|
          request.body.to_s.empty? && !request.headers.key?("Content-Type")
        end
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end
  end

  describe "#status_event" do
    it "posts the caller event and returns the whole accepted body" do
      provider = GistAPI::Client.new(access_token: "oauth-provider-27")
      url = "https://api.getgist.com/ideas/42/issues/7/status"
      payload = {
        "delivery_id" => "123e4567-e89b-12d3-a456-426614174000",
        "timestamp" => 1_800_000_000,
        "external_id" => "ext-7",
        "state_type" => "completed"
      }
      body = { "accepted" => true, "detail" => "kept" }
      stub_request(:post, url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer oauth-provider-27", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate(body))

      result = provider.idea_issues.status_event(
        42, 7,
        delivery_id: "123e4567-e89b-12d3-a456-426614174000", timestamp: 1_800_000_000,
        external_id: "ext-7", state_type: "completed"
      )

      expect(result).to eq(body)
      expect(result["accepted"]).to be(true)
      expect(result["detail"]).to eq("kept")
      expect(result).not_to be_a(GistAPI::List)
      expect(result).not_to respond_to(:next_page)
      expect(
        a_request(:post, url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer oauth-provider-27", "Content-Type" => "application/json" }
        )
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end

    it "preserves fixed delivery input for duplicates and separates workspace, other OAuth and matching grants" do
      provider = GistAPI::Client.new(access_token: "oauth-provider-27")
      other = GistAPI::Client.new(access_token: "oauth-other-app")
      accepted_url = "https://api.getgist.com/ideas/42/issues/7/status"
      workspace_url = "https://api.getgist.com/ideas/43/issues/7/status"
      other_url = "https://api.getgist.com/ideas/44/issues/7/status"
      attrs = {
        delivery_id: "123e4567-e89b-12d3-a456-426614174000",
        timestamp: 1_800_000_000,
        external_id: "ext-7",
        state_type: "completed"
      }
      original = attrs.dup
      payload = {
        "delivery_id" => "123e4567-e89b-12d3-a456-426614174000",
        "timestamp" => 1_800_000_000,
        "external_id" => "ext-7",
        "state_type" => "completed"
      }
      forbidden = {
        "errors" => [{ "code" => "action_forbidden", "message" => "Feedback access denied" }]
      }
      stub_request(:post, accepted_url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer oauth-provider-27", "Content-Type" => "application/json" }
        )
        .to_return(status: 200, body: JSON.generate("accepted" => true))
      stub_request(:post, workspace_url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 403, body: JSON.generate(forbidden))
      stub_request(:post, other_url)
        .with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer oauth-other-app", "Content-Type" => "application/json" }
        )
        .to_return(status: 403, body: JSON.generate(forbidden))

      expect(provider.idea_issues.status_event(42, 7, attrs)).to eq("accepted" => true)
      expect(provider.idea_issues.status_event(42, 7, attrs)).to eq("accepted" => true)
      expect { client.idea_issues.status_event(43, 7, attrs) }
        .to raise_error(GistAPI::PermissionError) do |error|
          expect(error.status).to eq(403)
          expect(error.code).to eq("action_forbidden")
          expect(error.message).to eq("Feedback access denied")
        end
      expect { other.idea_issues.status_event(44, 7, attrs) }
        .to raise_error(GistAPI::PermissionError) do |error|
          expect(error.status).to eq(403)
          expect(error.code).to eq("action_forbidden")
          expect(error.message).to eq("Feedback access denied")
        end
      expect(attrs).to eq(original)
      expect(
        a_request(:post, accepted_url).with(
          body: JSON.generate(payload),
          headers: { "Authorization" => "Bearer oauth-provider-27", "Content-Type" => "application/json" }
        )
      ).to have_been_made.twice
      [
        [workspace_url, "Bearer tok"],
        [other_url, "Bearer oauth-other-app"]
      ].each do |url, auth|
        expect(
          a_request(:post, url).with(
            body: JSON.generate(payload),
            headers: { "Authorization" => auth, "Content-Type" => "application/json" }
          )
        ).to have_been_made.once
      end
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(4)
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end
  end

  describe "#unlink" do
    it "sends confirm in the DELETE JSON body and returns the whole updated list result" do
      url = "https://api.getgist.com/ideas/42/issues/7"
      payload = { "confirm" => true }
      headers = { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
      stub_request(:delete, url)
        .with(body: JSON.generate(payload), headers: headers)
        .to_return(status: 200, body: JSON.generate(updated_list))

      result = client.idea_issues.unlink(42, 7, confirm: true)

      expect(result).to eq(updated_list)
      expect(result["providers"]).to eq([provider_summary])
      expect(result["github_destination"]).to eq(github_destination)
      expect(result["jira_destination"]).to eq(jira_destination)
      expect(result["extra"]).to eq("kept")
      expect(result).not_to be_a(GistAPI::List)
      expect(result).not_to respond_to(:next_page)
      expect(
        a_request(:delete, url).with do |request|
          request.body == JSON.generate(payload) &&
            request.headers["Authorization"] == "Bearer tok" &&
            request.headers["Content-Type"] == "application/json" &&
            request.uri.query.nil?
        end
      ).to have_been_made.once
      expect(a_request(:delete, %r{\Ahttps://api\.getgist\.com/ideas/42/issues/7\?}))
        .not_to have_been_made
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end

    it "keeps confirmation in the DELETE body and surfaces server validation without local inference" do
      url = "https://api.getgist.com/ideas/42/issues/8"
      omitted_url = "https://api.getgist.com/ideas/42/issues/9"
      attrs = { "confirm" => false }
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }]
      }
      stub_request(:delete, url)
        .with(
          body: JSON.generate("confirm" => false),
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 422, body: JSON.generate(invalid))
      stub_request(:delete, omitted_url)
        .with(
          body: "{}",
          headers: { "Authorization" => "Bearer tok", "Content-Type" => "application/json" }
        )
        .to_return(status: 422, body: JSON.generate(invalid))

      expect { client.idea_issues.unlink(42, 8, attrs) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("invalid_record")
          expect(error.message).to eq("Invalid Feedback parameters")
        end
      expect { client.idea_issues.unlink(42, 9) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("invalid_record")
          expect(error.message).to eq("Invalid Feedback parameters")
        end
      expect(attrs).to eq("confirm" => false)
      expect(
        a_request(:delete, url).with do |request|
          request.body == JSON.generate("confirm" => false) &&
            request.headers["Authorization"] == "Bearer tok" &&
            request.headers["Content-Type"] == "application/json" &&
            request.uri.query.nil?
        end
      ).to have_been_made.once
      expect(
        a_request(:delete, omitted_url).with do |request|
          request.body == "{}" &&
            request.headers["Authorization"] == "Bearer tok" &&
            request.headers["Content-Type"] == "application/json" &&
            request.uri.query.nil?
        end
      ).to have_been_made.once
      expect(a_request(:delete, %r{\Ahttps://api\.getgist\.com/ideas/42/issues/(8|9)\?}))
        .not_to have_been_made
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.twice
    end
  end

  describe "sync, refresh, event and unlink validation, permissions and retries" do
    it "rejects invalid ids and non-hash attributes before any request" do
      event = {
        delivery_id: "123e4567-e89b-12d3-a456-426614174000",
        timestamp: 1_800_000_000,
        external_id: "ext-7",
        state_type: "completed"
      }
      [nil, "", " ", ".", ".."].each do |invalid|
        required = [nil, "", " "].include?(invalid)
        idea_message = required ? "idea_id is required" : "idea_id is invalid"
        issue_message = required ? "issue_id is required" : "issue_id is invalid"
        expect { client.idea_issues.update(invalid, 7, sync: false, confirm: true) }
          .to raise_error(ArgumentError, idea_message)
        expect { client.idea_issues.refresh(invalid, 7) }.to raise_error(ArgumentError, idea_message)
        expect { client.idea_issues.status_event(invalid, 7, event) }
          .to raise_error(ArgumentError, idea_message)
        expect { client.idea_issues.unlink(invalid, 7, confirm: true) }
          .to raise_error(ArgumentError, idea_message)
        expect { client.idea_issues.update(42, invalid, sync: false, confirm: true) }
          .to raise_error(ArgumentError, issue_message)
        expect { client.idea_issues.refresh(42, invalid) }
          .to raise_error(ArgumentError, issue_message)
        expect { client.idea_issues.status_event(42, invalid, event) }
          .to raise_error(ArgumentError, issue_message)
        expect { client.idea_issues.unlink(42, invalid, confirm: true) }
          .to raise_error(ArgumentError, issue_message)
      end
      expect { client.idea_issues.update(".", ".", sync: false, confirm: true) }
        .to raise_error(ArgumentError, "idea_id is invalid")
      expect { client.idea_issues.update(42, 7, "bad") }
        .to raise_error(ArgumentError, "attributes must be a Hash")
      expect { client.idea_issues.status_event(42, 7, "bad") }
        .to raise_error(ArgumentError, "attributes must be a Hash")
      expect { client.idea_issues.unlink(42, 7, "bad") }
        .to raise_error(ArgumentError, "attributes must be a Hash")
      expect { client.idea_issues.refresh(42, 7, confirm: true) }.to raise_error(ArgumentError)
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end

    it "percent-encodes idea and issue path segments once for every mutation" do
      idea = "proj/42 +@"
      issue = "7.8/x"
      idea_segment = "proj%2F42%20%2B%40"
      issue_segment = "7%2E8%2Fx"
      base = "https://api.getgist.com/ideas/#{idea_segment}/issues/#{issue_segment}"
      update_body = { "sync" => false, "confirm" => true }
      unlink_body = { "confirm" => true }
      event_body = {
        "delivery_id" => "123e4567-e89b-12d3-a456-426614174000",
        "timestamp" => 1_800_000_000,
        "external_id" => "ext-7",
        "state_type" => "completed"
      }
      stub_request(:patch, base)
        .with(body: JSON.generate(update_body))
        .to_return(status: 200, body: JSON.generate("issues" => []))
      stub_request(:post, "#{base}/refresh")
        .to_return(status: 200, body: JSON.generate("issues" => []))
      stub_request(:post, "#{base}/status")
        .with(body: JSON.generate(event_body))
        .to_return(status: 200, body: JSON.generate("accepted" => true))
      stub_request(:delete, base)
        .with(body: JSON.generate(unlink_body))
        .to_return(status: 200, body: JSON.generate("issues" => []))

      expect(client.idea_issues.update(idea, issue, sync: false, confirm: true)).to eq("issues" => [])
      expect(client.idea_issues.refresh(idea, issue)).to eq("issues" => [])
      expect(
        client.idea_issues.status_event(
          idea, issue,
          delivery_id: "123e4567-e89b-12d3-a456-426614174000", timestamp: 1_800_000_000,
          external_id: "ext-7", state_type: "completed"
        )
      ).to eq("accepted" => true)
      expect(client.idea_issues.unlink(idea, issue, confirm: true)).to eq("issues" => [])
      [
        [:patch, base], [:post, "#{base}/refresh"], [:post, "#{base}/status"], [:delete, base]
      ].each do |method, url|
        expect(a_request(method, url)).to have_been_made.once
      end
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(4)
    end

    it "merges positional attributes with keyword overrides without mutating caller maps" do
      update_attrs = { "sync" => true, "confirm" => false }
      event_attrs = {
        "delivery_id" => "old-id",
        "timestamp" => 1,
        "external_id" => "ext-7",
        "state_type" => "completed"
      }
      unlink_attrs = { "confirm" => false }
      update_url = "https://api.getgist.com/ideas/42/issues/7"
      event_url = "https://api.getgist.com/ideas/42/issues/7/status"
      unlink_url = "https://api.getgist.com/ideas/42/issues/8"
      update_body = { "sync" => false, "confirm" => true }
      event_body = {
        "delivery_id" => "123e4567-e89b-12d3-a456-426614174000",
        "timestamp" => 1_800_000_000,
        "external_id" => "ext-7",
        "state_type" => "completed"
      }
      unlink_body = { "confirm" => true }
      stub_request(:patch, update_url)
        .with(body: JSON.generate(update_body))
        .to_return(status: 200, body: JSON.generate("issues" => []))
      stub_request(:post, event_url)
        .with(body: JSON.generate(event_body))
        .to_return(status: 200, body: JSON.generate("accepted" => true))
      stub_request(:delete, unlink_url)
        .with(body: JSON.generate(unlink_body))
        .to_return(status: 200, body: JSON.generate("issues" => []))

      expect(client.idea_issues.update(42, 7, update_attrs, sync: false, confirm: true))
        .to eq("issues" => [])
      expect(
        client.idea_issues.status_event(
          42, 7, event_attrs, delivery_id: "123e4567-e89b-12d3-a456-426614174000", timestamp: 1_800_000_000
        )
      ).to eq("accepted" => true)
      expect(client.idea_issues.unlink(42, 8, unlink_attrs, confirm: true)).to eq("issues" => [])
      expect(update_attrs).to eq("sync" => true, "confirm" => false)
      expect(event_attrs).to eq(
        "delivery_id" => "old-id", "timestamp" => 1, "external_id" => "ext-7", "state_type" => "completed"
      )
      expect(unlink_attrs).to eq("confirm" => false)
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(3)
    end

    it "maps read-only, permission, validation, not-found, conflict and HTTP 200 failures" do
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      provider = GistAPI::Client.new(access_token: "oauth-provider-27")
      oauth_write = GistAPI::Client.new(access_token: "oauth-write-ideas")
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      readonly_error = {
        "errors" => [{ "code" => "action_forbidden", "message" => "This API key is read only" }]
      }
      forbidden = {
        "errors" => [{ "code" => "action_forbidden", "message" => "Feedback access denied" }]
      }
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid Feedback parameters" }]
      }
      conflict = {
        "errors" => [
          {
            "code" => "not_valid", "field" => "issue", "value" => nil,
            "message" => "Check the linked issues and request ID"
          }
        ]
      }
      not_found = {
        "errors" => [
          { "code" => "not_found", "field" => nil, "value" => nil, "message" => "Couldn't find Idea_issue" }
        ]
      }
      shared_errors = { "errors" => ["Something went wrong. Please try again later."] }
      valid_event = {
        "delivery_id" => "123e4567-e89b-12d3-a456-426614174000",
        "timestamp" => 1_800_000_000,
        "external_id" => "ext-7",
        "state_type" => "completed"
      }
      invalid_update_attrs = { sync: "no", confirm: false }
      invalid_update_body = { "sync" => "no", "confirm" => false }
      invalid_event_attrs = {
        delivery_id: "not-a-uuid", timestamp: "now", external_id: "ext-7", state_type: "completed"
      }
      invalid_event_body = {
        "delivery_id" => "not-a-uuid", "timestamp" => "now", "external_id" => "ext-7",
        "state_type" => "completed"
      }
      refresh_url = "https://api.getgist.com/ideas/42/issues/7/refresh"
      unlink_url = "https://api.getgist.com/ideas/42/issues/7"
      oauth_refresh_url = "https://api.getgist.com/ideas/43/issues/7/refresh"
      update_url = "https://api.getgist.com/ideas/44/issues/7"
      invalid_event_url = "https://api.getgist.com/ideas/45/issues/7/status"
      conflict_url = "https://api.getgist.com/ideas/46/issues/7/refresh"
      missing_url = "https://api.getgist.com/ideas/47/issues/7/refresh"
      update_error_200_url = "https://api.getgist.com/ideas/48/issues/7"
      event_error_200_url = "https://api.getgist.com/ideas/49/issues/7/status"
      stub_request(:post, refresh_url)
        .with(headers: { "Authorization" => "Bearer sk-gist-read-only" })
        .to_return(status: 403, body: JSON.generate(readonly_error))
      stub_request(:delete, unlink_url)
        .with(
          body: JSON.generate("confirm" => true),
          headers: { "Authorization" => "Bearer sk-gist-read-only" }
        )
        .to_return(status: 403, body: JSON.generate(readonly_error))
      stub_request(:post, oauth_refresh_url)
        .with(headers: { "Authorization" => "Bearer oauth-write-ideas" })
        .to_return(status: 403, body: JSON.generate(forbidden))
      stub_request(:patch, update_url)
        .with(body: JSON.generate(invalid_update_body))
        .to_return(status: 422, body: JSON.generate(invalid))
      stub_request(:post, invalid_event_url)
        .with(body: JSON.generate(invalid_event_body))
        .to_return(status: 422, body: JSON.generate(invalid))
      stub_request(:post, conflict_url).to_return(status: 409, body: JSON.generate(conflict))
      stub_request(:post, missing_url).to_return(status: 404, body: JSON.generate(not_found))
      stub_request(:patch, update_error_200_url)
        .with(body: JSON.generate("sync" => false, "confirm" => true))
        .to_return(status: 200, body: JSON.generate(shared_errors))
      stub_request(:post, event_error_200_url)
        .with(body: JSON.generate(valid_event))
        .to_return(status: 200, body: JSON.generate(shared_errors))

      expect { readonly.idea_issues.refresh(42, 7) }
        .to raise_error(GistAPI::PermissionError) do |error|
          expect(error.status).to eq(403)
          expect(error.code).to eq("action_forbidden")
          expect(error.message).to eq("This API key is read only")
        end
      expect { readonly.idea_issues.unlink(42, 7, confirm: true) }
        .to raise_error(GistAPI::PermissionError) do |error|
          expect(error.status).to eq(403)
          expect(error.code).to eq("action_forbidden")
          expect(error.message).to eq("This API key is read only")
        end
      expect { oauth_write.idea_issues.refresh(43, 7) }
        .to raise_error(GistAPI::PermissionError) do |error|
          expect(error.status).to eq(403)
          expect(error.code).to eq("action_forbidden")
          expect(error.message).to eq("Feedback access denied")
        end
      expect { client.idea_issues.update(44, 7, invalid_update_attrs) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("invalid_record")
          expect(error.message).to eq("Invalid Feedback parameters")
        end
      expect(invalid_update_attrs).to eq(sync: "no", confirm: false)
      expect { provider.idea_issues.status_event(45, 7, invalid_event_attrs) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("invalid_record")
          expect(error.message).to eq("Invalid Feedback parameters")
        end
      expect(invalid_event_attrs).to eq(
        delivery_id: "not-a-uuid", timestamp: "now", external_id: "ext-7", state_type: "completed"
      )
      expect { retrying.idea_issues.refresh(46, 7) }
        .to raise_error(GistAPI::ApiError) do |error|
          expect(error.class).to eq(GistAPI::ApiError)
          expect(error.status).to eq(409)
          expect(error.code).to eq("not_valid")
          expect(error.message).to eq("Check the linked issues and request ID")
        end
      expect { client.idea_issues.refresh(47, 7) }
        .to raise_error(GistAPI::NotFoundError) do |error|
          expect(error.status).to eq(404)
          expect(error.code).to eq("not_found")
          expect(error.message).to eq("Couldn't find Idea_issue")
        end
      expect { client.idea_issues.update(48, 7, sync: false, confirm: true) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(200)
          expect(error.message).to eq("Something went wrong. Please try again later.")
        end
      expect { provider.idea_issues.status_event(49, 7, valid_event) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(200)
          expect(error.message).to eq("Something went wrong. Please try again later.")
        end
      [
        [:post, refresh_url], [:delete, unlink_url], [:post, oauth_refresh_url], [:patch, update_url],
        [:post, invalid_event_url], [:post, conflict_url], [:post, missing_url],
        [:patch, update_error_200_url], [:post, event_error_200_url]
      ].each do |method, url|
        expect(a_request(method, url)).to have_been_made.once
      end
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(9)
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end

    it "retries 429 writes with identical bodies and never replays uncertain writes" do
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      provider_retrying = GistAPI::Client.new(access_token: "oauth-provider-27", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      update_url = "https://api.getgist.com/ideas/42/issues/7"
      refresh_url = "https://api.getgist.com/ideas/42/issues/7/refresh"
      event_url = "https://api.getgist.com/ideas/42/issues/7/status"
      unlink_url = "https://api.getgist.com/ideas/42/issues/8"
      update_body = { "sync" => false, "confirm" => true }
      event_attrs = {
        delivery_id: "123e4567-e89b-12d3-a456-426614174000",
        timestamp: 1_800_000_000,
        external_id: "ext-7",
        state_type: "completed"
      }
      event_body = {
        "delivery_id" => "123e4567-e89b-12d3-a456-426614174000",
        "timestamp" => 1_800_000_000,
        "external_id" => "ext-7",
        "state_type" => "completed"
      }
      unlink_body = { "confirm" => true }
      rate_limit = { "message" => "Too many requests" }
      unavailable = { "status" => "error", "errors" => "Unavailable" }
      stub_request(:patch, update_url)
        .with(body: JSON.generate(update_body))
        .to_return(status: 429, body: JSON.generate(rate_limit))
        .then.to_return(status: 200, body: JSON.generate(updated_list))
      stub_request(:post, refresh_url)
        .to_return(status: 429, body: JSON.generate(rate_limit))
        .then.to_return(status: 200, body: JSON.generate(updated_list))
      stub_request(:post, event_url)
        .with(body: JSON.generate(event_body))
        .to_return(status: 429, body: JSON.generate(rate_limit))
        .then.to_return(status: 200, body: JSON.generate("accepted" => true))
      stub_request(:delete, unlink_url)
        .with(body: JSON.generate(unlink_body))
        .to_return(status: 429, body: JSON.generate(rate_limit))
        .then.to_return(status: 200, body: JSON.generate(updated_list))
      failed_update_url = "https://api.getgist.com/ideas/42/issues/9"
      failed_update_body = { "sync" => true, "confirm" => true }
      stub_request(:patch, failed_update_url)
        .with(body: JSON.generate(failed_update_body))
        .to_return(status: 503, body: JSON.generate(unavailable))
      timeout_refresh_url = "https://api.getgist.com/ideas/42/issues/9/refresh"
      stub_request(:post, timeout_refresh_url).to_raise(Net::ReadTimeout)
      failed_event_url = "https://api.getgist.com/ideas/42/issues/9/status"
      stub_request(:post, failed_event_url)
        .with(body: JSON.generate(event_body.merge("external_id" => "ext-9")))
        .to_return(status: 503, body: JSON.generate(unavailable))
      timeout_unlink_url = "https://api.getgist.com/ideas/42/issues/10"
      stub_request(:delete, timeout_unlink_url)
        .with(body: JSON.generate(unlink_body))
        .to_raise(Net::ReadTimeout)

      expect(retrying.idea_issues.update(42, 7, sync: false, confirm: true)).to eq(updated_list)
      expect(retrying.idea_issues.refresh(42, 7)).to eq(updated_list)
      expect(provider_retrying.idea_issues.status_event(42, 7, event_attrs)).to eq("accepted" => true)
      expect(retrying.idea_issues.unlink(42, 8, confirm: true)).to eq(updated_list)
      expect(event_attrs).to eq(
        delivery_id: "123e4567-e89b-12d3-a456-426614174000",
        timestamp: 1_800_000_000,
        external_id: "ext-7",
        state_type: "completed"
      )
      expect { retrying.idea_issues.update(42, 9, sync: true, confirm: true) }
        .to raise_error(GistAPI::ServerError) do |error|
          expect(error.status).to eq(503)
          expect(error.message).to eq("Unavailable")
        end
      expect { retrying.idea_issues.refresh(42, 9) }
        .to raise_error(GistAPI::ConnectionError) do |error|
          expect(error.cause).to be_a(Net::ReadTimeout)
        end
      expect { provider_retrying.idea_issues.status_event(42, 9, event_attrs.merge(external_id: "ext-9")) }
        .to raise_error(GistAPI::ServerError) do |error|
          expect(error.status).to eq(503)
          expect(error.message).to eq("Unavailable")
        end
      expect { retrying.idea_issues.unlink(42, 10, confirm: true) }
        .to raise_error(GistAPI::ConnectionError) do |error|
          expect(error.cause).to be_a(Net::ReadTimeout)
        end
      expect(
        a_request(:patch, update_url).with(body: JSON.generate(update_body))
      ).to have_been_made.twice
      expect(a_request(:post, refresh_url)).to have_been_made.twice
      expect(
        a_request(:post, event_url).with(body: JSON.generate(event_body))
      ).to have_been_made.twice
      expect(
        a_request(:delete, unlink_url).with(body: JSON.generate(unlink_body))
      ).to have_been_made.twice
      expect(
        a_request(:patch, failed_update_url).with(body: JSON.generate(failed_update_body))
      ).to have_been_made.once
      expect(a_request(:post, timeout_refresh_url)).to have_been_made.once
      expect(
        a_request(:post, failed_event_url)
          .with(body: JSON.generate(event_body.merge("external_id" => "ext-9")))
      ).to have_been_made.once
      expect(
        a_request(:delete, timeout_unlink_url).with(body: JSON.generate(unlink_body))
      ).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
    end
  end
end
