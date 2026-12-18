# frozen_string_literal: true

RSpec.describe GistAPI::List do
  let(:transport) { double("transport") }

  describe "direct construction" do
    it "wraps the records array and behaves like a collection" do
      body = {
        "teams" => [
          { "id" => 1, "name" => "Support" },
          { "id" => 2, "name" => "Sales" }
        ]
      }
      list = described_class.new(transport, body, "teams")

      expect(list.size).to eq(2)
      expect(list.length).to eq(2)
      expect(list).not_to be_empty
      expect(list[0]).to eq("id" => 1, "name" => "Support")
      expect(list.to_a).to eq(body["teams"])
      expect(list.map { |team| team["id"] }).to eq([1, 2])
      expect(list.each).to be_a(Enumerator)
      expect(list.each.to_a).to eq(body["teams"])
    end

    it "returns a copy from to_a" do
      list = described_class.new(transport, { "teams" => [{ "id" => 1 }] }, "teams")

      copy = list.to_a
      copy << { "id" => 2 }

      expect(list.size).to eq(1)
      expect(list.to_a).to eq([{ "id" => 1 }])
    end

    it "treats a non-array records value as empty" do
      list = described_class.new(transport, { "teams" => {} }, "teams")

      expect(list).to be_empty
      expect(list.to_a).to eq([])
      expect(list.size).to eq(0)
      expect(list[0]).to be_nil
    end

    it "treats a non-hash body as empty" do
      expect(described_class.new(transport, nil, "teams")).to be_empty
      expect(described_class.new(transport, [], "teams")).to be_empty
    end

    it "reads pages from pages" do
      body = { "teams" => [], "pages" => { "next" => "https://api.getgist.com/teams?page=2" } }

      list = described_class.new(transport, body, "teams")

      expect(list.pages).to eq("next" => "https://api.getgist.com/teams?page=2")
      expect(list.next_page?).to be(true)
    end

    it "falls back to page for pagination metadata" do
      body = { "teams" => [], "pages" => nil, "page" => { "next" => "https://api.getgist.com/teams?page=2" } }

      list = described_class.new(transport, body, "teams")

      expect(list.pages).to eq("next" => "https://api.getgist.com/teams?page=2")
    end

    it "uses empty pages when pagination metadata is absent" do
      list = described_class.new(transport, { "teams" => [] }, "teams")

      expect(list.pages).to eq({})
      expect(list.next_page?).to be(false)
      expect(list.next_page).to be_nil
    end

    it "requires next to be a non-empty string for next_page?" do
      expect(described_class.new(transport, { "pages" => { "next" => "" } }, "teams").next_page?).to be(false)
      expect(described_class.new(transport, { "pages" => { "next" => 123 } }, "teams").next_page?).to be(false)
      expect(
        described_class.new(transport, { "pages" => { "next" => "https://api.getgist.com/teams?page=2" } }, "teams")
          .next_page?
      ).to be(true)
    end

    it "fetches next_page through transport.follow_link and keeps the records key" do
      link = "https://api.getgist.com/teams?page=2"
      current = described_class.new(
        transport,
        { "teams" => [{ "id" => 1 }], "pages" => { "next" => link } },
        "teams"
      )
      allow(transport).to receive(:follow_link)
        .with(link, method: :get, body: nil, expect: "teams")
        .and_return(
          "teams" => [{ "id" => 2 }],
          "pages" => {}
        )

      following = current.next_page

      expect(following).to be_a(described_class)
      expect(following.to_a).to eq([{ "id" => 2 }])
      expect(following.next_page?).to be(false)
    end

    it "passes the method and request body when following pages" do
      link = "https://api.getgist.com/teams?page=2"
      current = described_class.new(
        transport,
        { "teams" => [{ "id" => 1 }], "pages" => { "next" => link } },
        "teams",
        method: :post,
        request_body: { "a" => 1 }
      )
      allow(transport).to receive(:follow_link)
        .with(link, method: :post, body: { "a" => 1 }, expect: "teams")
        .and_return("teams" => [{ "id" => 2 }], "pages" => {})

      following = current.next_page

      expect(following.to_a).to eq([{ "id" => 2 }])
      expect(transport).to have_received(:follow_link)
        .with(link, method: :post, body: { "a" => 1 }, expect: "teams").once
    end

    it "inspects only size and next_page?" do
      body = {
        "teams" => [{ "name" => "Ada" }],
        "pages" => { "next" => "https://api.getgist.com/teams?page=2" }
      }
      list = described_class.new(transport, body, "teams")

      expect(list.inspect).to include("size=1")
      expect(list.inspect).to include("next_page=true")
      expect(list.inspect).not_to include("Ada")
    end

    describe "#auto_paging_each" do
      it "yields records from all pages in order" do
        page1 = {
          "teams" => [{ "id" => 1 }, { "id" => 2 }],
          "pages" => { "next" => "https://api.getgist.com/teams?page=2" }
        }
        page2 = {
          "teams" => [{ "id" => 3 }],
          "pages" => { "next" => "https://api.getgist.com/teams?page=3" }
        }
        page3 = {
          "teams" => [{ "id" => 4 }],
          "pages" => {}
        }
        allow(transport).to receive(:follow_link)
          .with("https://api.getgist.com/teams?page=2", method: :get, body: nil, expect: "teams")
          .and_return(page2)
        allow(transport).to receive(:follow_link)
          .with("https://api.getgist.com/teams?page=3", method: :get, body: nil, expect: "teams")
          .and_return(page3)

        list = described_class.new(transport, page1, "teams")
        seen = []
        list.auto_paging_each { |record| seen << record["id"] }

        expect(seen).to eq([1, 2, 3, 4])
      end

      it "returns an Enumerator without a block" do
        page1 = {
          "teams" => [{ "id" => 1 }],
          "pages" => { "next" => "https://api.getgist.com/teams?page=2" }
        }
        page2 = { "teams" => [{ "id" => 2 }], "pages" => {} }
        allow(transport).to receive(:follow_link)
          .with("https://api.getgist.com/teams?page=2", method: :get, body: nil, expect: "teams")
          .and_return(page2)

        list = described_class.new(transport, page1, "teams")

        expect(list.auto_paging_each).to be_a(Enumerator)
        expect(list.auto_paging_each.to_a).to eq([{ "id" => 1 }, { "id" => 2 }])
      end

      it "stops when the next link equals the link just fetched" do
        link = "https://api.getgist.com/teams?page=2"
        page1 = { "teams" => [{ "id" => 1 }], "pages" => { "next" => link } }
        page2 = { "teams" => [{ "id" => 2 }], "pages" => { "next" => link } }
        allow(transport).to receive(:follow_link)
          .with(link, method: :get, body: nil, expect: "teams").once.and_return(page2)

        list = described_class.new(transport, page1, "teams")
        records = list.auto_paging_each.to_a

        expect(records).to eq([{ "id" => 1 }, { "id" => 2 }])
      end
    end
  end

  describe "through client.teams.list" do
    let(:client) { GistAPI::Client.new(access_token: "tok") }

    it "lists a page of teams with pagination metadata" do
      stub_request(:get, "https://api.getgist.com/teams").to_return(
        status: 200,
        body: JSON.generate(
          "teams" => [{ "id" => 1, "name" => "Support" }],
          "pages" => { "next" => "https://api.getgist.com/teams?page=2" }
        )
      )

      list = client.teams.list

      expect(list).to be_a(described_class)
      expect(list.to_a).to eq([{ "id" => 1, "name" => "Support" }])
      expect(list.next_page?).to be(true)
    end

    it "handles an empty teams object" do
      stub_request(:get, "https://api.getgist.com/teams").to_return(
        status: 200,
        body: JSON.generate("teams" => {})
      )

      list = client.teams.list

      expect(list).to be_empty
      expect(list.to_a).to eq([])
      expect(list.next_page?).to be(false)
    end

    it "follows a page-mode next link" do
      page2_url = "https://api.getgist.com/teams?page=2"
      stub_request(:get, "https://api.getgist.com/teams").to_return(
        status: 200,
        body: JSON.generate("teams" => [{ "id" => 1 }], "pages" => { "next" => page2_url })
      )
      stub_request(:get, page2_url).to_return(
        status: 200,
        body: JSON.generate("teams" => [{ "id" => 2 }], "pages" => {})
      )

      page1 = client.teams.list
      page2 = page1.next_page

      expect(page2.to_a).to eq([{ "id" => 2 }])
      expect(page2.next_page?).to be(false)
      expect(page2.next_page).to be_nil
      expect(a_request(:get, page2_url)).to have_been_made.once
    end

    it "follows a cursor-mode next link with its query parameters" do
      page2_url = "https://api.getgist.com/teams?starting_after=abc&order_by=updated_at"
      stub_request(:get, "https://api.getgist.com/teams").to_return(
        status: 200,
        body: JSON.generate("teams" => [{ "id" => 1 }], "page" => { "next" => page2_url })
      )
      stub_request(:get, page2_url).to_return(
        status: 200,
        body: JSON.generate("teams" => [{ "id" => 2 }], "page" => {})
      )

      page2 = client.teams.list.next_page

      expect(page2.to_a).to eq([{ "id" => 2 }])
      expect(page2.next_page?).to be(false)
      expect(
        a_request(:get, "https://api.getgist.com/teams")
          .with(query: { "starting_after" => "abc", "order_by" => "updated_at" })
      ).to have_been_made.once
    end

    it "requests next links on another host against base_url" do
      stub_request(:get, "https://api.getgist.com/teams").to_return(
        status: 200,
        body: JSON.generate(
          "teams" => [{ "id" => 1 }],
          "pages" => { "next" => "https://evil.example/teams?page=2" }
        )
      )
      stub_request(:get, "https://api.getgist.com/teams?page=2").to_return(
        status: 200,
        body: JSON.generate("teams" => [{ "id" => 2 }], "pages" => {})
      )

      page2 = client.teams.list.next_page

      expect(page2.to_a).to eq([{ "id" => 2 }])
      expect(a_request(:get, "https://api.getgist.com/teams?page=2")).to have_been_made.once
      expect(a_request(:get, %r{\Ahttps://evil\.example/})).not_to have_been_made
    end

    it "auto-pages through three pages" do
      page2_url = "https://api.getgist.com/teams?page=2"
      page3_url = "https://api.getgist.com/teams?page=3"
      stub_request(:get, "https://api.getgist.com/teams").to_return(
        status: 200,
        body: JSON.generate("teams" => [{ "id" => 1 }], "pages" => { "next" => page2_url })
      )
      stub_request(:get, page2_url).to_return(
        status: 200,
        body: JSON.generate("teams" => [{ "id" => 2 }], "pages" => { "next" => page3_url })
      )
      stub_request(:get, page3_url).to_return(
        status: 200,
        body: JSON.generate("teams" => [{ "id" => 3 }], "pages" => {})
      )

      records = client.teams.list.auto_paging_each.to_a

      expect(records).to eq([{ "id" => 1 }, { "id" => 2 }, { "id" => 3 }])
      expect(a_request(:get, page2_url)).to have_been_made.once
      expect(a_request(:get, page3_url)).to have_been_made.once
    end

    it "stops auto-paging when a next link repeats earlier in the chain" do
      page_a = "https://api.getgist.com/teams?page=2"
      page_b = "https://api.getgist.com/teams?page=3"
      stub_request(:get, "https://api.getgist.com/teams").to_return(
        status: 200,
        body: JSON.generate("teams" => [{ "id" => 1 }], "pages" => { "next" => page_a })
      )
      stub_request(:get, page_a).to_return(
        status: 200,
        body: JSON.generate("teams" => [{ "id" => 2 }], "pages" => { "next" => page_b })
      )
      stub_request(:get, page_b).to_return(
        status: 200,
        body: JSON.generate("teams" => [{ "id" => 3 }], "pages" => { "next" => page_a })
      )

      records = client.teams.list.auto_paging_each.to_a

      expect(records).to eq([{ "id" => 1 }, { "id" => 2 }, { "id" => 3 }])
      expect(a_request(:get, page_a)).to have_been_made.once
      expect(a_request(:get, page_b)).to have_been_made.once
    end

    describe "pagination links on another host" do
      {
        "@evil.com/x" => "/@evil.com/x",
        ".evil.com/x" => "/.evil.com/x",
        "evil" => "/evil",
        "x/../@evil.com" => "/x/../@evil.com",
        "https://evil.com/teams?page=2" => "/teams?page=2",
        "//evil.com/x" => "/x"
      }.each do |link, expected_path|
        it "requests #{link.inspect} only against base_url" do
          target = "https://api.getgist.com#{expected_path}"
          stub_request(:get, "https://api.getgist.com/teams").to_return(
            status: 200,
            body: JSON.generate("teams" => [{ "id" => 1 }], "pages" => { "next" => link })
          )
          stub_request(:get, target).to_return(
            status: 200,
            body: JSON.generate("teams" => [{ "id" => 2 }], "pages" => {})
          )

          page2 = client.teams.list.next_page

          expect(page2.to_a).to eq([{ "id" => 2 }])
          expect(a_request(:get, target)).to have_been_made.once
        end
      end

      ["mailto:x", "evil.com:80/x", "ftp://api.getgist.com/teams"].each do |link|
        it "raises GistAPI::Error for the non-HTTP link #{link.inspect} without a request" do
          stub_request(:get, "https://api.getgist.com/teams").to_return(
            status: 200,
            body: JSON.generate("teams" => [], "pages" => { "next" => link })
          )
          list = client.teams.list

          expect { list.next_page }.to raise_error(GistAPI::Error, /Invalid pagination link/)
          expect(a_request(:get, "https://api.getgist.com/teams")).to have_been_made.once
        end
      end

      it "raises GistAPI::Error for an unparseable pagination link" do
        stub_request(:get, "https://api.getgist.com/teams").to_return(
          status: 200,
          body: JSON.generate("teams" => [], "pages" => { "next" => "http://exa mple.com/teams" })
        )

        expect { client.teams.list.next_page }.to raise_error(GistAPI::Error) do |error|
          expect(error.message).not_to include("tok")
        end
      end
    end
  end
end
