# frozen_string_literal: true

RSpec.describe GistAPI::Resources::NewsItems do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#list" do
    it "requests news items for a news center with query params and returns a List" do
      stub_request(:get, "https://api.getgist.com/news_centers/7/news_items?page=2&per_page=10").to_return(
        status: 200,
        body: JSON.generate(
          "news_items" => [{ "id" => 11, "title" => "Shipping update" }],
          "page" => {}
        )
      )

      list = client.news_items.list(7, page: 2, per_page: 10)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 11, "title" => "Shipping update" }])
      expect(
        a_request(:get, "https://api.getgist.com/news_centers/7/news_items?page=2&per_page=10")
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot news_center_id" do
      expect do
        client.news_items.list(nil)
      end.to raise_error(ArgumentError, "news_center_id is required")
      expect do
        client.news_items.list(".")
      end.to raise_error(ArgumentError, "news_center_id is invalid")
    end
  end

  describe "#find" do
    it "fetches a news item by id and unwraps the news_item envelope" do
      stub_request(:get, "https://api.getgist.com/news_centers/7/news_items/11").to_return(
        status: 200,
        body: JSON.generate("news_item" => { "id" => 11, "title" => "Shipping update" })
      )

      news_item = client.news_items.find(7, 11)

      expect(news_item).to eq("id" => 11, "title" => "Shipping update")
      expect(
        a_request(:get, "https://api.getgist.com/news_centers/7/news_items/11")
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot news_center_id" do
      expect do
        client.news_items.find(nil, 11)
      end.to raise_error(ArgumentError, "news_center_id is required")
      expect do
        client.news_items.find(".", 11)
      end.to raise_error(ArgumentError, "news_center_id is invalid")
    end

    it "raises ArgumentError for a nil or dot id" do
      expect { client.news_items.find(7, nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.news_items.find(7, ".") }.to raise_error(ArgumentError, "id is invalid")
    end
  end

  describe "#create" do
    it "posts keyword attributes and unwraps the news_item envelope" do
      stub_request(:post, "https://api.getgist.com/news_centers/7/news_items").with(
        body: { "title" => "Shipping update" }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("news_item" => { "id" => 11, "title" => "Shipping update" })
      )

      news_item = client.news_items.create(7, title: "Shipping update")

      expect(news_item).to eq("id" => 11, "title" => "Shipping update")
      expect(
        a_request(:post, "https://api.getgist.com/news_centers/7/news_items")
          .with(body: { "title" => "Shipping update" }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot news_center_id" do
      expect do
        client.news_items.create(nil, title: "Shipping update")
      end.to raise_error(ArgumentError, "news_center_id is required")
      expect do
        client.news_items.create(".", title: "Shipping update")
      end.to raise_error(ArgumentError, "news_center_id is invalid")
    end

    it "raises UnprocessableEntityError when the API answers HTTP 200 with errors" do
      stub_request(:post, "https://api.getgist.com/news_centers/7/news_items").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect do
        client.news_items.create(7, title: "Shipping update")
      end.to raise_error(GistAPI::UnprocessableEntityError, "x")
    end
  end

  describe "#update" do
    it "patches keyword attributes and unwraps the news_item envelope" do
      stub_request(:patch, "https://api.getgist.com/news_centers/7/news_items/11").with(
        body: { "title" => "Updated" }.to_json
      ).to_return(
        status: 200,
        body: JSON.generate("news_item" => { "id" => 11, "title" => "Updated" })
      )

      news_item = client.news_items.update(7, 11, title: "Updated")

      expect(news_item).to eq("id" => 11, "title" => "Updated")
      expect(
        a_request(:patch, "https://api.getgist.com/news_centers/7/news_items/11")
          .with(body: { "title" => "Updated" }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot news_center_id" do
      expect do
        client.news_items.update(nil, 11, title: "Updated")
      end.to raise_error(ArgumentError, "news_center_id is required")
      expect do
        client.news_items.update(".", 11, title: "Updated")
      end.to raise_error(ArgumentError, "news_center_id is invalid")
    end

    it "raises ArgumentError for a nil or dot id" do
      expect do
        client.news_items.update(7, nil, title: "Updated")
      end.to raise_error(ArgumentError, "id is required")
      expect do
        client.news_items.update(7, ".", title: "Updated")
      end.to raise_error(ArgumentError, "id is invalid")
    end

    it "raises UnprocessableEntityError when the API answers HTTP 200 with errors" do
      stub_request(:patch, "https://api.getgist.com/news_centers/7/news_items/11").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect do
        client.news_items.update(7, 11, title: "Updated")
      end.to raise_error(GistAPI::UnprocessableEntityError, "x")
    end
  end

  describe "#delete" do
    it "deletes a news item and returns the whole body" do
      stub_request(:delete, "https://api.getgist.com/news_centers/7/news_items/11").to_return(
        status: 200,
        body: JSON.generate("message" => "News item deleted successfully.")
      )

      result = client.news_items.delete(7, 11)

      expect(result).to eq("message" => "News item deleted successfully.")
      expect(
        a_request(:delete, "https://api.getgist.com/news_centers/7/news_items/11")
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot news_center_id" do
      expect do
        client.news_items.delete(nil, 11)
      end.to raise_error(ArgumentError, "news_center_id is required")
      expect do
        client.news_items.delete(".", 11)
      end.to raise_error(ArgumentError, "news_center_id is invalid")
    end

    it "raises ArgumentError for a nil or dot id" do
      expect do
        client.news_items.delete(7, nil)
      end.to raise_error(ArgumentError, "id is required")
      expect do
        client.news_items.delete(7, ".")
      end.to raise_error(ArgumentError, "id is invalid")
    end

    it "raises UnprocessableEntityError when the API answers HTTP 200 with errors" do
      stub_request(:delete, "https://api.getgist.com/news_centers/7/news_items/11").to_return(
        status: 200,
        body: JSON.generate("errors" => ["Something went wrong. Please try again later."])
      )

      expect do
        client.news_items.delete(7, 11)
      end.to raise_error(GistAPI::UnprocessableEntityError, "Something went wrong. Please try again later.")
    end
  end

  describe "#shipping_preview" do
    let(:base) { "https://api.getgist.com" }

    it "previews ordered idea IDs with explicit false and unwraps preview fields without publishing" do
      url = "#{base}/news_centers/3/news_items/shipping_preview"
      attrs = { idea_ids: [42, 57], ship_posts_on_publish: false }
      payload = { "idea_ids" => [42, 57], "ship_posts_on_publish" => false }
      headers = {
        "Authorization" => "Bearer tok",
        "Content-Type" => "application/json"
      }
      preview = {
        "review" => "shipping-review-token-3",
        "changes" => [
          {
            "topic_id" => 42, "idea" => "open", "next_idea" => "shipped",
            "post" => "planned", "next_post" => "planned", "state" => "published",
            "live_title" => "Export reports", "can_update_both" => true,
            "notification" => "followers", "stops_release" => false,
            "shared_release" => false, "server_note" => "kept"
          },
          {
            "topic_id" => 57, "idea" => "planned", "next_idea" => "shipped",
            "post" => nil, "next_post" => nil, "state" => nil,
            "live_title" => nil, "can_update_both" => false,
            "notification" => "none", "stops_release" => false,
            "shared_release" => false, "server_note" => "kept-57"
          }
        ],
        "server_extra" => "kept"
      }
      stub_request(:post, url)
        .with(body: JSON.generate(payload), headers: headers)
        .to_return(
          status: 200,
          body: JSON.generate("preview" => preview, "outer_extra" => "ignored")
        )

      result = client.news_items.shipping_preview(3, attrs)

      expect(result).to eq(preview)
      expect(result["review"]).to eq("shipping-review-token-3")
      expect(result["changes"].map { |change| change["topic_id"] }).to eq([42, 57])
      expect(result["changes"].first["server_note"]).to eq("kept")
      expect(result["server_extra"]).to eq("kept")
      expect(attrs).to eq(idea_ids: [42, 57], ship_posts_on_publish: false)
      expect(
        a_request(:post, url).with(body: JSON.generate(payload), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, url).with(
          headers: {
            "Authorization" => "Bearer tok",
            "Content-Type" => "application/json",
            "Accept" => "application/json",
            "User-Agent" => %r{\Agist_api/#{Regexp.escape(GistAPI::VERSION)} ruby/}
          }
        )
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.once
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:patch, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:delete, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:any, %r{/publish})).not_to have_been_made
      expect(a_request(:any, %r{/news_items/\d+})).not_to have_been_made
    end

    it "omits ship_posts_on_publish when absent, rejects local invalid inputs, " \
       "and covers duplicate 422, permissions and write retries" do
      url = "#{base}/news_centers/3/news_items/shipping_preview"
      encoded_url = "#{base}/news_centers/launch%2F3%20%2B%40%2Ev1/news_items/shipping_preview"
      headers = {
        "Authorization" => "Bearer tok",
        "Content-Type" => "application/json"
      }
      readonly = GistAPI::Client.new(access_token: "sk-gist-read-only")
      oauth = GistAPI::Client.new(access_token: "oauth-no-news")
      retrying = GistAPI::Client.new(access_token: "tok", max_retries: 2)
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      preview = {
        "review" => "shipping-review-token-3",
        "changes" => [{ "topic_id" => 42, "next_idea" => "shipped" }]
      }
      omitted_attrs = { "idea_ids" => [57, 42] }
      omitted_payload = { "idea_ids" => [57, 42] }
      stub_request(:post, url)
        .with(body: JSON.generate(omitted_payload), headers: headers)
        .to_return(status: 200, body: JSON.generate("preview" => preview))
      invalid = {
        "errors" => [{ "code" => "invalid_record", "message" => "Invalid News shipping parameters" }]
      }
      stub_request(:post, encoded_url)
        .with(body: JSON.generate("idea_ids" => [42, 42]), headers: headers)
        .to_return(status: 422, body: JSON.generate(invalid))
      readonly_error = {
        "errors" => [{ "code" => "action_forbidden", "message" => "This API key is read only" }]
      }
      stub_request(:post, url)
        .with(
          body: JSON.generate("idea_ids" => [7], "ship_posts_on_publish" => false),
          headers: { "Authorization" => "Bearer sk-gist-read-only",
                     "Content-Type" => "application/json" }
        )
        .to_return(status: 403, body: JSON.generate(readonly_error))
      oauth_error = {
        "errors" => [{ "code" => "authentication_failed", "message" => "Invalid access token" }]
      }
      stub_request(:post, url)
        .with(
          body: JSON.generate("idea_ids" => [8]),
          headers: { "Authorization" => "Bearer oauth-no-news",
                     "Content-Type" => "application/json" }
        )
        .to_return(status: 401, body: JSON.generate(oauth_error))
      retry_payload = { "idea_ids" => [101, 102], "ship_posts_on_publish" => false }
      stub_request(:post, url)
        .with(body: JSON.generate(retry_payload), headers: headers)
        .to_return(status: 429, body: JSON.generate("message" => "Too many requests"))
        .then.to_return(status: 200, body: JSON.generate("preview" => preview))
      unavailable = { "status" => "error", "errors" => "Unavailable" }
      stub_request(:post, url)
        .with(body: JSON.generate("idea_ids" => [201]), headers: headers)
        .to_return(status: 503, body: JSON.generate(unavailable))
      stub_request(:post, url)
        .with(body: JSON.generate("idea_ids" => [202]), headers: headers)
        .to_raise(Net::ReadTimeout)

      expect(client.news_items).to be_a(described_class)
      expect(client.news_items).to be(client.news_items)
      [nil, "", " ", ".", ".."].each do |invalid_id|
        message = [nil, "", " "].include?(invalid_id) ? "news_center_id is required" : "news_center_id is invalid"
        expect { client.news_items.shipping_preview(invalid_id, idea_ids: [42]) }
          .to raise_error(ArgumentError, message)
      end
      expect { client.news_items.shipping_preview(3, "bad") }
        .to raise_error(ArgumentError, "attributes must be a Hash")
      with_symbol_review = { idea_ids: [42], shipping_review: "never-send" }
      with_string_review = { "idea_ids" => [42], "shipping_review" => "never-send" }
      expect { client.news_items.shipping_preview(3, with_symbol_review) }
        .to raise_error(ArgumentError, "shipping_review is not accepted")
      expect(with_symbol_review).to eq(idea_ids: [42], shipping_review: "never-send")
      expect { client.news_items.shipping_preview(3, with_string_review) }
        .to raise_error(ArgumentError, "shipping_review is not accepted")
      expect(with_string_review).to eq("idea_ids" => [42], "shipping_review" => "never-send")
      expect do
        client.news_items.shipping_preview(3, idea_ids: [42], shipping_review: "never-send")
      end.to raise_error(ArgumentError, "shipping_review is not accepted")
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made

      expect(client.news_items.shipping_preview(3, omitted_attrs)).to eq(preview)
      expect(omitted_attrs).to eq("idea_ids" => [57, 42])
      expect { client.news_items.shipping_preview("launch/3 +@.v1", idea_ids: [42, 42]) }
        .to raise_error(GistAPI::UnprocessableEntityError) do |error|
          expect(error.status).to eq(422)
          expect(error.code).to eq("invalid_record")
          expect(error.message).to eq("Invalid News shipping parameters")
          expect(error.errors).to eq(invalid["errors"])
          expect(error.full_message).not_to include("tok")
        end
      expect { readonly.news_items.shipping_preview(3, idea_ids: [7], ship_posts_on_publish: false) }
        .to raise_error(GistAPI::PermissionError) do |error|
        expect(error.status).to eq(403)
        expect(error.code).to eq("action_forbidden")
        expect(error.message).to eq("This API key is read only")
        expect(error.full_message).not_to include("sk-gist-read-only")
      end
      expect { oauth.news_items.shipping_preview(3, idea_ids: [8]) }
        .to raise_error(GistAPI::AuthenticationError) do |error|
          expect(error.status).to eq(401)
          expect(error.code).to eq("authentication_failed")
          expect(error.message).to eq("Invalid access token")
          expect(error.full_message).not_to include("oauth-no-news")
        end
      expect(
        retrying.news_items.shipping_preview(3, idea_ids: [101, 102], ship_posts_on_publish: false)
      ).to eq(preview)
      expect { retrying.news_items.shipping_preview(3, idea_ids: [201]) }
        .to raise_error(GistAPI::ServerError) do |error|
          expect(error.status).to eq(503)
          expect(error.message).to eq("Unavailable")
          expect(error.full_message).not_to include("tok")
        end
      expect { retrying.news_items.shipping_preview(3, idea_ids: [202]) }
        .to raise_error(GistAPI::ConnectionError) do |error|
          expect(error.cause).to be_a(Net::ReadTimeout)
          expect(error.full_message).not_to include("tok")
        end
      [client, retrying, readonly, oauth].each do |instance|
        expect(instance.inspect).not_to include("tok", "sk-gist-read-only", "oauth-no-news")
        expect(instance.news_items.inspect).not_to include(
          "tok", "sk-gist-read-only", "oauth-no-news"
        )
      end

      expect(
        a_request(:post, url)
          .with(body: JSON.generate(omitted_payload), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, encoded_url)
          .with(body: JSON.generate("idea_ids" => [42, 42]), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, url)
          .with(
            body: JSON.generate("idea_ids" => [7], "ship_posts_on_publish" => false),
            headers: { "Authorization" => "Bearer sk-gist-read-only",
                       "Content-Type" => "application/json" }
          )
      ).to have_been_made.once
      expect(
        a_request(:post, url)
          .with(
            body: JSON.generate("idea_ids" => [8]),
            headers: { "Authorization" => "Bearer oauth-no-news",
                       "Content-Type" => "application/json" }
          )
      ).to have_been_made.once
      expect(
        a_request(:post, url)
          .with(body: JSON.generate(retry_payload), headers: headers)
      ).to have_been_made.twice
      expect(
        a_request(:post, url)
          .with(body: JSON.generate("idea_ids" => [201]), headers: headers)
      ).to have_been_made.once
      expect(
        a_request(:post, url)
          .with(body: JSON.generate("idea_ids" => [202]), headers: headers)
      ).to have_been_made.once
      expect(a_request(:any, %r{\Ahttps://api\.getgist\.com/})).to have_been_made.times(8)
      expect(a_request(:any, /\?/)).not_to have_been_made
      expect(a_request(:get, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:patch, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:delete, %r{\Ahttps://api\.getgist\.com/})).not_to have_been_made
      expect(a_request(:any, %r{/publish})).not_to have_been_made
      expect(a_request(:any, %r{/news_items/\d+})).not_to have_been_made
      expect(
        a_request(:any, url).with { |request| request.body.to_s.include?("shipping_review") }
      ).not_to have_been_made
    end
  end
end
