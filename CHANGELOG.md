# Changelog

## 1.0.0 (unreleased)

### Fixed

- Query string values are URL-encoded.
- List calls keep their pagination metadata.
- Empty and non-JSON responses are handled without crashing.
- Read timeout is 30 seconds with a 5 second connect timeout.
- A missing identifier raises `ArgumentError` instead of returning `nil`.
- The gem is installable from RubyGems.

### Added

- Typed errors: `GistAPI::ApiError` subclasses and `GistAPI::ConnectionError`.
- Safe retries for rate limits, connection failures and idempotent GET requests.
- `GistAPI::List` with `next_page`, `next_page?` and `auto_paging_each`.
- `contacts.batch_status`.
- Client options `base_url`, `open_timeout`, `read_timeout` and `max_retries`.
- `User-Agent` request header.
- Ruby 2.7–4.0 support with no runtime dependencies.
- CI and release workflows.

### Changed

- Renamed to the `gist_api` gem and `GistAPI` module.
- Idiomatic method names; see README "Upgrading from 0.2".
- ActiveSupport is no longer loaded.

## 0.2.0

The original gist-api-ruby client (never published on RubyGems).
