# frozen_string_literal: true

module GistAPI
  module Resources
    # Notes on a contact or a company; parent is "contacts" or "companies".
    class Notes < Base
      def initialize(transport, parent)
        super(transport)
        @parent = parent
      end
    end
  end
end
