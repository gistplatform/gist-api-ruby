# frozen_string_literal: true

module GistAPI
  module Resources
    # Namespace for the ecommerce resources; not a resource itself.
    class Ecommerce
      attr_reader :stores, :customers, :orders, :products, :variants, :categories, :carts

      def initialize(transport)
        @stores = EcommerceStores.new(transport)
        @customers = EcommerceCustomers.new(transport)
        @orders = EcommerceOrders.new(transport)
        @products = EcommerceProducts.new(transport)
        @variants = EcommerceVariants.new(transport)
        @categories = EcommerceCategories.new(transport)
        @carts = EcommerceCarts.new(transport)
      end

      def inspect
        "#<#{self.class}>"
      end
    end

    module EcommercePaths
      private

      def store_path(store_id, *segments)
        path("ecommerce", "stores", require_id!(store_id, "store_id"), *segments)
      end

      def store_record_path(store_id, collection, id)
        store = require_id!(store_id, "store_id")
        path("ecommerce", "stores", store, collection, require_id!(id))
      end

      def product_variants_path(store_id, product_id)
        store = require_id!(store_id, "store_id")
        path("ecommerce", "stores", store, "products", require_id!(product_id, "product_id"), "variants")
      end

      def product_variant_path(store_id, product_id, id)
        store = require_id!(store_id, "store_id")
        product = require_id!(product_id, "product_id")
        path("ecommerce", "stores", store, "products", product, "variants", require_id!(id))
      end

      def customer_cart_path(store_id, customer_id)
        store = require_id!(store_id, "store_id")
        path("ecommerce", "stores", store, "customers", require_id!(customer_id, "customer_id"), "cart")
      end
    end

    private_constant :EcommercePaths

    class EcommerceStores < Base
      include EcommercePaths

      def list
        list_at("/ecommerce/stores", nil, "ecommerce_stores")
      end

      def find(store_id)
        http_get(store_path(store_id), envelope: "ecommerce_store")
      end

      def create(attrs = nil, **kwargs)
        http_post("/ecommerce/stores", attributes(attrs, kwargs), envelope: "ecommerce_store")
      end

      def update(store_id, attrs = nil, **kwargs)
        http_patch(store_path(store_id), attributes(attrs, kwargs), envelope: "ecommerce_store")
      end
    end

    class EcommerceCustomers < Base
      include EcommercePaths

      def find(store_id, id)
        http_get(store_record_path(store_id, "customers", id), envelope: "ecommerce_customer")
      end

      def create(store_id, attrs = nil, **kwargs)
        http_post(store_path(store_id, "customers"), attributes(attrs, kwargs), envelope: "ecommerce_customer")
      end

      def update(store_id, id, attrs = nil, **kwargs)
        http_patch(
          store_record_path(store_id, "customers", id),
          attributes(attrs, kwargs),
          envelope: "ecommerce_customer"
        )
      end
    end

    class EcommerceOrders < Base
      include EcommercePaths

      def create(store_id, attrs = nil, **kwargs)
        http_post(store_path(store_id, "orders"), attributes(attrs, kwargs), envelope: "ecommerce_order")
      end

      def update(store_id, id, attrs = nil, **kwargs)
        http_patch(
          store_record_path(store_id, "orders", id),
          attributes(attrs, kwargs),
          envelope: "ecommerce_order"
        )
      end
    end

    class EcommerceProducts < Base
      include EcommercePaths

      def find(store_id, id)
        http_get(store_record_path(store_id, "products", id), envelope: "ecommerce_product")
      end

      def create(store_id, attrs = nil, **kwargs)
        http_post(store_path(store_id, "products"), attributes(attrs, kwargs), envelope: "ecommerce_product")
      end

      def update(store_id, id, attrs = nil, **kwargs)
        http_patch(
          store_record_path(store_id, "products", id),
          attributes(attrs, kwargs),
          envelope: "ecommerce_product"
        )
      end
    end

    class EcommerceVariants < Base
      include EcommercePaths

      def find(store_id, product_id, id)
        http_get(product_variant_path(store_id, product_id, id), envelope: "ecommerce_product_variant")
      end

      def create(store_id, product_id, attrs = nil, **kwargs)
        http_post(
          product_variants_path(store_id, product_id),
          attributes(attrs, kwargs),
          envelope: "ecommerce_product_variant"
        )
      end

      def update(store_id, product_id, id, attrs = nil, **kwargs)
        http_patch(
          product_variant_path(store_id, product_id, id),
          attributes(attrs, kwargs),
          envelope: "ecommerce_product_variant"
        )
      end
    end

    class EcommerceCategories < Base
      include EcommercePaths

      def find(store_id, id)
        http_get(store_record_path(store_id, "categories", id), envelope: "ecommerce_category")
      end

      def create(store_id, attrs = nil, **kwargs)
        http_post(store_path(store_id, "categories"), attributes(attrs, kwargs), envelope: "ecommerce_category")
      end

      def update(store_id, id, attrs = nil, **kwargs)
        http_patch(
          store_record_path(store_id, "categories", id),
          attributes(attrs, kwargs),
          envelope: "ecommerce_category"
        )
      end
    end

    class EcommerceCarts < Base
      include EcommercePaths

      def create(store_id, customer_id, attrs = nil, **kwargs)
        http_post(customer_cart_path(store_id, customer_id), attributes(attrs, kwargs), envelope: "ecommerce_cart")
      end

      def delete(store_id, customer_id)
        http_delete(customer_cart_path(store_id, customer_id), envelope: "ecommerce_cart")
      end
    end
  end
end
