# frozen_string_literal: true

require_relative "lib/gist_api/version"

Gem::Specification.new do |spec|
  spec.name = "gist_api"
  spec.version = GistAPI::VERSION
  spec.authors = ["Gist"]
  spec.email = ["support@getgist.com"]

  spec.summary = "Ruby client for the Gist REST API"
  spec.description = "A dependency-free Ruby client for the Gist REST API (api.getgist.com): " \
                     "contacts, conversations, events, tags, subscription types, segments, forms, " \
                     "campaigns, teams and teammates."
  spec.homepage = "https://github.com/gistplatform/gist-api-ruby"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 2.7"

  spec.metadata["homepage_uri"] = spec.homepage
  spec.metadata["source_code_uri"] = spec.homepage
  spec.metadata["changelog_uri"] = "https://github.com/gistplatform/gist-api-ruby/blob/master/CHANGELOG.md"
  spec.metadata["bug_tracker_uri"] = "https://github.com/gistplatform/gist-api-ruby/issues"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir.chdir(__dir__) { Dir["lib/**/*.rb"] } +
               %w[README.md CHANGELOG.md LICENSE].select { |f| File.exist?(File.join(__dir__, f)) }
  spec.require_paths = ["lib"]
end
