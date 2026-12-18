# gist_api

A dependency-free Ruby client for the [Gist API](https://developers.getgist.com/) — contacts, conversations, events, tags, subscription types, segments, forms, campaigns, teams and teammates.

## Installation

Add the gem to your bundle:

```ruby
gem "gist_api"
```

Or install it directly:

```sh
gem install gist_api
```

## Quick start

```ruby
require "gist_api"

client = GistAPI::Client.new(access_token: ENV.fetch("GIST_API_KEY"))

contact = client.contacts.create(email: "ada@example.com", name: "Ada Lovelace")
contact["id"] # => 42

client.contacts.list(per_page: 50).each do |record|
  puts record["email"]
end
```

Resource methods return plain Hashes with string keys: the API's JSON with its outer wrapper removed. List methods return a `GistAPI::List` (see [Pagination](#pagination)). Methods that take attributes accept keyword arguments or a single Hash, and API fields pass straight through. `client.inspect` never includes the access token.

## Configuration

`GistAPI::Client.new` accepts:

| Option | Default | Description |
| --- | --- | --- |
| `access_token` | required | API key or OAuth access token. Raw tokens and `"Bearer <token>"` are both accepted; the gem always sends `Authorization: Bearer <token>`. |
| `base_url` | `"https://api.getgist.com"` | API base URL. A trailing slash is stripped. Credentials, query strings and fragments are rejected. |
| `open_timeout` | `5` | Connection open timeout in seconds. |
| `read_timeout` | `30` | Response read timeout in seconds. |
| `max_retries` | `2` | Extra attempts for retryable failures. Set to `0` to disable retries. |

```ruby
client = GistAPI::Client.new(
  access_token: "your-token",
  base_url: "https://api.getgist.com",
  open_timeout: 5,
  read_timeout: 30,
  max_retries: 2
)
```

Invalid options (blank or malformed token, non-HTTP base URL or one with credentials, query or fragment, non-positive timeouts, negative or non-integer `max_retries`) raise `ArgumentError`.

## Authentication

Use an API key from the Gist dashboard: [Settings → API key](https://app.getgist.com/projects/_/settings/api-key). API keys work on every endpoint.

OAuth access tokens also work, but the API does not grant OAuth scopes for `events.track`, subscription types, segments, forms or campaigns; calls to those resources with an OAuth token return `401` (`GistAPI::AuthenticationError`).

The API rate limit is 100 requests per 10 seconds per workspace. Requests over the limit return `429` (`GistAPI::RateLimitError`); the client retries them as described under [Retries](#retries).

## Contacts

```ruby
# List contacts (accepts query params such as page, per_page, order, order_by)
contacts = client.contacts.list(per_page: 50, page: 1)
contacts.each { |contact| puts contact["email"] }

# Find by id, email or user_id
client.contacts.find(42)
client.contacts.find_by(email: "ada@example.com")
client.contacts.find_by(user_id: "user-123")

# Create or update (upsert) by id, email or user_id
client.contacts.create(email: "ada@example.com", name: "Ada Lovelace")
client.contacts.create(id: 42, name: "Ada Byron")
client.contacts.create(user_id: "user-123", email: "ada@example.com")

# Delete by id, email or user_id
# Deletes run in the background: find can still return the contact for a few seconds
client.contacts.delete(42)
client.contacts.delete_by(email: "ada@example.com")
client.contacts.delete_by(user_id: "user-123")

# Batch create and check the import status
batch = client.contacts.batch_create(
  contacts: [{ email: "ada@example.com" }, { email: "grace@example.com" }]
)
client.contacts.batch_status(batch["batch_id"])
```

`find_by` and `delete_by` take exactly one of `email:` or `user_id:` and raise `ArgumentError` otherwise; a missing or blank `id` also raises `ArgumentError`.

## Conversations

```ruby
# List conversations (status, order, order_by, page, per_page,
# updated_since, created_since, starting_after)
client.conversations.list(status: "open", per_page: 20, page: 1)
client.conversations.list(order: "asc", order_by: "updated_at", updated_since: 1_700_000_000)
client.conversations.list(starting_after: "opaque-cursor")

# Find, create and delete
id = 101
client.conversations.find(id)
client.conversations.create(from: { email: "ada@example.com" }, body: "Hello")
client.conversations.delete(id)

# Close, snooze and reopen a conversation
client.conversations.update(id, state: "closed", teammate_id: 9)
client.conversations.update(id, state: "snoozed", snooze_until: 1_800_000_000, teammate_id: 9)
client.conversations.update(id, state: "open", teammate_id: 9)

# Messages and replies (message_type "reply" or "note")
client.conversations.messages(id, per_page: 50)
client.conversations.messages(id, with_notes: true) # include notes
client.conversations.reply(
  id,
  message_type: "reply",
  from: { type: "teammate", teammate_id: 9 },
  body: "Hi Ada!"
)
client.conversations.reply(
  id,
  message_type: "note",
  from: { type: "teammate", teammate_id: 9 },
  body: "Follow up next week"
)

# Assignment and priority
client.conversations.assign(id, teammate_id: 9, assignee_id: 9, assignee_type: "teammate")
client.conversations.unassign(id, teammate_id: 9) # sends assignee_id: nil
client.conversations.prioritize(id, teammate_id: 9, priority: "priority")

# Conversation counts
client.conversations.counts
client.conversations.team_counts
client.conversations.teammate_counts

# Tag and untag a message
client.conversations.tag(id, message_id: 500, tags: "vip, trial")
# Conversation tags are separate from contact tags: take tag_id from the
# conversation's "tags", not from tags.list
client.conversations.untag(id, message_id: 500, tag_id: 12)
```

## Events

```ruby
# List events; event_type: "all" includes built-in events
client.events.list(event_type: "all", per_page: 50)

# Track an event
client.events.track(
  event_name: "Clicked Signup Button",
  email: "ada@example.com",
  properties: { plan: "pro" }
)
```

## Tags

```ruby
# List, create and rename tags
client.tags.list(per_page: 50)
tag = client.tags.create(name: "VIP")
client.tags.update(tag["id"], name: "VIP customers")

# Tag contacts (creates the tag if needed); pass id: to use an existing tag
client.tags.tag_contacts(name: "VIP", contacts: [{ email: "ada@example.com" }])
client.tags.tag_contacts(id: 727, name: "VIP", contacts: [{ id: 42 }, { user_id: "user-123" }])

# Remove a tag from contacts
client.tags.untag_contacts(name: "VIP", contacts: [{ email: "ada@example.com" }])
client.tags.untag_contacts(id: 727, name: "VIP", contacts: [{ id: 42 }])

# Delete a tag
client.tags.delete(tag["id"])
```

## Subscription types

```ruby
client.subscription_types.list
client.subscription_types.find(43)

# Subscribe or unsubscribe a contact by email, user_id or contact_id
client.subscription_types.subscribe(43, email: "ada@example.com")
client.subscription_types.subscribe(43, user_id: "user-123")
client.subscription_types.subscribe(43, contact_id: 42)
client.subscription_types.unsubscribe(43, email: "ada@example.com")
```

## Segments

```ruby
client.segments.list(page: 1, per_page: 20, include_count: true)
client.segments.find(7, include_count: true)
```

## Forms

```ruby
client.forms.list(page: 1, per_page: 20)
client.forms.find(42161287)
client.forms.submissions(42161287, page: 1, per_page: 50, subscription_state: "active")
client.forms.subscribe(
  42161287,
  fields: { name: "Ada", email: "ada@example.com" }
)
```

## Campaigns

```ruby
client.campaigns.list(page: 1, per_page: 20)
client.campaigns.find(39)
client.campaigns.subscribe(39, email: "ada@example.com")
client.campaigns.subscribe(39, user_id: "user-123")
```

## Teams

```ruby
client.teams.list
client.teams.find(814865)
```

## Teammates

```ruby
client.teammates.list
client.teammates.find(9539)
```

## Pagination

List methods return a `GistAPI::List`, which wraps the records from **one page** and includes `Enumerable` (`each`, `map`, `first`, `to_a`, plus `size`, `length`, `empty?` and `[]`). The pagination metadata from the response is available as `list.pages` (a Hash of links, read from `pages` or `page`).

```ruby
page = client.contacts.list(per_page: 2)

page.each { |contact| puts contact["email"] }
page.size
page.next_page? # => true or false
next_page = page.next_page # => another GistAPI::List, or nil

# Iterate over every page (follows pages["next"] until there is no next page)
page.auto_paging_each do |contact|
  puts contact["email"]
end

# Without a block, auto_paging_each returns an Enumerator
all_contacts = page.auto_paging_each.to_a
```

### Conversations cursor

`conversations.list` accepts `starting_after` for cursor pagination. Send the same `order` and `order_by` with every request; cursors only work with `order_by: "updated_at"` or `"created_at"`. When more rows exist, `pages` contains `starting_after` (and a `next` link):

```ruby
params = { order: "asc", order_by: "updated_at", updated_since: 1_700_000_000 }
loop do
  conversations = client.conversations.list(**params)
  conversations.each { |conversation| puts conversation["id"] }

  cursor = conversations.pages["starting_after"]
  break if cursor.nil? || cursor.empty?

  params[:starting_after] = cursor
end
```

`next_page` and `auto_paging_each` also work for conversations because they follow the `pages["next"]` link, which already carries the cursor.

## Errors

All errors inherit from `GistAPI::Error`.

| Class | HTTP status | Notes |
| --- | --- | --- |
| `GistAPI::Error` | — | Base class for all gem errors. |
| `GistAPI::ApiError` | any non-2xx | Base API error class; other statuses raise it directly. Exposes `status`, `headers` (lowercase keys), `body`, `errors`, `code` and `message`. |
| `GistAPI::BadRequestError` | 400 | |
| `GistAPI::AuthenticationError` | 401 | Invalid token, or an OAuth token on a resource it cannot access. |
| `GistAPI::PermissionError` | 403 | |
| `GistAPI::NotFoundError` | 404 | |
| `GistAPI::UnprocessableEntityError` | 422, or 200 with `errors` | Also raised when the API answers HTTP 200 with an `errors` list instead of the record (`status` is then 200). |
| `GistAPI::RateLimitError` | 429 | Adds `limit` and `reset_at` (from `X-RateLimit-Limit` and `X-RateLimit-Reset`). |
| `GistAPI::ServerError` | 5xx | |
| `GistAPI::ConnectionError` | — | Timeouts, refused connections, DNS and TLS failures; the original exception is available as `cause`. |

Some API failures come back as HTTP 200 with a body like `{"errors": ["Something went wrong. Please try again later."]}`. When a method expects a record (or a list) and gets that instead, it raises `GistAPI::UnprocessableEntityError` whose message is the first error message in the body, or "The API returned errors with HTTP 200" when the body has none. Methods that return the whole response body (`contacts.batch_status` and the `subscribe` calls) return such a body unchanged.

Misuse raises `ArgumentError` (a missing or blank `id`, `find_by` with zero or two identifiers, invalid client options). A 2xx response with invalid JSON raises `GistAPI::ApiError`; an empty 2xx response returns `nil`.

```ruby
begin
  client.contacts.find(42)
rescue GistAPI::NotFoundError => e
  puts "Contact not found (HTTP #{e.status}): #{e.message}"
rescue GistAPI::RateLimitError => e
  puts "Rate limited; limit=#{e.limit} reset_at=#{e.reset_at}"
rescue GistAPI::ApiError => e
  puts "API error (HTTP #{e.status}): #{e.message} code=#{e.code}"
rescue GistAPI::ConnectionError => e
  puts "Could not reach Gist: #{e.message} (caused by #{e.cause&.class})"
end
```

## Retries

The client makes up to `max_retries` extra attempts (default `2`; `0` disables retries):

- **429 on any method** waits until the `X-RateLimit-Reset` timestamp (at most 10 seconds) when it is in the future; without that header, or when the timestamp is in the past, it uses the exponential fallback (1 second, 2 seconds, and so on, capped at 10 seconds).
- **Connection never established** (open timeout, refused connection, DNS failure) on any method retries with backoff `0.5 s × 2^attempt` plus up to 25% jitter, capped at 10 seconds.
- **GET only** retries failures after the connection is open (read timeouts, connection resets, malformed or truncated responses) and `502`, `503` or `504` responses.
- **TLS failures while connecting** (for example a certificate that fails verification) are never retried.
- **POST, PATCH and DELETE are never retried** after the request may have reached the server. `500` and other `4xx` responses are never retried.

After the last attempt the final error is raised (`GistAPI::ApiError` subclass or `GistAPI::ConnectionError`).

## Thread safety

One `GistAPI::Client` can be shared across threads. Resource objects are built once and hold no per-request state, and every request uses its own `Net::HTTP` connection. There is no connection pooling.

## Ruby versions

Ruby 2.7 and later, tested on 2.7, 3.4 and 4.0. The gem has no runtime dependencies and uses only the standard library (`net/http`, `json`, `uri`).

## Upgrading from 0.2 (gist-api-ruby)

In 1.0 the gem is named `gist_api` and the module is `GistAPI` (the 0.2 gem was `gist-api-ruby` with module `Gist`).

| 0.2 (`gist-api-ruby`) | 1.0 (`gist_api`) |
| --- | --- |
| `require "gist-api-ruby"` | `require "gist_api"` |
| `Gist::Client.new(access_token: "Bearer t")` | `GistAPI::Client.new(access_token: "t")` |
| `contacts.find(id:)` | `contacts.find(id)` |
| `contacts.find(email:)` / `contacts.find(user_id:)` | `contacts.find_by(email:)` / `contacts.find_by(user_id:)` |
| `contacts.find_all(...)` | `contacts.list(...)` |
| `contacts.create(params:)` / `contacts.update(params:)` | `contacts.create(...)` (creates or updates) |
| `contacts.delete(id:)` | `contacts.delete(id)` |
| `contacts.delete(email:)` / `contacts.delete(user_id:)` | `contacts.delete_by(email:)` / `contacts.delete_by(user_id:)` |
| `contacts.create_in_batch(params:)` / `contacts.update_in_batch(params:)` | `contacts.batch_create(contacts: [...])` |
| `conversations.find_all` | `conversations.list` |
| `conversations.find(id:)` | `conversations.find(id)` |
| `conversations.create(params:)` | `conversations.create(...)` |
| `conversations.update(id:, params:)` / `conversations.change_status(id:, params:)` | `conversations.update(id, ...)` |
| `conversations.find_all_messages(id:)` | `conversations.messages(id)` |
| `conversations.add_reply(id:, params:)` | `conversations.reply(id, ...)` |
| `conversations.assign(id:, params:)` / `conversations.unassign(id:, params:)` | `conversations.assign(id, ...)` / `conversations.unassign(id, ...)` |
| `conversations.priority(id:, params:)` | `conversations.prioritize(id, ...)` |
| `conversations.global_counts` / `conversations.teams_count` / `conversations.teammates_count` | `conversations.counts` / `conversations.team_counts` / `conversations.teammate_counts` |
| `conversations.apply_tag(id:, params:)` / `conversations.remove_tag(id:, params:)` | `conversations.tag(id, ...)` / `conversations.untag(id, ...)` |
| `conversations.delete(id:)` | `conversations.delete(id)` |
| `events.find_all` | `events.list(event_type: "all")` |
| `events.track(params:)` | `events.track(...)` |
| `tags.find_all` | `tags.list` |
| `tags.create(params:)` | `tags.create(name:)` |
| `tags.update(params:)` | `tags.update(id, name:)` |
| `tags.apply_to_contact(params:)` | `tags.tag_contacts(name:, contacts:)` |
| `tags.remove_from_contact(params:)` | `tags.untag_contacts(name:, contacts:)` |
| `tags.delete(id:)` | `tags.delete(id)` |
| `subscription_types.find_all` | `subscription_types.list` |
| `subscription_types.find(id:)` | `subscription_types.find(id)` |
| `subscription_types.add_contact(id:, params:)` | `subscription_types.subscribe(id, ...)` / `subscription_types.unsubscribe(id, ...)` |
| `segments.find_all(page:, per_page:, includes_count:)` | `segments.list(page:, per_page:, include_count:)` |
| `segments.find(id:, include_count:)` | `segments.find(id, include_count:)` |
| `forms.find_all` | `forms.list` |
| `forms.find(id:)` | `forms.find(id)` |
| `forms.subscribe_to_a_form(id:, params:)` | `forms.subscribe(id, ...)` |
| `forms.find_submissions(id:)` | `forms.submissions(id)` |
| `campaigns.find_all` | `campaigns.list` |
| `campaigns.find(id:)` | `campaigns.find(id)` |
| `campaigns.subscribe(params:)` | `campaigns.subscribe(id, email: ...)` |
| `teams.find_all` / `teammates.find_all` | `teams.list` / `teammates.list` |
| `teams.find(id:)` / `teammates.find(id:)` | `teams.find(id)` / `teammates.find(id)` |

Also:

- `Gist::ApiError` (raw response body as `message`) is replaced by `GistAPI::ApiError` and its typed subclasses (see [Errors](#errors)).
- List methods return `GistAPI::List` instead of an Array. It is still Enumerable; call `to_a` if you need a plain Array.
- ActiveSupport is no longer loaded by the gem.

## Development

```sh
bundle install
bundle exec rake # runs RSpec and RuboCop
```

`script/smoke.rb` is a manual smoke test against a live API. It creates, updates and deletes contacts, conversations, events and tags in the workspace, so never run it in CI:

```sh
GIST_API_KEY=your-api-key ruby script/smoke.rb
# Optional: GIST_API_BASE_URL=https://api.getgist.com
```

## Releasing

1. Bump the version in `lib/gist_api/version.rb` and add a matching section to `CHANGELOG.md`, for example `## 1.0.1 (2026-12-18)` or `## 1.0.1 (unreleased)`.
2. Merge the change to the default branch.
3. Push a tag matching the version (`vX.Y.Z`), for example `git tag v1.0.1 && git push origin v1.0.1`.

The `.github/workflows/release.yml` workflow checks that the tag matches `GistAPI::VERSION`, runs the specs, builds the gem, publishes it to RubyGems with trusted publishing (no API key) and creates a GitHub release whose notes are the matching `CHANGELOG.md` section.

One-time setup: on rubygems.org add a trusted publisher for the `gist_api` gem with repository `gistplatform/gist-api-ruby`, workflow `release.yml`, and no environment.

## License

MIT. See [LICENSE](LICENSE).
