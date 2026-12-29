# frozen_string_literal: true

module GistAPI
  class Client
    DEFAULT_BASE_URL = "https://api.getgist.com"

    attr_reader :base_url,
                :contacts,
                :conversations,
                :events,
                :tags,
                :subscription_types,
                :segments,
                :forms,
                :campaigns,
                :teams,
                :teammates,
                :companies,
                :company_properties,
                :contact_notes,
                :company_notes,
                :pipelines,
                :stages,
                :deals,
                :articles,
                :collections,
                :help_center,
                :article_redirects,
                :ideas,
                :idea_issues,
                :insights,
                :boards,
                :roadmap,
                :posts,
                :ticket_types,
                :ticket_states,
                :tickets,
                :assets,
                :news_centers,
                :news_items,
                :ecommerce

    def initialize(access_token:, base_url: DEFAULT_BASE_URL, open_timeout: 5, read_timeout: 30, max_retries: 2)
      token = normalize_token(access_token)
      @base_url = normalize_base_url(base_url)
      validate_options!(open_timeout, read_timeout, max_retries)
      @transport = Transport.new(
        access_token: token, base_url: @base_url, open_timeout: open_timeout,
        read_timeout: read_timeout, max_retries: max_retries
      )
      build_resources
    end

    def inspect
      "#<#{self.class} base_url=#{@base_url.inspect}>"
    end

    def token_info
      @transport.request(:get, "/token/info", expect: "workspace_id")
    end

    private

    def build_resources
      @contacts = Resources::Contacts.new(@transport)
      @conversations = Resources::Conversations.new(@transport)
      @events = Resources::Events.new(@transport)
      @tags = Resources::Tags.new(@transport)
      @subscription_types = Resources::SubscriptionTypes.new(@transport)
      @segments = Resources::Segments.new(@transport)
      @forms = Resources::Forms.new(@transport)
      @campaigns = Resources::Campaigns.new(@transport)
      @teams = Resources::Teams.new(@transport)
      @teammates = Resources::Teammates.new(@transport)
      build_crm_resources
      build_content_resources
      @ecommerce = Resources::Ecommerce.new(@transport)
    end

    def build_crm_resources
      @companies = Resources::Companies.new(@transport)
      @company_properties = Resources::CompanyProperties.new(@transport)
      @contact_notes = Resources::Notes.new(@transport, "contacts")
      @company_notes = Resources::Notes.new(@transport, "companies")
      @pipelines = Resources::Pipelines.new(@transport)
      @stages = Resources::Stages.new(@transport)
      @deals = Resources::Deals.new(@transport)
    end

    def build_content_resources
      @articles = Resources::Articles.new(@transport)
      @collections = Resources::Collections.new(@transport)
      @help_center = Resources::HelpCenter.new(@transport)
      @article_redirects = Resources::ArticleRedirects.new(@transport)
      @ideas = Resources::Ideas.new(@transport)
      @idea_issues = Resources::IdeaIssues.new(@transport)
      @insights = Resources::Insights.new(@transport)
      @boards = Resources::Boards.new(@transport)
      @roadmap = Resources::Roadmap.new(@transport)
      @posts = Resources::Posts.new(@transport)
      @ticket_types = Resources::TicketTypes.new(@transport)
      @ticket_states = Resources::TicketStates.new(@transport)
      @tickets = Resources::Tickets.new(@transport)
      @assets = Resources::Assets.new(@transport)
      @news_centers = Resources::NewsCenters.new(@transport)
      @news_items = Resources::NewsItems.new(@transport)
    end

    def normalize_token(access_token)
      token = access_token.to_s.scrub.strip.sub(/\Abearer\s+/i, "").strip
      raise ArgumentError, "access_token is required" if token.empty?
      raise ArgumentError, "access_token contains invalid characters" unless token.match?(/\A[\x21-\x7E]+\z/)

      token
    end

    def normalize_base_url(base_url)
      url = base_url.to_s.sub(%r{/+\z}, "")
      uri = URI.parse(url)
      valid = uri.is_a?(URI::HTTP) && !uri.host.to_s.empty? && %w[http https].include?(uri.scheme)
      raise ArgumentError, "base_url must be an http(s) URL" unless valid

      reject_unsafe_base_url!(uri)
      url
    rescue URI::InvalidURIError
      raise ArgumentError, "base_url must be an http(s) URL"
    end

    def reject_unsafe_base_url!(uri)
      return unless uri.userinfo || uri.query || uri.fragment

      raise ArgumentError, "base_url must be an http(s) URL without credentials, query or fragment"
    end

    def validate_options!(open_timeout, read_timeout, max_retries)
      validate_max_retries!(max_retries)
      validate_timeout!("open_timeout", open_timeout)
      validate_timeout!("read_timeout", read_timeout)
    end

    def validate_max_retries!(max_retries)
      return if max_retries.is_a?(Integer) && max_retries >= 0

      raise ArgumentError, "max_retries must be a non-negative Integer"
    end

    def validate_timeout!(name, value)
      return if value.is_a?(Numeric) && value.positive?

      raise ArgumentError, "#{name} must be a positive number"
    end
  end
end
