# frozen_string_literal: true

# Smoke checks for the resources added in 1.1. Included into Smoke (script/smoke.rb),
# which provides step, need!, skip, expect_error, teammate_id! and the ids it records.
module SmokeMore
  # A 1x1 transparent PNG.
  PNG = [
    "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="
  ].first.unpack1("m0").freeze

  def check_more
    check_workspace
    check_companies
    check_notes
    check_deals
    check_assets
    check_help_center
    check_news
    check_ecommerce
    check_search
    check_lookups
  end

  private

  def check_workspace
    step("token_info") do
      info = @client.token_info
      raise "token_info has no workspace_id" if info["workspace_id"].to_s.empty?
    end
    step("company_properties.list") { @client.company_properties.list.to_a }
  end

  def check_companies
    external_id = "gist-api-smoke-#{@stamp}"
    company = step("companies.create") do
      @client.companies.create(external_id: external_id, name: "Smoke Co", domain: "smoke-#{@stamp}.example.com")
    end
    @company_id = company && company["id"]
    step("companies.find") { @client.companies.find(company_id!) }
    step("companies.find_by") do
      found = @client.companies.find_by(external_id: external_id)
      raise "find_by returned a different id" unless found["id"] == company_id!
    end
    step("companies.update") do
      updated = @client.companies.update(company_id!, name: "Smoke Co 2")
      raise "update did not return the new name" unless updated["name"] == "Smoke Co 2"
    end
    step("companies.list") { @client.companies.list(per_page: 5).to_a }
    check_contact_companies
  end

  def check_contact_companies
    step("contacts.add_company") { @client.contacts.add_company(contact_id!, id: company_id!) }
    step("contacts.companies") do
      ids = @client.contacts.companies(contact_id!).map { |company| company["id"] }
      raise "the contact's companies don't include the smoke company" unless ids.include?(company_id!)
    end
    step("companies.contacts") do
      ids = @client.companies.contacts(company_id!).map { |contact| contact["id"] }
      raise "the company's contacts don't include the smoke contact" unless ids.include?(contact_id!)
    end
    step("contacts.remove_company") { @client.contacts.remove_company(contact_id!, company_id!) }
  end

  def check_notes
    check_notes_on("contact_notes", @client.contact_notes) { contact_id! }
    check_notes_on("company_notes", @client.company_notes) { company_id! }
  end

  def check_notes_on(name, notes)
    note = step("#{name}.create") do
      notes.create(yield, content: "Smoke note", author_id: teammate_id!)
    end
    note_id = note && note["id"]
    step("#{name}.find") { notes.find(yield, need!(note_id, "note was not created")) }
    step("#{name}.update") { notes.update(yield, need!(note_id, "note was not created"), content: "Smoke note 2") }
    step("#{name}.list") { notes.list(yield).to_a }
    step("#{name}.delete") { notes.delete(yield, need!(note_id, "note was not created")) }
  end

  def check_deals
    pipeline = step("pipelines.create") do
      @client.pipelines.create(name: "Smoke #{@stamp}", stages: [{ name: "Lead", probability: 10 }])
    end
    pipeline_id = pipeline && pipeline["id"]
    step("pipelines.find") { @client.pipelines.find(need!(pipeline_id, "pipeline was not created")) }
    step("pipelines.update") do
      @client.pipelines.update(need!(pipeline_id, "pipeline was not created"), name: "Smoke #{@stamp} 2")
    end
    step("pipelines.list") { @client.pipelines.list.to_a }
    stage_id = check_stages(pipeline_id)
    check_deal_records(pipeline_id, stage_id)
    step("stages.delete") do
      @client.stages.delete(need!(pipeline_id, "pipeline was not created"), need!(stage_id, "stage was not created"))
    end
    step("pipelines.delete") { @client.pipelines.delete(need!(pipeline_id, "pipeline was not created")) }
  end

  def check_stages(pipeline_id)
    stage = step("stages.create") do
      @client.stages.create(need!(pipeline_id, "pipeline was not created"), name: "Demo", probability: 50)
    end
    stage_id = stage && stage["id"]
    step("stages.find") { @client.stages.find(pipeline_id, need!(stage_id, "stage was not created")) }
    step("stages.update") do
      @client.stages.update(pipeline_id, need!(stage_id, "stage was not created"), name: "Demo 2")
    end
    step("stages.list") { @client.stages.list(need!(pipeline_id, "pipeline was not created")).to_a }
    stage_id
  end

  def check_deal_records(pipeline_id, stage_id)
    external_id = "gist-api-smoke-#{@stamp}"
    deal = step("deals.create") do
      need!(pipeline_id, "pipeline was not created")
      @client.deals.create(external_id: external_id, name: "Smoke deal", stage_id: need!(stage_id, "no stage"))
    end
    deal_id = deal && deal["id"]
    step("deals.find_by") do
      found = @client.deals.find_by(external_id: external_id)
      raise "find_by returned a different id" unless found["id"] == need!(deal_id, "deal was not created")
    end
    step("deals.find") { @client.deals.find(need!(deal_id, "deal was not created")) }
    step("deals.update") { @client.deals.update(need!(deal_id, "deal was not created"), name: "Smoke deal 2") }
    step("deals.list") { @client.deals.list(pipeline_id: pipeline_id).to_a }
    step("deals.delete") { @client.deals.delete(need!(deal_id, "deal was not created")) }
  end

  def check_assets
    step("assets.upload") do
      asset = @client.assets.upload(StringIO.new(PNG), filename: "smoke.png", content_type: "image/png")
      raise "upload returned no https url" unless asset["url"].to_s.start_with?("https://")
    end
  end

  def check_help_center
    collection = step("collections.create") do
      @client.collections.create(translations: { en: { name: "Smoke #{@stamp}" } })
    end
    collection_id = collection && collection["id"]
    step("collections.find") { @client.collections.find(need!(collection_id, "collection was not created")) }
    # PATCH /collections/:id returns 500 in production (convertfox-external-api#97).
    skip("collections.update", "the API returns 500 until convertfox-external-api#97 is fixed")
    step("collections.list") { @client.collections.list.to_a }
    check_articles(collection_id)
    step("collections.delete") { @client.collections.delete(need!(collection_id, "collection was not created")) }
  end

  def check_articles(collection_id)
    article = step("articles.create") do
      @client.articles.create(parent_id: need!(collection_id, "collection was not created"),
                              translations: { en: article_translation("Smoke article #{@stamp}") })
    end
    article_id = article && article["id"]
    step("articles.find") { @client.articles.find(need!(article_id, "article was not created")) }
    step("articles.update") do
      @client.articles.update(need!(article_id, "article was not created"),
                              translations: { en: article_translation("Smoke article #{@stamp} 2") })
    end
    step("articles.list") { @client.articles.list.to_a }
    step("articles.search") { @client.articles.search(search_text: "smoke").to_a }
    step("articles.settings") { @client.articles.settings }
    step("articles.delete") { @client.articles.delete(need!(article_id, "article was not created")) }
  end

  def article_translation(title)
    { title: title, description: "Smoke", html_text: "<p>Smoke test</p>", status: "draft", author_id: teammate_id! }
  end

  def check_news
    centers = step("news_centers.list") { @client.news_centers.list.to_a }
    return skip("news_items", "there is no news center") if centers.nil? || centers.empty?

    center_id = centers.first["id"]
    step("news_centers.find") { @client.news_centers.find(center_id) }
    item = step("news_items.create") do
      @client.news_items.create(center_id, author_id: teammate_id!, status: "draft",
                                           translations: { en: { title: "Smoke #{@stamp}", content: "<p>Smoke</p>" } })
    end
    item_id = item && item["id"]
    step("news_items.find") { @client.news_items.find(center_id, need!(item_id, "news item was not created")) }
    step("news_items.update") do
      @client.news_items.update(center_id, need!(item_id, "news item was not created"),
                                translations: { en: { title: "Smoke #{@stamp} 2", content: "<p>Smoke</p>" } })
    end
    step("news_items.list") { @client.news_items.list(center_id).to_a }
    step("news_items.delete") { @client.news_items.delete(center_id, need!(item_id, "news item was not created")) }
  end

  def check_ecommerce
    store_id = smoke_store_id
    return skip("ecommerce", "no smoke store") if store_id.nil?

    ecommerce = @client.ecommerce
    step("ecommerce.stores.find") { ecommerce.stores.find(store_id) }
    step("ecommerce.stores.update") { ecommerce.stores.update(store_id, name: "gist_api smoke") }
    customer_id = check_ecommerce_customer(store_id)
    product_id = check_ecommerce_catalog(store_id)
    check_ecommerce_cart_and_order(store_id, customer_id, product_id)
  end

  def smoke_store_id
    stores = step("ecommerce.stores.list") { @client.ecommerce.stores.list.to_a }
    return nil if stores.nil?

    existing = stores.find { |store| store["name"] == "gist_api smoke" }
    return existing["store_id"] if existing

    created = step("ecommerce.stores.create") do
      @client.ecommerce.stores.create(name: "gist_api smoke", domain: "https://smoke.example.com", currency_code: "USD")
    end
    created && created["store_id"]
  end

  def check_ecommerce_customer(store_id)
    customers = @client.ecommerce.customers
    customer_id = "smoke-#{@stamp}"
    email = "gist-api-smoke-shop+#{@stamp}@mailinator.com"
    step("ecommerce.customers.create") do
      customers.create(store_id, customer_id: customer_id, email_address: email, first_name: "Smoke")
    end
    step("ecommerce.customers.find") { customers.find(store_id, customer_id) }
    step("ecommerce.customers.update") { customers.update(store_id, customer_id, last_name: "Test") }
    customer_id
  end

  def check_ecommerce_catalog(store_id)
    ecommerce = @client.ecommerce
    category_id = "smoke-#{@stamp}"
    step("ecommerce.categories.create") do
      ecommerce.categories.create(store_id, category_id: category_id, name: "Smoke #{@stamp}")
    end
    step("ecommerce.categories.find") { ecommerce.categories.find(store_id, category_id) }
    step("ecommerce.categories.update") do
      ecommerce.categories.update(store_id, category_id, name: "Smoke #{@stamp} 2")
    end
    product_id = "smoke-#{@stamp}"
    step("ecommerce.products.create") do
      ecommerce.products.create(store_id, product_id: product_id, title: "Smoke product", price: 1000)
    end
    step("ecommerce.products.find") { ecommerce.products.find(store_id, product_id) }
    step("ecommerce.products.update") { ecommerce.products.update(store_id, product_id, title: "Smoke product 2") }
    check_ecommerce_variant(store_id, product_id)
    product_id
  end

  def check_ecommerce_variant(store_id, product_id)
    variants = @client.ecommerce.variants
    variant_id = "smoke-#{@stamp}"
    step("ecommerce.variants.create") do
      variants.create(store_id, product_id, product_variant_id: variant_id, title: "Smoke variant", price: 1000)
    end
    step("ecommerce.variants.find") { variants.find(store_id, product_id, variant_id) }
    step("ecommerce.variants.update") { variants.update(store_id, product_id, variant_id, title: "Smoke variant 2") }
  end

  def check_ecommerce_cart_and_order(store_id, customer_id, product_id)
    ecommerce = @client.ecommerce
    line_items = [{ product_id: product_id, product_variant_id: "smoke-#{@stamp}", quantity: 1, price: 1000 }]
    step("ecommerce.carts.create") do
      ecommerce.carts.create(store_id, customer_id, currency_code: "USD", order_total: 1000, line_items: line_items,
                                                    checkout_url: "https://smoke.example.com/cart")
    end
    step("ecommerce.carts.delete") { ecommerce.carts.delete(store_id, customer_id) }
    order_id = "smoke-#{@stamp}"
    step("ecommerce.orders.create") do
      ecommerce.orders.create(store_id, order_id: order_id, customer_id: customer_id, currency_code: "USD",
                                        order_total: 1000, financial_status: "pending", line_items: line_items,
                                        processed_at: Time.now.utc.strftime("%Y-%m-%dT%H:%M:%S"))
    end
    step("ecommerce.orders.update") do
      ecommerce.orders.update(store_id, order_id, financial_status: "paid", line_items: line_items)
    end
  end

  def check_search
    filter = [{ criteria: [{ key: "state", operator: "IN", value: %w[open closed] }] }]
    first = step("conversations.search") { @client.conversations.search(filter, per_page: 1) }
    return skip("conversations.search next_page", "search failed") if first.nil?
    return skip("conversations.search next_page", "there is no next page") unless first.next_page?

    step("conversations.search next_page") do
      following = first.next_page
      raise "next page is empty" if following[0].nil?
      raise "next page starts with the same conversation" if following[0]["id"] == first[0]["id"]
    end
  end

  def check_lookups
    step("teammates.find_by") do
      found = @client.teammates.find_by(email: need!(@teammate_email, "no teammate email"))
      raise "find_by returned a different teammate" unless found["id"] == teammate_id!
    end
    campaign = step("campaigns.list for unsubscribe") { @client.campaigns.list.first }
    step("campaigns.subscribe") { @client.campaigns.subscribe(need!(campaign, "no campaign")["id"], email: @email) }
    step("campaigns.unsubscribe") do
      @client.campaigns.unsubscribe(need!(campaign, "no campaign")["id"], email: @email)
    end
  end

  def company_id!
    need!(@company_id, "company was not created")
  end

  def contact_id!
    need!(@contact_id, "contact was not created")
  end
end
