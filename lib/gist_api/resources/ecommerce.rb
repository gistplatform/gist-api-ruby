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

    class EcommerceStores < Base
    end

    class EcommerceCustomers < Base
    end

    class EcommerceOrders < Base
    end

    class EcommerceProducts < Base
    end

    class EcommerceVariants < Base
    end

    class EcommerceCategories < Base
    end

    class EcommerceCarts < Base
    end
  end
end
