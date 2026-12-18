# frozen_string_literal: true

module GistAPI
  module Resources
    class Stages < Base
      def list(pipeline_id)
        list_at(pipeline_path(pipeline_id, "stages"), nil, "stages")
      end

      def find(pipeline_id, id)
        http_get(stage_path(pipeline_id, id), envelope: "stage")
      end

      def create(pipeline_id, attrs = nil, **kwargs)
        http_post(pipeline_path(pipeline_id, "stages"), attributes(attrs, kwargs), envelope: "stage")
      end

      def update(pipeline_id, id, attrs = nil, **kwargs)
        http_patch(stage_path(pipeline_id, id), attributes(attrs, kwargs), envelope: "stage")
      end

      def delete(pipeline_id, id)
        http_delete(stage_path(pipeline_id, id), envelope: "stage")
      end

      private

      def pipeline_path(pipeline_id, *segments)
        path("pipelines", require_id!(pipeline_id, "pipeline_id"), *segments)
      end

      def stage_path(pipeline_id, id)
        path("pipelines", require_id!(pipeline_id, "pipeline_id"), "stages", require_id!(id))
      end
    end
  end
end
