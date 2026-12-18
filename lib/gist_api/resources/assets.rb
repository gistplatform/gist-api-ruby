# frozen_string_literal: true

require "pathname"

module GistAPI
  module Resources
    class Assets < Base
      def upload(file, filename: nil, content_type: nil)
        data, default_filename = read_file(file)
        multipart = {
          field: "file",
          data: data,
          filename: filename || default_filename,
          content_type: content_type || "application/octet-stream"
        }
        body = @transport.request(:post, "/assets", multipart: multipart, expect: "asset")
        unwrap(body, "asset")
      end

      private

      def read_file(file)
        if file.is_a?(String) || file.is_a?(Pathname)
          [File.binread(file.to_s), File.basename(file.to_s)]
        elsif file.respond_to?(:read)
          [file.read, io_filename(file)]
        else
          raise ArgumentError, "file must be an IO or a path"
        end
      end

      def io_filename(file)
        path = file.path if file.respond_to?(:path)
        return "upload" unless path.is_a?(String) && !path.empty?

        File.basename(path)
      end
    end
  end
end
