# frozen_string_literal: true

module GistAPI
  module Resources
    class Pipelines < Base
      def list
        list_at("/pipelines", nil, "pipelines")
      end

      def find(id)
        http_get(path("pipelines", require_id!(id)), envelope: "pipeline")
      end

      def create(attrs = nil, **kwargs)
        http_post("/pipelines", attributes(attrs, kwargs), envelope: "pipeline")
      end

      def update(id, attrs = nil, **kwargs)
        http_patch(path("pipelines", require_id!(id)), attributes(attrs, kwargs), envelope: "pipeline")
      end

      def delete(id)
        http_delete(path("pipelines", require_id!(id)), envelope: "pipeline")
      end
    end
  end
end
