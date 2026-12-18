# frozen_string_literal: true

RSpec.describe GistAPI::Resources::EcommerceStores do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:stores) { client.ecommerce.stores }

  describe "#list" do
    it "requests stores and returns a List" do
      stub_request(:get, "https://api.getgist.com/ecommerce/stores").to_return(
        status: 200,
        body: JSON.generate(
          "ecommerce_stores" => [{ "id" => 1, "name" => "Shop" }],
          "pages" => {}
        )
      )

      list = stores.list

      expect(list).to be_a(GistAPI::List)
      expect(list.to_a).to eq([{ "id" => 1, "name" => "Shop" }])
      expect(a_request(:get, "https://api.getgist.com/ecommerce/stores")).to have_been_made.once
    end
  end

  describe "#find" do
    it "fetches a store and unwraps the ecommerce_store envelope" do
      stub_request(:get, "https://api.getgist.com/ecommerce/stores/1").to_return(
        status: 200,
        body: JSON.generate("ecommerce_store" => { "id" => 1, "name" => "Shop" })
      )

      store = stores.find(1)

      expect(store).to eq("id" => 1, "name" => "Shop")
      expect(a_request(:get, "https://api.getgist.com/ecommerce/stores/1")).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot store_id" do
      expect { stores.find(nil) }.to raise_error(ArgumentError, "store_id is required")
      expect { stores.find(".") }.to raise_error(ArgumentError, "store_id is invalid")
    end

    it "percent-encodes slashes in store_id" do
      stub_request(:get, "https://api.getgist.com/ecommerce/stores/s%2F1").to_return(
        status: 200,
        body: JSON.generate("ecommerce_store" => { "id" => "s/1" })
      )

      expect(stores.find("s/1")).to eq("id" => "s/1")
      expect(a_request(:get, "https://api.getgist.com/ecommerce/stores/s%2F1")).to have_been_made.once
    end
  end

  describe "#create" do
    it "posts attributes and unwraps the ecommerce_store envelope" do
      stub_request(:post, "https://api.getgist.com/ecommerce/stores").with(
        body: { "name" => "Shop" }.to_json
      ).to_return(
        status: 201,
        body: JSON.generate("ecommerce_store" => { "id" => 1, "name" => "Shop" })
      )

      store = stores.create(name: "Shop")

      expect(store).to eq("id" => 1, "name" => "Shop")
      expect(
        a_request(:post, "https://api.getgist.com/ecommerce/stores")
          .with(body: { "name" => "Shop" }.to_json)
      ).to have_been_made.once
    end

    it "raises GistAPI::UnprocessableEntityError on a 200 errors body" do
      stub_request(:post, "https://api.getgist.com/ecommerce/stores").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect { stores.create(name: "Shop") }.to raise_error(GistAPI::UnprocessableEntityError)
    end
  end

  describe "#update" do
    it "patches attributes and unwraps the ecommerce_store envelope" do
      stub_request(:patch, "https://api.getgist.com/ecommerce/stores/1").with(
        body: { "name" => "Renamed" }.to_json
      ).to_return(
        status: 200,
        body: JSON.generate("ecommerce_store" => { "id" => 1, "name" => "Renamed" })
      )

      store = stores.update(1, name: "Renamed")

      expect(store).to eq("id" => 1, "name" => "Renamed")
      expect(
        a_request(:patch, "https://api.getgist.com/ecommerce/stores/1")
          .with(body: { "name" => "Renamed" }.to_json)
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot store_id" do
      expect { stores.update(nil, name: "x") }.to raise_error(ArgumentError, "store_id is required")
      expect { stores.update(".", name: "x") }.to raise_error(ArgumentError, "store_id is invalid")
    end
  end
end

RSpec.describe GistAPI::Resources::EcommerceCustomers do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:customers) { client.ecommerce.customers }

  describe "#find" do
    it "fetches a customer and unwraps the ecommerce_customer envelope" do
      stub_request(:get, "https://api.getgist.com/ecommerce/stores/1/customers/2").to_return(
        status: 200,
        body: JSON.generate("ecommerce_customer" => { "id" => 2, "email_address" => "a@example.com" })
      )

      customer = customers.find(1, 2)

      expect(customer).to eq("id" => 2, "email_address" => "a@example.com")
      expect(
        a_request(:get, "https://api.getgist.com/ecommerce/stores/1/customers/2")
      ).to have_been_made.once
    end

    it "percent-encodes a dot in an id so the API doesn't read the rest as a format" do
      # WebMock normalises %2E to ".", so check the path Net::HTTP is given.
      paths = []
      allow(Net::HTTP::Get).to receive(:new).and_wrap_original do |original, request_uri, *rest|
        paths << request_uri
        original.call(request_uri, *rest)
      end
      stub_request(:get, "https://api.getgist.com/ecommerce/stores/1/customers/a.b%40shop.com").to_return(
        status: 200,
        body: JSON.generate("ecommerce_customer" => { "customer_id" => "a.b@shop.com" })
      )

      customer = customers.find(1, "a.b@shop.com")

      expect(customer).to eq("customer_id" => "a.b@shop.com")
      expect(paths).to eq(["/ecommerce/stores/1/customers/a%2Eb%40shop%2Ecom"])
    end

    it "raises ArgumentError for a nil or dot store_id" do
      expect { customers.find(nil, 2) }.to raise_error(ArgumentError, "store_id is required")
      expect { customers.find(".", 2) }.to raise_error(ArgumentError, "store_id is invalid")
    end

    it "raises ArgumentError for a nil or dot id" do
      expect { customers.find(1, nil) }.to raise_error(ArgumentError, "id is required")
      expect { customers.find(1, ".") }.to raise_error(ArgumentError, "id is invalid")
    end

    it "percent-encodes slashes in store_id" do
      stub_request(:get, "https://api.getgist.com/ecommerce/stores/s%2F1/customers/2").to_return(
        status: 200,
        body: JSON.generate("ecommerce_customer" => { "id" => 2 })
      )

      expect(customers.find("s/1", 2)).to eq("id" => 2)
      expect(
        a_request(:get, "https://api.getgist.com/ecommerce/stores/s%2F1/customers/2")
      ).to have_been_made.once
    end

    it "percent-encodes slashes in id" do
      stub_request(:get, "https://api.getgist.com/ecommerce/stores/1/customers/c%2F2").to_return(
        status: 200,
        body: JSON.generate("ecommerce_customer" => { "id" => "c/2" })
      )

      expect(customers.find(1, "c/2")).to eq("id" => "c/2")
      expect(
        a_request(:get, "https://api.getgist.com/ecommerce/stores/1/customers/c%2F2")
      ).to have_been_made.once
    end
  end

  describe "#create" do
    it "posts attributes and unwraps the ecommerce_customer envelope" do
      stub_request(:post, "https://api.getgist.com/ecommerce/stores/1/customers").with(
        body: JSON.generate("email_address" => "a@example.com")
      ).to_return(
        status: 201,
        body: JSON.generate("ecommerce_customer" => { "id" => 2, "email_address" => "a@example.com" })
      )

      customer = customers.create(1, email_address: "a@example.com")

      expect(customer).to eq("id" => 2, "email_address" => "a@example.com")
      expect(
        a_request(:post, "https://api.getgist.com/ecommerce/stores/1/customers")
          .with(body: JSON.generate("email_address" => "a@example.com"))
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot store_id" do
      expect do
        customers.create(nil, email_address: "a@example.com")
      end.to raise_error(ArgumentError, "store_id is required")
      expect do
        customers.create(".", email_address: "a@example.com")
      end.to raise_error(ArgumentError, "store_id is invalid")
    end

    it "raises GistAPI::UnprocessableEntityError on a 200 errors body" do
      stub_request(:post, "https://api.getgist.com/ecommerce/stores/1/customers").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect { customers.create(1, email_address: "a@example.com") }
        .to raise_error(GistAPI::UnprocessableEntityError)
    end
  end

  describe "#update" do
    it "patches attributes and unwraps the ecommerce_customer envelope" do
      stub_request(:patch, "https://api.getgist.com/ecommerce/stores/1/customers/2").with(
        body: JSON.generate("email_address" => "b@example.com")
      ).to_return(
        status: 200,
        body: JSON.generate("ecommerce_customer" => { "id" => 2, "email_address" => "b@example.com" })
      )

      customer = customers.update(1, 2, email_address: "b@example.com")

      expect(customer).to eq("id" => 2, "email_address" => "b@example.com")
      expect(
        a_request(:patch, "https://api.getgist.com/ecommerce/stores/1/customers/2")
          .with(body: JSON.generate("email_address" => "b@example.com"))
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot store_id or id" do
      expect { customers.update(nil, 2, email_address: "b@example.com") }
        .to raise_error(ArgumentError, "store_id is required")
      expect { customers.update(".", 2, email_address: "b@example.com") }
        .to raise_error(ArgumentError, "store_id is invalid")
      expect { customers.update(1, nil, email_address: "b@example.com") }
        .to raise_error(ArgumentError, "id is required")
      expect { customers.update(1, ".", email_address: "b@example.com") }
        .to raise_error(ArgumentError, "id is invalid")
    end
  end
end

RSpec.describe GistAPI::Resources::EcommerceOrders do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:orders) { client.ecommerce.orders }

  describe "#create" do
    it "posts attributes and unwraps the ecommerce_order envelope" do
      stub_request(:post, "https://api.getgist.com/ecommerce/stores/1/orders").with(
        body: JSON.generate("number" => "1001")
      ).to_return(
        status: 201,
        body: JSON.generate("ecommerce_order" => { "id" => 10, "number" => "1001" })
      )

      order = orders.create(1, number: "1001")

      expect(order).to eq("id" => 10, "number" => "1001")
      expect(
        a_request(:post, "https://api.getgist.com/ecommerce/stores/1/orders")
          .with(body: JSON.generate("number" => "1001"))
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot store_id" do
      expect { orders.create(nil, number: "1001") }.to raise_error(ArgumentError, "store_id is required")
      expect { orders.create(".", number: "1001") }.to raise_error(ArgumentError, "store_id is invalid")
    end

    it "raises GistAPI::UnprocessableEntityError on a 200 errors body" do
      stub_request(:post, "https://api.getgist.com/ecommerce/stores/1/orders").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect { orders.create(1, number: "1001") }.to raise_error(GistAPI::UnprocessableEntityError)
    end
  end

  describe "#update" do
    it "patches attributes and unwraps the ecommerce_order envelope" do
      stub_request(:patch, "https://api.getgist.com/ecommerce/stores/1/orders/10").with(
        body: JSON.generate("status" => "shipped")
      ).to_return(
        status: 200,
        body: JSON.generate("ecommerce_order" => { "id" => 10, "status" => "shipped" })
      )

      order = orders.update(1, 10, status: "shipped")

      expect(order).to eq("id" => 10, "status" => "shipped")
      expect(
        a_request(:patch, "https://api.getgist.com/ecommerce/stores/1/orders/10")
          .with(body: JSON.generate("status" => "shipped"))
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot store_id or id" do
      expect { orders.update(nil, 10, status: "shipped") }
        .to raise_error(ArgumentError, "store_id is required")
      expect { orders.update(".", 10, status: "shipped") }
        .to raise_error(ArgumentError, "store_id is invalid")
      expect { orders.update(1, nil, status: "shipped") }
        .to raise_error(ArgumentError, "id is required")
      expect { orders.update(1, ".", status: "shipped") }
        .to raise_error(ArgumentError, "id is invalid")
    end

    it "percent-encodes slashes in store_id and id" do
      stub_request(:patch, "https://api.getgist.com/ecommerce/stores/s%2F1/orders/o%2F2").with(
        body: JSON.generate("status" => "shipped")
      ).to_return(
        status: 200,
        body: JSON.generate("ecommerce_order" => { "id" => "o/2", "status" => "shipped" })
      )

      order = orders.update("s/1", "o/2", status: "shipped")

      expect(order).to eq("id" => "o/2", "status" => "shipped")
      expect(
        a_request(:patch, "https://api.getgist.com/ecommerce/stores/s%2F1/orders/o%2F2")
          .with(body: JSON.generate("status" => "shipped"))
      ).to have_been_made.once
    end
  end
end

RSpec.describe GistAPI::Resources::EcommerceProducts do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:products) { client.ecommerce.products }

  describe "#find" do
    it "fetches a product and unwraps the ecommerce_product envelope" do
      stub_request(:get, "https://api.getgist.com/ecommerce/stores/1/products/3").to_return(
        status: 200,
        body: JSON.generate("ecommerce_product" => { "id" => 3, "title" => "Widget" })
      )

      product = products.find(1, 3)

      expect(product).to eq("id" => 3, "title" => "Widget")
      expect(
        a_request(:get, "https://api.getgist.com/ecommerce/stores/1/products/3")
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot store_id or id" do
      expect { products.find(nil, 3) }.to raise_error(ArgumentError, "store_id is required")
      expect { products.find(".", 3) }.to raise_error(ArgumentError, "store_id is invalid")
      expect { products.find(1, nil) }.to raise_error(ArgumentError, "id is required")
      expect { products.find(1, ".") }.to raise_error(ArgumentError, "id is invalid")
    end

    it "percent-encodes slashes in store_id and id" do
      stub_request(:get, "https://api.getgist.com/ecommerce/stores/s%2F1/products/p%2F2").to_return(
        status: 200,
        body: JSON.generate("ecommerce_product" => { "id" => "p/2" })
      )

      expect(products.find("s/1", "p/2")).to eq("id" => "p/2")
      expect(
        a_request(:get, "https://api.getgist.com/ecommerce/stores/s%2F1/products/p%2F2")
      ).to have_been_made.once
    end
  end

  describe "#create" do
    it "posts attributes and unwraps the ecommerce_product envelope" do
      stub_request(:post, "https://api.getgist.com/ecommerce/stores/1/products").with(
        body: JSON.generate("title" => "Widget")
      ).to_return(
        status: 201,
        body: JSON.generate("ecommerce_product" => { "id" => 3, "title" => "Widget" })
      )

      product = products.create(1, title: "Widget")

      expect(product).to eq("id" => 3, "title" => "Widget")
      expect(
        a_request(:post, "https://api.getgist.com/ecommerce/stores/1/products")
          .with(body: JSON.generate("title" => "Widget"))
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot store_id" do
      expect { products.create(nil, title: "Widget") }.to raise_error(ArgumentError, "store_id is required")
      expect { products.create(".", title: "Widget") }.to raise_error(ArgumentError, "store_id is invalid")
    end

    it "raises GistAPI::UnprocessableEntityError on a 200 errors body" do
      stub_request(:post, "https://api.getgist.com/ecommerce/stores/1/products").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect { products.create(1, title: "Widget") }.to raise_error(GistAPI::UnprocessableEntityError)
    end
  end

  describe "#update" do
    it "patches attributes and unwraps the ecommerce_product envelope" do
      stub_request(:patch, "https://api.getgist.com/ecommerce/stores/1/products/3").with(
        body: JSON.generate("title" => "Gadget")
      ).to_return(
        status: 200,
        body: JSON.generate("ecommerce_product" => { "id" => 3, "title" => "Gadget" })
      )

      product = products.update(1, 3, title: "Gadget")

      expect(product).to eq("id" => 3, "title" => "Gadget")
      expect(
        a_request(:patch, "https://api.getgist.com/ecommerce/stores/1/products/3")
          .with(body: JSON.generate("title" => "Gadget"))
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot store_id or id" do
      expect { products.update(nil, 3, title: "Gadget") }
        .to raise_error(ArgumentError, "store_id is required")
      expect { products.update(".", 3, title: "Gadget") }
        .to raise_error(ArgumentError, "store_id is invalid")
      expect { products.update(1, nil, title: "Gadget") }
        .to raise_error(ArgumentError, "id is required")
      expect { products.update(1, ".", title: "Gadget") }
        .to raise_error(ArgumentError, "id is invalid")
    end
  end
end

RSpec.describe GistAPI::Resources::EcommerceVariants do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:variants) { client.ecommerce.variants }

  describe "#find" do
    it "fetches a variant and unwraps the ecommerce_product_variant envelope" do
      stub_request(:get, "https://api.getgist.com/ecommerce/stores/1/products/2/variants/3").to_return(
        status: 200,
        body: JSON.generate("ecommerce_product_variant" => { "id" => 3, "sku" => "SKU-1" })
      )

      variant = variants.find(1, 2, 3)

      expect(variant).to eq("id" => 3, "sku" => "SKU-1")
      expect(
        a_request(:get, "https://api.getgist.com/ecommerce/stores/1/products/2/variants/3")
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot store_id, product_id or id" do
      expect { variants.find(nil, 2, 3) }.to raise_error(ArgumentError, "store_id is required")
      expect { variants.find(".", 2, 3) }.to raise_error(ArgumentError, "store_id is invalid")
      expect { variants.find(1, nil, 3) }.to raise_error(ArgumentError, "product_id is required")
      expect { variants.find(1, ".", 3) }.to raise_error(ArgumentError, "product_id is invalid")
      expect { variants.find(1, 2, nil) }.to raise_error(ArgumentError, "id is required")
      expect { variants.find(1, 2, ".") }.to raise_error(ArgumentError, "id is invalid")
    end

    it "percent-encodes slashes in store_id, product_id and id" do
      url = "https://api.getgist.com/ecommerce/stores/s%2F1/products/p%2F2/variants/v%2F3"
      stub_request(:get, url).to_return(
        status: 200,
        body: JSON.generate("ecommerce_product_variant" => { "id" => "v/3" })
      )

      expect(variants.find("s/1", "p/2", "v/3")).to eq("id" => "v/3")
      expect(a_request(:get, url)).to have_been_made.once
    end
  end

  describe "#create" do
    it "posts attributes and unwraps the ecommerce_product_variant envelope" do
      stub_request(:post, "https://api.getgist.com/ecommerce/stores/1/products/2/variants").with(
        body: JSON.generate("sku" => "SKU-1")
      ).to_return(
        status: 201,
        body: JSON.generate("ecommerce_product_variant" => { "id" => 3, "sku" => "SKU-1" })
      )

      variant = variants.create(1, 2, sku: "SKU-1")

      expect(variant).to eq("id" => 3, "sku" => "SKU-1")
      expect(
        a_request(:post, "https://api.getgist.com/ecommerce/stores/1/products/2/variants")
          .with(body: JSON.generate("sku" => "SKU-1"))
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot store_id or product_id" do
      expect { variants.create(nil, 2, sku: "SKU-1") }.to raise_error(ArgumentError, "store_id is required")
      expect { variants.create(".", 2, sku: "SKU-1") }.to raise_error(ArgumentError, "store_id is invalid")
      expect { variants.create(1, nil, sku: "SKU-1") }.to raise_error(ArgumentError, "product_id is required")
      expect { variants.create(1, ".", sku: "SKU-1") }.to raise_error(ArgumentError, "product_id is invalid")
    end

    it "raises GistAPI::UnprocessableEntityError on a 200 errors body" do
      stub_request(:post, "https://api.getgist.com/ecommerce/stores/1/products/2/variants").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect { variants.create(1, 2, sku: "SKU-1") }
        .to raise_error(GistAPI::UnprocessableEntityError)
    end
  end

  describe "#update" do
    it "patches attributes and unwraps the ecommerce_product_variant envelope" do
      stub_request(:patch, "https://api.getgist.com/ecommerce/stores/1/products/2/variants/3").with(
        body: JSON.generate("price" => "19.99")
      ).to_return(
        status: 200,
        body: JSON.generate("ecommerce_product_variant" => { "id" => 3, "price" => "19.99" })
      )

      variant = variants.update(1, 2, 3, price: "19.99")

      expect(variant).to eq("id" => 3, "price" => "19.99")
      expect(
        a_request(:patch, "https://api.getgist.com/ecommerce/stores/1/products/2/variants/3")
          .with(body: JSON.generate("price" => "19.99"))
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot store_id, product_id or id" do
      expect { variants.update(nil, 2, 3, price: "19.99") }
        .to raise_error(ArgumentError, "store_id is required")
      expect { variants.update(".", 2, 3, price: "19.99") }
        .to raise_error(ArgumentError, "store_id is invalid")
      expect { variants.update(1, nil, 3, price: "19.99") }
        .to raise_error(ArgumentError, "product_id is required")
      expect { variants.update(1, ".", 3, price: "19.99") }
        .to raise_error(ArgumentError, "product_id is invalid")
      expect { variants.update(1, 2, nil, price: "19.99") }
        .to raise_error(ArgumentError, "id is required")
      expect { variants.update(1, 2, ".", price: "19.99") }
        .to raise_error(ArgumentError, "id is invalid")
    end
  end
end

RSpec.describe GistAPI::Resources::EcommerceCategories do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:categories) { client.ecommerce.categories }

  describe "#find" do
    it "fetches a category and unwraps the ecommerce_category envelope" do
      stub_request(:get, "https://api.getgist.com/ecommerce/stores/1/categories/2").to_return(
        status: 200,
        body: JSON.generate("ecommerce_category" => { "id" => 2, "name" => "Sale" })
      )

      category = categories.find(1, 2)

      expect(category).to eq("id" => 2, "name" => "Sale")
      expect(
        a_request(:get, "https://api.getgist.com/ecommerce/stores/1/categories/2")
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot store_id or id" do
      expect { categories.find(nil, 2) }.to raise_error(ArgumentError, "store_id is required")
      expect { categories.find(".", 2) }.to raise_error(ArgumentError, "store_id is invalid")
      expect { categories.find(1, nil) }.to raise_error(ArgumentError, "id is required")
      expect { categories.find(1, ".") }.to raise_error(ArgumentError, "id is invalid")
    end

    it "percent-encodes slashes in id" do
      stub_request(:get, "https://api.getgist.com/ecommerce/stores/1/categories/c%2F2").to_return(
        status: 200,
        body: JSON.generate("ecommerce_category" => { "id" => "c/2" })
      )

      expect(categories.find(1, "c/2")).to eq("id" => "c/2")
      expect(
        a_request(:get, "https://api.getgist.com/ecommerce/stores/1/categories/c%2F2")
      ).to have_been_made.once
    end
  end

  describe "#create" do
    it "posts attributes and unwraps the ecommerce_category envelope" do
      stub_request(:post, "https://api.getgist.com/ecommerce/stores/1/categories").with(
        body: JSON.generate("name" => "Sale")
      ).to_return(
        status: 201,
        body: JSON.generate("ecommerce_category" => { "id" => 2, "name" => "Sale" })
      )

      category = categories.create(1, name: "Sale")

      expect(category).to eq("id" => 2, "name" => "Sale")
      expect(
        a_request(:post, "https://api.getgist.com/ecommerce/stores/1/categories")
          .with(body: JSON.generate("name" => "Sale"))
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot store_id" do
      expect { categories.create(nil, name: "Sale") }.to raise_error(ArgumentError, "store_id is required")
      expect { categories.create(".", name: "Sale") }.to raise_error(ArgumentError, "store_id is invalid")
    end

    it "raises GistAPI::UnprocessableEntityError on a 200 errors body" do
      stub_request(:post, "https://api.getgist.com/ecommerce/stores/1/categories").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect { categories.create(1, name: "Sale") }.to raise_error(GistAPI::UnprocessableEntityError)
    end
  end

  describe "#update" do
    it "patches attributes and unwraps the ecommerce_category envelope" do
      stub_request(:patch, "https://api.getgist.com/ecommerce/stores/1/categories/2").with(
        body: JSON.generate("name" => "Clearance")
      ).to_return(
        status: 200,
        body: JSON.generate("ecommerce_category" => { "id" => 2, "name" => "Clearance" })
      )

      category = categories.update(1, 2, name: "Clearance")

      expect(category).to eq("id" => 2, "name" => "Clearance")
      expect(
        a_request(:patch, "https://api.getgist.com/ecommerce/stores/1/categories/2")
          .with(body: JSON.generate("name" => "Clearance"))
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot store_id or id" do
      expect { categories.update(nil, 2, name: "Clearance") }
        .to raise_error(ArgumentError, "store_id is required")
      expect { categories.update(".", 2, name: "Clearance") }
        .to raise_error(ArgumentError, "store_id is invalid")
      expect { categories.update(1, nil, name: "Clearance") }
        .to raise_error(ArgumentError, "id is required")
      expect { categories.update(1, ".", name: "Clearance") }
        .to raise_error(ArgumentError, "id is invalid")
    end
  end
end

RSpec.describe GistAPI::Resources::EcommerceCarts do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:carts) { client.ecommerce.carts }

  describe "#create" do
    it "posts attributes and unwraps the ecommerce_cart envelope" do
      line_items = [{ "sku" => "SKU-1", "quantity" => 1 }]
      stub_request(:post, "https://api.getgist.com/ecommerce/stores/1/customers/2/cart").with(
        body: JSON.generate("line_items" => line_items)
      ).to_return(
        status: 201,
        body: JSON.generate("ecommerce_cart" => { "customer_id" => 2, "line_items" => line_items })
      )

      cart = carts.create(1, 2, line_items: line_items)

      expect(cart).to eq("customer_id" => 2, "line_items" => line_items)
      expect(
        a_request(:post, "https://api.getgist.com/ecommerce/stores/1/customers/2/cart")
          .with(body: JSON.generate("line_items" => line_items))
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot store_id or customer_id" do
      expect do
        carts.create(nil, 2, line_items: [])
      end.to raise_error(ArgumentError, "store_id is required")
      expect do
        carts.create(".", 2, line_items: [])
      end.to raise_error(ArgumentError, "store_id is invalid")
      expect do
        carts.create(1, nil, line_items: [])
      end.to raise_error(ArgumentError, "customer_id is required")
      expect do
        carts.create(1, ".", line_items: [])
      end.to raise_error(ArgumentError, "customer_id is invalid")
    end

    it "percent-encodes slashes in store_id and customer_id" do
      url = "https://api.getgist.com/ecommerce/stores/s%2F1/customers/c%2F2/cart"
      stub_request(:post, url).with(
        body: JSON.generate("line_items" => [])
      ).to_return(
        status: 201,
        body: JSON.generate("ecommerce_cart" => { "customer_id" => "c/2" })
      )

      cart = carts.create("s/1", "c/2", line_items: [])

      expect(cart).to eq("customer_id" => "c/2")
      expect(
        a_request(:post, url).with(body: JSON.generate("line_items" => []))
      ).to have_been_made.once
    end
  end

  describe "#delete" do
    it "deletes the customer's cart and unwraps the ecommerce_cart envelope" do
      stub_request(:delete, "https://api.getgist.com/ecommerce/stores/1/customers/2/cart").to_return(
        status: 200,
        body: JSON.generate("ecommerce_cart" => { "customer_id" => 2, "deleted" => true })
      )

      cart = carts.delete(1, 2)

      expect(cart).to eq("customer_id" => 2, "deleted" => true)
      expect(
        a_request(:delete, "https://api.getgist.com/ecommerce/stores/1/customers/2/cart")
          .with(body: nil)
      ).to have_been_made.once
    end

    it "raises ArgumentError for a nil or dot store_id or customer_id" do
      expect { carts.delete(nil, 2) }.to raise_error(ArgumentError, "store_id is required")
      expect { carts.delete(".", 2) }.to raise_error(ArgumentError, "store_id is invalid")
      expect { carts.delete(1, nil) }.to raise_error(ArgumentError, "customer_id is required")
      expect { carts.delete(1, ".") }.to raise_error(ArgumentError, "customer_id is invalid")
    end

    it "raises GistAPI::UnprocessableEntityError on a 200 errors body" do
      stub_request(:delete, "https://api.getgist.com/ecommerce/stores/1/customers/2/cart").to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect { carts.delete(1, 2) }.to raise_error(GistAPI::UnprocessableEntityError)
    end
  end
end
