# frozen_string_literal: true

require "pathname"
require "stringio"
require "tempfile"

RSpec.describe GistAPI::Resources::Assets do
  let(:client) { GistAPI::Client.new(access_token: "tok") }
  let(:upload_url) { "https://api.getgist.com/assets" }
  let(:asset) do
    { "url" => "https://cdn.getgist.com/a.png", "content_type" => "image/png", "size" => 3 }
  end

  def capture_upload
    captured = {}
    stub_request(:post, upload_url).to_return do |request|
      captured[:body] = request.body
      captured[:headers] = request.headers
      { status: 201, body: JSON.generate("asset" => asset) }
    end
    result = yield
    [result, captured]
  end

  def header_value(headers, name)
    pair = headers.find { |key, _| key.downcase == name.downcase }
    pair&.last
  end

  describe "#upload" do
    it "uploads a file from a path using the basename as filename" do
      tempfile = Tempfile.new(["avatar", ".png"])
      tempfile.binmode
      tempfile.write("abc")
      tempfile.close
      captured = {}
      stub_request(:post, upload_url).to_return do |request|
        captured[:body] = request.body
        { status: 201, body: JSON.generate("asset" => asset) }
      end

      result = client.assets.upload(tempfile.path)

      expect(result).to eq(asset)
      expect(captured[:body]).to include("filename=\"#{File.basename(tempfile.path)}\"")
      expect(captured[:body]).to include("\r\n\r\nabc\r\n")
      expect(a_request(:post, upload_url)).to have_been_made.once
    ensure
      tempfile&.unlink
    end

    it "accepts a Pathname" do
      tempfile = Tempfile.new(["avatar", ".png"])
      tempfile.binmode
      tempfile.write("abc")
      tempfile.close
      captured = {}
      stub_request(:post, upload_url).to_return do |request|
        captured[:body] = request.body
        { status: 201, body: JSON.generate("asset" => asset) }
      end

      result = client.assets.upload(Pathname.new(tempfile.path))

      expect(result).to eq(asset)
      expect(captured[:body]).to include("filename=\"#{File.basename(tempfile.path)}\"")
    ensure
      tempfile&.unlink
    end

    it "uploads from a StringIO with the default filename upload" do
      io = StringIO.new("hello")
      result, captured = capture_upload { client.assets.upload(io) }

      expect(result).to eq(asset)
      expect(captured[:body]).to include("Content-Disposition: form-data; name=\"file\"; filename=\"upload\"")
      expect(captured[:body]).to include("Content-Type: application/octet-stream\r\n\r\nhello\r\n")
      expect(io).not_to be_closed
      expect(io.pos).to eq(5)
    end

    it "uploads from an open File without closing or rewinding it" do
      tempfile = Tempfile.new(["report", ".txt"])
      tempfile.binmode
      tempfile.write("abc")
      tempfile.close
      File.open(tempfile.path, "rb") do |file|
        result, captured = capture_upload { client.assets.upload(file) }

        expect(result).to eq(asset)
        expect(file.closed?).to be(false)
        expect(file.pos).to eq(3)
        expect(captured[:body]).to include("filename=\"#{File.basename(file.path)}\"")
      end
    ensure
      tempfile&.unlink
    end

    it "uses an explicit filename and content_type" do
      io = StringIO.new("pdf-bytes")
      result, captured = capture_upload do
        client.assets.upload(io, filename: "report.pdf", content_type: "application/pdf")
      end

      expect(result).to eq(asset)
      expect(captured[:body]).to include(
        "Content-Disposition: form-data; name=\"file\"; filename=\"report.pdf\"\r\n" \
        "Content-Type: application/pdf\r\n\r\npdf-bytes\r\n"
      )
    end

    it "removes line breaks from content_type so it can't add part headers" do
      _, captured = capture_upload do
        client.assets.upload(StringIO.new("x"), filename: "a.png", content_type: "image/png\r\nX-Injected: 1")
      end

      expect(captured[:body]).to include("Content-Type: image/pngX-Injected: 1\r\n\r\nx\r\n")
      expect(captured[:body]).not_to include("\r\nX-Injected")
    end

    it "sends the exact binary multipart body with its Content-Type and Content-Length" do
      allow(SecureRandom).to receive(:hex).with(16).and_return("abc")
      io = StringIO.new("\xFF\x00\x01".b)
      _, captured = capture_upload do
        client.assets.upload(io, filename: "bin.dat")
      end
      expected = String.new(encoding: Encoding::BINARY)
      expected << "--GistAPI-abc\r\n".b
      expected << "Content-Disposition: form-data; name=\"file\"; filename=\"bin.dat\"\r\n".b
      expected << "Content-Type: application/octet-stream\r\n\r\n".b
      expected << "\xFF\x00\x01".b
      expected << "\r\n--GistAPI-abc--\r\n".b

      expect(captured[:body].bytes).to eq(expected.bytes)
      expect(captured[:body]).to eq(expected)
      expect(captured[:body].encoding).to eq(Encoding::BINARY)
      expect(header_value(captured[:headers], "Content-Type")).to eq("multipart/form-data; boundary=GistAPI-abc")
      expect(header_value(captured[:headers], "Content-Length").to_i).to eq(expected.bytesize)
    end

    it "sanitises quotes, newlines and backslashes in the filename" do
      io = StringIO.new("data")
      _, captured = capture_upload do
        client.assets.upload(io, filename: "a\"b\nc\\d\r")
      end

      expect(captured[:body]).to include("filename=\"a%22bc%5Cd\"\r\n")
    end

    it "raises ArgumentError for a non-IO, non-path value" do
      expect { client.assets.upload(42) }.to raise_error(ArgumentError, "file must be an IO or a path")
      expect(a_request(:post, upload_url)).not_to have_been_made
    end

    it "does not retry a 503" do
      allow_any_instance_of(GistAPI::Transport).to receive(:pause)
      stub_request(:post, upload_url).to_return(
        status: 503,
        body: JSON.generate("status" => "error", "errors" => "Unavailable")
      )

      expect { client.assets.upload(StringIO.new("abc")) }.to raise_error(GistAPI::ServerError)
      expect(a_request(:post, upload_url)).to have_been_made.once
    end

    it "raises UnprocessableEntityError for an HTTP 200 errors body" do
      stub_request(:post, upload_url).to_return(
        status: 200,
        body: JSON.generate("errors" => ["x"])
      )

      expect { client.assets.upload(StringIO.new("abc")) }
        .to raise_error(GistAPI::UnprocessableEntityError)
      expect(a_request(:post, upload_url)).to have_been_made.once
    end

    it "returns the unwrapped asset hash" do
      stub_request(:post, upload_url).to_return(
        status: 201,
        body: JSON.generate("asset" => asset, "extra" => "ignored")
      )

      result = client.assets.upload(StringIO.new("abc"))

      expect(result).to eq(asset)
    end
  end
end
