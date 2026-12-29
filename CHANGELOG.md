# Changelog

## 1.2.0 (2026-12-29)

### Added

- Native coverage for all 59 remaining public API operations: article redirects; collection and Help Center contents; ticket types, states and tickets (search, creation, conversion, updates, notes, assignment, status, linking, sharing and deletion); ideas and idea issues; insights and transcript extractions; Feedback boards, roadmap and posts; and news shipping previews.
- Caller-controlled preview, review, confirmation and versioned operations require explicit caller-supplied IDs, versions, reviews, confirmation flags and credentials. Previews do not write, and the gem never infers approval, chains follow-up actions or polls; writes are not replayed after an uncertain delivery.

## 1.1.0 (unreleased)

### Added

- Companies: `companies` (list, find, find_by external_id or domain, create or update, update, delete, contacts) and `company_properties` (list, create).
- Contact companies: `contacts.companies`, `contacts.add_company` and `contacts.remove_company`.
- Notes on contacts and companies: `contact_notes` and `company_notes`.
- Deals and pipelines: `deals` (with `find_by(external_id:)`), `pipelines` and `stages`.
- Help center content: `articles` (with `search` and `settings`) and `collections`.
- News: `news_centers` and `news_items`.
- File uploads: `assets.upload`.
- Ecommerce: `ecommerce.stores`, `customers`, `orders`, `products`, `variants`, `categories` and `carts`.
- `conversations.search` with paging, `campaigns.unsubscribe`, `teammates.find_by(email:)` and `client.token_info`.

### Fixed

- Ids that contain a dot are sent percent-encoded. The API read everything from the first dot as a format, so an id such as `"a.b"` reached it as `"a"` and could match a different record.

## 1.0.1 (unreleased)

### Fixed

- A call that gets HTTP 200 with an `errors` list instead of the record raises `GistAPI::UnprocessableEntityError` (status 200) instead of returning the error body. The public API sends some failures this way, for example when `contacts.create` or `conversations.tag` fails on the server. List calls and `next_page` raise the same way when the list key is missing.
- An error whose `errors` list holds plain strings uses the first one as its message.

## 1.0.0 (2026-12-18)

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
