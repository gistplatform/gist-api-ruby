# frozen_string_literal: true

module GistAPI
  module Resources
    class HelpCenter < Base
      def contents(**params)
        list_at("/help_center/contents", params, "items")
      end

      def update_contents(attrs = nil, **kwargs)
        http_patch("/help_center/contents", attributes(attrs, kwargs), expect: "success")
      end
    end
  end
end
