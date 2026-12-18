# frozen_string_literal: true

module GistAPI
  module Resources
    class CompanyProperties < Base
      def list
        list_at("/company_properties", nil, "company_properties")
      end

      def create(attrs = nil, **kwargs)
        http_post("/company_properties", attributes(attrs, kwargs), envelope: "company_property")
      end
    end
  end
end
