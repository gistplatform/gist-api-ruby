# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Articles do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#list" do
    it "requests articles with query params, returns a List and follows the page next link" do
      stub_request(:get, "https://api.getgist.com/articles?page=1&per_page=10").to_return(
        status: 200,
        body: JSON.generate(
          "articles" => [{ "id" => 1, "slug_id" => "how-to" }],
          "page" => { "next" => "https://api.getgist.com/articles?page=2" }
        )
      )
      stub_request(:get, "https://api.getgist.com/articles?page=2").to_return(
        status: 200,
        body: JSON.generate("articles" => [{ "id" => 2, "slug_id" => "next-article" }])
      )

      list = client.articles.list(page: 1, per_page: 10)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 1, "slug_id" => "how-to" }])
      expect(list.next_page?).to be(true)
      expect(list.next_page.to_a).to eq([{ "id" => 2, "slug_id" => "next-article" }])
      expect(a_request(:get, "https://api.getgist.com/articles?page=1&per_page=10")).to have_been_made.once
      expect(a_request(:get, "https://api.getgist.com/articles?page=2")).to have_been_made.once
    end
  end

  describe "#find" do
    it "fetches an article by slug_id and unwraps the article envelope" do
      stub_request(:get, "https://api.getgist.com/articles/how-to").to_return(
        status: 200,
        body: JSON.generate("article" => { "id" => 1, "slug_id" => "how-to" })
      )

      article = client.articles.find("how-to")

      expect(article).to eq("id" => 1, "slug_id" => "how-to")
      expect(a_request(:get, "https://api.getgist.com/articles/how-to")).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot id" do
      expect { client.articles.find(nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.articles.find(".") }.to raise_error(ArgumentError, "id is invalid")
    end
  end

  describe "#create" do
    it "posts keyword attributes and unwraps the article envelope" do
      stub_request(:post, "https://api.getgist.com/articles").with(
        body: { "translations" => { "en" => { "title" => "How to" } } }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("article" => { "id" => 1, "title" => "How to" })
      )

      article = client.articles.create(translations: { "en" => { "title" => "How to" } })

      expect(article).to eq("id" => 1, "title" => "How to")
      expect(
        a_request(:post, "https://api.getgist.com/articles")
          .with(body: { "translations" => { "en" => { "title" => "How to" } } }.to_json)
      ).to have_been_made.once
    end

    it "raises UnprocessableEntityError when the API answers HTTP 200 with errors" do
      stub_request(:post, "https://api.getgist.com/articles").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect do
        client.articles.create(translations: { "en" => { "title" => "How to" } })
      end.to raise_error(GistAPI::UnprocessableEntityError, "x")
    end
  end

  describe "#update" do
    it "patches keyword attributes and unwraps the article envelope" do
      stub_request(:patch, "https://api.getgist.com/articles/how-to").with(
        body: { "title" => "Updated" }.to_json
      ).to_return(
        status: 200,
        body: JSON.generate("article" => { "id" => 1, "title" => "Updated" })
      )

      article = client.articles.update("how-to", title: "Updated")

      expect(article).to eq("id" => 1, "title" => "Updated")
      expect(
        a_request(:patch, "https://api.getgist.com/articles/how-to")
          .with(body: { "title" => "Updated" }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot id" do
      expect { client.articles.update(nil, title: "Updated") }.to raise_error(ArgumentError, "id is required")
      expect { client.articles.update(".", title: "Updated") }.to raise_error(ArgumentError, "id is invalid")
    end

    it "raises UnprocessableEntityError when the API answers HTTP 200 with errors" do
      stub_request(:patch, "https://api.getgist.com/articles/how-to").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect do
        client.articles.update("how-to", title: "Updated")
      end.to raise_error(GistAPI::UnprocessableEntityError, "x")
    end
  end

  describe "#delete" do
    it "deletes an article and returns the whole body" do
      stub_request(:delete, "https://api.getgist.com/articles/how-to").to_return(
        status: 200,
        body: JSON.generate("message" => "Article deleted successfully.")
      )

      result = client.articles.delete("how-to")

      expect(result).to eq("message" => "Article deleted successfully.")
      expect(a_request(:delete, "https://api.getgist.com/articles/how-to")).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot id" do
      expect { client.articles.delete(nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.articles.delete(".") }.to raise_error(ArgumentError, "id is invalid")
    end

    it "raises UnprocessableEntityError when the API answers HTTP 200 with errors" do
      stub_request(:delete, "https://api.getgist.com/articles/how-to").to_return(
        status: 200,
        body: JSON.generate("errors" => ["Something went wrong. Please try again later."])
      )

      expect do
        client.articles.delete("how-to")
      end.to raise_error(GistAPI::UnprocessableEntityError, "Something went wrong. Please try again later.")
    end
  end

  describe "#search" do
    it "searches articles with search_text and returns a List" do
      stub_request(:get, "https://api.getgist.com/articles/search?search_text=refund").to_return(
        status: 200,
        body: JSON.generate("articles" => [{ "id" => 3, "slug_id" => "refunds" }])
      )

      list = client.articles.search(search_text: "refund")

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 3, "slug_id" => "refunds" }])
      expect(
        a_request(:get, "https://api.getgist.com/articles/search?search_text=refund")
      ).to have_been_made.once
    end

    it "allows search without search_text" do
      stub_request(:get, "https://api.getgist.com/articles/search").to_return(
        status: 200,
        body: JSON.generate("articles" => [{ "id" => 4, "slug_id" => "all" }])
      )

      list = client.articles.search

      expect(list.to_a).to eq([{ "id" => 4, "slug_id" => "all" }])
      expect(a_request(:get, "https://api.getgist.com/articles/search")).to have_been_made.once
    end
  end

  describe "#settings" do
    it "fetches article settings and unwraps the knowledgebase_setting envelope" do
      stub_request(:get, "https://api.getgist.com/articles/settings").to_return(
        status: 200,
        body: JSON.generate("knowledgebase_setting" => { "enabled" => true })
      )

      settings = client.articles.settings

      expect(settings).to eq("enabled" => true)
      expect(a_request(:get, "https://api.getgist.com/articles/settings")).to have_been_made.once
    end
  end
end
