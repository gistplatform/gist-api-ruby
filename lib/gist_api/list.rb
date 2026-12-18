# frozen_string_literal: true

require "set"

module GistAPI
  class List
    include Enumerable

    def initialize(transport, body, records_key, method: :get, request_body: nil)
      @transport = transport
      @records_key = records_key
      @method = method
      @request_body = request_body
      @records = extract_records(body, records_key)
      @pages = extract_pages(body)
    end

    def each(&block)
      return enum_for(:each) unless block

      @records.each(&block)
    end

    def to_a
      @records.dup
    end

    def size
      @records.size
    end
    alias length size

    def empty?
      @records.empty?
    end

    def [](index)
      @records[index]
    end

    attr_reader :pages

    def next_page?
      link = @pages["next"]
      link.is_a?(String) && !link.empty?
    end

    def next_page
      return nil unless next_page?

      fetch_page(@pages["next"])
    end

    def auto_paging_each(&block)
      return enum_for(:auto_paging_each) unless block

      page = self
      fetched_links = Set.new
      loop do
        page.each(&block)
        break unless page.next_page?

        link = page.pages["next"]
        break if fetched_links.include?(link)

        fetched_links.add(link)
        page = fetch_page(link)
      end
      self
    end

    def inspect
      "#<#{self.class} size=#{size} next_page=#{next_page?}>"
    end

    private

    def fetch_page(link)
      body = @transport.follow_link(link, method: @method, body: @request_body, expect: @records_key)
      List.new(@transport, body, @records_key, method: @method, request_body: @request_body)
    end

    def extract_records(body, records_key)
      return [] unless body.is_a?(Hash)

      records = body[records_key]
      records.is_a?(Array) ? records : []
    end

    def extract_pages(body)
      return {} unless body.is_a?(Hash)
      return body["pages"] if body["pages"].is_a?(Hash)
      return body["page"] if body["page"].is_a?(Hash)

      {}
    end
  end
end
