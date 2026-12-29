# frozen_string_literal: true

RSpec.describe GistAPI::Client do
  let(:client) { described_class.new(access_token: "tok") }

  describe "#initialize" do
    it "defaults base_url to the public API" do
      expect(described_class::DEFAULT_BASE_URL).to eq("https://api.getgist.com")
      expect(client.base_url).to eq("https://api.getgist.com")
    end

    it "raises ArgumentError for a nil token" do
      expect { described_class.new(access_token: nil) }
        .to raise_error(ArgumentError, "access_token is required")
    end

    it "raises ArgumentError for a blank token" do
      expect { described_class.new(access_token: "") }
        .to raise_error(ArgumentError, "access_token is required")
      expect { described_class.new(access_token: "   ") }
        .to raise_error(ArgumentError, "access_token is required")
    end

    it "normalizes tokens with or without a Bearer prefix" do
      ["tok", "Bearer tok", "bearer  tok"].each do |token|
        client = described_class.new(access_token: token)
        stub_request(:get, "https://api.getgist.com/teams").to_return(
          status: 200,
          body: JSON.generate("teams" => [])
        )

        client.teams.list

        expect(
          a_request(:get, "https://api.getgist.com/teams")
            .with(headers: { "Authorization" => "Bearer tok" })
        ).to have_been_made.once
        WebMock.reset!
      end
    end

    it "rejects tokens containing control characters without echoing them" do
      token = "secret-value\r\nX-Injected: evil"
      expect { described_class.new(access_token: token) }
        .to raise_error(ArgumentError, "access_token contains invalid characters") do |error|
        expect(error.message).not_to include("secret-value")
        expect(error.message).not_to include("Injected")
      end
    end

    it "strips a trailing slash from base_url" do
      expect(described_class.new(access_token: "tok", base_url: "https://example.test/").base_url)
        .to eq("https://example.test")
    end

    it "uses base_url with or without a trailing slash for requests" do
      ["https://example.test/", "https://example.test"].each do |base_url|
        client = described_class.new(access_token: "tok", base_url: base_url)
        stub_request(:get, "https://example.test/teams").to_return(
          status: 200,
          body: JSON.generate("teams" => [])
        )

        client.teams.list

        expect(a_request(:get, "https://example.test/teams")).to have_been_made.once
        WebMock.reset!
      end
    end

    it "rejects invalid base_url values" do
      expect { described_class.new(access_token: "tok", base_url: "ftp://x") }
        .to raise_error(ArgumentError, "base_url must be an http(s) URL")
      expect { described_class.new(access_token: "tok", base_url: "nope") }
        .to raise_error(ArgumentError, "base_url must be an http(s) URL")
    end

    it "rejects base_url with credentials, query or fragment" do
      message = "base_url must be an http(s) URL without credentials, query or fragment"
      ["https://u:p@x.test", "https://x.test?a=1", "https://x.test#f"].each do |base_url|
        expect { described_class.new(access_token: "tok", base_url: base_url) }
          .to raise_error(ArgumentError, message)
      end
    end

    it "rejects a negative max_retries" do
      expect { described_class.new(access_token: "tok", max_retries: -1) }.to raise_error(ArgumentError)
    end

    it "rejects non-integer max_retries" do
      expect { described_class.new(access_token: "tok", max_retries: "2") }.to raise_error(ArgumentError)
      expect { described_class.new(access_token: "tok", max_retries: 1.5) }.to raise_error(ArgumentError)
    end

    it "accepts zero max_retries" do
      expect(described_class.new(access_token: "tok", max_retries: 0).base_url).to eq("https://api.getgist.com")
    end

    it "rejects non-positive or non-numeric timeouts" do
      expect { described_class.new(access_token: "tok", open_timeout: 0) }.to raise_error(ArgumentError)
      expect { described_class.new(access_token: "tok", open_timeout: -1) }.to raise_error(ArgumentError)
      expect { described_class.new(access_token: "tok", open_timeout: "5") }.to raise_error(ArgumentError)
      expect { described_class.new(access_token: "tok", read_timeout: 0) }.to raise_error(ArgumentError)
      expect { described_class.new(access_token: "tok", read_timeout: -1) }.to raise_error(ArgumentError)
      expect { described_class.new(access_token: "tok", read_timeout: "5") }.to raise_error(ArgumentError)
    end
  end

  describe "#inspect" do
    it "does not include the access token" do
      expect(client.inspect).to eq("#<GistAPI::Client base_url=\"https://api.getgist.com\">")
      expect(client.inspect).not_to include("tok")
    end

    it "shows a custom base_url" do
      client = described_class.new(access_token: "tok", base_url: "https://example.test")

      expect(client.inspect).to eq("#<GistAPI::Client base_url=\"https://example.test\">")
    end

    it "does not expose a token reader" do
      expect(client).not_to respond_to(:access_token)
      expect(client).not_to respond_to(:token)
    end
  end

  describe "#token_info" do
    it "GETs /token/info and returns the whole body" do
      body = { "workspace_id" => "abc", "token_type" => "api_key", "expires_in" => 0 }
      stub_request(:get, "https://api.getgist.com/token/info").to_return(
        status: 200,
        body: JSON.generate(body)
      )

      result = client.token_info

      expect(result).to eq(body)
      expect(a_request(:get, "https://api.getgist.com/token/info")).to have_been_made.once
    end

    it "raises UnprocessableEntityError for an HTTP 200 errors body" do
      stub_request(:get, "https://api.getgist.com/token/info").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect { client.token_info }.to raise_error(GistAPI::UnprocessableEntityError)
      expect(a_request(:get, "https://api.getgist.com/token/info")).to have_been_made.once
    end
  end

  describe "requests" do
    it "sends Accept and User-Agent headers and no Content-Type on GET" do
      url = "https://api.getgist.com/teams"
      stub_request(:get, url).to_return(status: 200, body: JSON.generate("teams" => []))

      client.teams.list

      headers = {
        "Accept" => "application/json",
        "User-Agent" => %r{\Agist_api/#{Regexp.escape(GistAPI::VERSION)} ruby/}
      }
      expect(a_request(:get, url).with(headers: headers)).to have_been_made.once
      expect(
        a_request(:get, url).with { |request| !request.headers.key?("Content-Type") }
      ).to have_been_made.once
    end
  end

  describe "resource readers" do
    it "exposes each resource built once" do
      expected = {
        contacts: GistAPI::Resources::Contacts,
        conversations: GistAPI::Resources::Conversations,
        events: GistAPI::Resources::Events,
        tags: GistAPI::Resources::Tags,
        subscription_types: GistAPI::Resources::SubscriptionTypes,
        segments: GistAPI::Resources::Segments,
        forms: GistAPI::Resources::Forms,
        campaigns: GistAPI::Resources::Campaigns,
        teams: GistAPI::Resources::Teams,
        teammates: GistAPI::Resources::Teammates
      }
      expected.each do |reader, klass|
        resource = client.public_send(reader)

        expect(resource).to be_a(klass)
        expect(resource).to be_a(GistAPI::Resources::Base)
        expect(client.public_send(reader)).to equal(resource)
      end
    end
  end

  describe "resource readers" do
    it "exposes every resource" do
      expected = {
        companies: GistAPI::Resources::Companies,
        company_properties: GistAPI::Resources::CompanyProperties,
        contact_notes: GistAPI::Resources::Notes,
        company_notes: GistAPI::Resources::Notes,
        pipelines: GistAPI::Resources::Pipelines,
        stages: GistAPI::Resources::Stages,
        deals: GistAPI::Resources::Deals,
        articles: GistAPI::Resources::Articles,
        collections: GistAPI::Resources::Collections,
        help_center: GistAPI::Resources::HelpCenter,
        article_redirects: GistAPI::Resources::ArticleRedirects,
        ideas: GistAPI::Resources::Ideas,
        idea_issues: GistAPI::Resources::IdeaIssues,
        insights: GistAPI::Resources::Insights,
        boards: GistAPI::Resources::Boards,
        roadmap: GistAPI::Resources::Roadmap,
        posts: GistAPI::Resources::Posts,
        ticket_types: GistAPI::Resources::TicketTypes,
        ticket_states: GistAPI::Resources::TicketStates,
        tickets: GistAPI::Resources::Tickets,
        assets: GistAPI::Resources::Assets,
        news_centers: GistAPI::Resources::NewsCenters,
        news_items: GistAPI::Resources::NewsItems,
        ecommerce: GistAPI::Resources::Ecommerce
      }
      expected.each do |reader, klass|
        expect(client.public_send(reader)).to be_instance_of(klass)
      end
    end

    it "exposes the seven ecommerce resources under client.ecommerce" do
      expected = {
        stores: GistAPI::Resources::EcommerceStores,
        customers: GistAPI::Resources::EcommerceCustomers,
        orders: GistAPI::Resources::EcommerceOrders,
        products: GistAPI::Resources::EcommerceProducts,
        variants: GistAPI::Resources::EcommerceVariants,
        categories: GistAPI::Resources::EcommerceCategories,
        carts: GistAPI::Resources::EcommerceCarts
      }
      expected.each do |reader, klass|
        expect(client.ecommerce.public_send(reader)).to be_instance_of(klass)
      end
      expect(client.ecommerce.inspect).to eq("#<GistAPI::Resources::Ecommerce>")
    end
  end
end
