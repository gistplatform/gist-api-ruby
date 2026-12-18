# frozen_string_literal: true

RSpec.describe GistAPI::Resources::Forms do
  let(:client) { GistAPI::Client.new(access_token: "tok") }

  describe "#list" do
    it "passes list params and returns forms as a List" do
      stub_request(:get, "https://api.getgist.com/forms?page=2").to_return(
        status: 200,
        body: JSON.generate(
          "forms" => [{ "id" => 3, "title" => "Contact us" }],
          "pages" => {}
        )
      )

      list = client.forms.list(page: 2)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 3, "title" => "Contact us" }])
      expect(a_request(:get, "https://api.getgist.com/forms?page=2")).to have_been_made.once
    end
  end

  describe "#find" do
    it "looks up a form by form_id and unwraps the form envelope" do
      stub_request(:get, "https://api.getgist.com/forms?form_id=12").to_return(
        status: 200,
        body: JSON.generate("form" => { "id" => 12, "title" => "Contact us" })
      )

      result = client.forms.find(12)

      expect(result).to eq("id" => 12, "title" => "Contact us")
      expect(a_request(:get, "https://api.getgist.com/forms?form_id=12")).to have_been_made.once
    end

    it "encodes a form id with spaces in the form_id query" do
      stub_request(:get, "https://api.getgist.com/forms?form_id=abc+1").to_return(
        status: 200,
        body: JSON.generate("form" => { "id" => "abc 1" })
      )

      result = client.forms.find("abc 1")

      expect(result).to eq("id" => "abc 1")
      expect(a_request(:get, "https://api.getgist.com/forms?form_id=abc+1")).to have_been_made.once
    end
  end

  describe "#submissions" do
    it "returns form submissions as a List supporting next_page" do
      stub_request(:get, "https://api.getgist.com/forms/5/submissions").to_return(
        status: 200,
        body: JSON.generate(
          "form_subscriptions" => [{ "id" => 101, "email" => "a@x.com" }],
          "page" => { "next" => "https://api.getgist.com/forms/5/submissions?page=2" }
        )
      )
      stub_request(:get, "https://api.getgist.com/forms/5/submissions?page=2").to_return(
        status: 200,
        body: JSON.generate("form_subscriptions" => [{ "id" => 102, "email" => "b@x.com" }])
      )

      list = client.forms.submissions(5)

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 101, "email" => "a@x.com" }])
      expect(list.next_page?).to be(true)

      next_page = list.next_page

      expect(next_page.to_a).to eq([{ "id" => 102, "email" => "b@x.com" }])
      expect(
        a_request(:get, "https://api.getgist.com/forms/5/submissions?page=2")
      ).to have_been_made.once
    end

    it "passes query params through to the submissions endpoint" do
      stub_request(:get, "https://api.getgist.com/forms/5/submissions?per_page=10").to_return(
        status: 200,
        body: JSON.generate("form_subscriptions" => [{ "id" => 101 }])
      )

      list = client.forms.submissions(5, per_page: 10)

      expect(list.to_a).to eq([{ "id" => 101 }])
      expect(
        a_request(:get, "https://api.getgist.com/forms/5/submissions?per_page=10")
      ).to have_been_made.once
    end
  end

  describe "#subscribe" do
    it "posts attributes to the form subscribe endpoint and returns the whole body" do
      response_body = { "id" => 101, "email" => "a@x.com" }
      expected_body = JSON.generate("email" => "a@x.com")
      stub_request(:post, "https://api.getgist.com/forms/5/subscribe")
        .with(body: expected_body)
        .to_return(status: 200, body: JSON.generate(response_body))

      result = client.forms.subscribe(5, email: "a@x.com")

      expect(result).to eq(response_body)
      expect(
        a_request(:post, "https://api.getgist.com/forms/5/subscribe").with(body: expected_body)
      ).to have_been_made.once
    end
  end

  describe "id validation" do
    it "raises ArgumentError for nil or blank ids" do
      expect { client.forms.find(nil) }.to raise_error(ArgumentError, "id is required")
      expect { client.forms.find(" ") }.to raise_error(ArgumentError, "id is required")
      expect { client.forms.subscribe(nil, email: "a@x.com") }
        .to raise_error(ArgumentError, "id is required")
      expect { client.forms.submissions(nil) }.to raise_error(ArgumentError, "id is required")
    end
  end
end
