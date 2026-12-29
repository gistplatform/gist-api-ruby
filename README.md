# gist_api

A dependency-free Ruby client for the [Gist API](https://developers.getgist.com/): contacts, conversations, companies, notes, deals and pipelines, events, tags, subscription types, segments, forms, campaigns, teams and teammates, help center articles, collections, help center contents and article redirects, ideas, idea issues, insights, boards, roadmap, posts, tickets, news, file uploads and ecommerce.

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

Use an API key from the Gist dashboard: [Settings → API key](https://app.getgist.com/projects/_/settings/api-key). API keys work on every endpoint except `idea_issues.status_event`, which requires the linked external provider application's Gist OAuth grant.

OAuth access tokens work only on the resources an app's scopes cover; elsewhere the API returns `401` (`GistAPI::AuthenticationError`).

| Resource | OAuth token |
| --- | --- |
| `contacts` (except `batch_status`) | Yes |
| `conversations` (including `search`; `convert_to_ticket` also needs `write_tickets`) | Yes |
| `events.list` | Yes |
| `tags` | Yes |
| `teams`, `teammates` | Yes |
| `ticket_types`, `ticket_states`, `tickets` | Yes, with `read_tickets` for reads (including private notes) and `write_tickets` for writes (including notes, assignment, status, link/unlink, share and delete; customer `tickets.create` also needs `write_conversations`) |
| `ideas` | Yes, with `read_ideas` for list/find, `write_ideas` for create/update and `publish_feedback` for status preview/change |
| `idea_issues` | Yes, with `read_ideas` for list/search, `write_ideas` for create/refresh/unlink, `publish_feedback` for update and controlling sync links; `status_event` requires the linked external provider application's Gist OAuth grant (workspace API keys and other OAuth applications get `403`) |
| `insights` | Yes, with `read_insights` for list/find and `write_insights` for create/update; `extract` and `extraction` are API-key only with a full workspace key (read-only keys get `403`) |
| `boards`, `roadmap` | Yes, with `read_ideas` for list/find; workspace API keys, including read-only keys, may read |
| `posts` | Yes, with `publish_feedback` for list/find/create/update/preview/publish/unpublish/status preview/status change; full workspace API keys only (read-only keys get `403` even on GET) |
| `client.token_info` | Yes, with any valid token |
| Everything else: `events.track`, subscription types, segments, forms, campaigns, companies, company properties, notes, deals, pipelines, stages, articles, collections, `help_center`, article redirects, assets, news, ecommerce | No: API key only |

Read-only API keys support ordinary GET requests and the searches `conversations.search`, `tickets.search` and `idea_issues.search`. Two GET operations are exceptions: `posts` denies read-only keys even on GET, and `insights.extraction` requires a full workspace API key; both raise `GistAPI::PermissionError` (`403`). Writes raise `GistAPI::PermissionError` (`403`).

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

Companies a contact belongs to:

```ruby
# List the companies a contact belongs to
client.contacts.companies(42)
# Add a company by id (or external_id:)
client.contacts.add_company(42, id: 7)
client.contacts.add_company(42, external_id: "acme-1")
# Remove a company from a contact
client.contacts.remove_company(42, 7)
```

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

### Search

```ruby
# Search conversations; list options (page, per_page, order, order_by, status,
# updated_since, created_since, starting_after) go in the query
results = client.conversations.search(
  [{ criteria: [{ key: "state", operator: "=", value: "open" }] }],
  per_page: 50
)

# next_page and auto_paging_each work and re-send the same search
results.next_page
results.auto_paging_each { |conversation| puts conversation["id"] }
```

The first argument is `filter_query`; see the API reference for [`filter_query`](https://developers.getgist.com/api/#search-conversations).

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
client.campaigns.unsubscribe(3, email: "jane@example.com")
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
client.teammates.find_by(email: "agent@example.com")
```

When no active teammate matches, `find` and `find_by` currently raise `GistAPI::ServerError` (the API answers `500` instead of `404`) until the API is fixed.

## Companies

```ruby
# List companies (external_id and domain aren't filters: use find_by)
client.companies.list(page: 1, per_page: 20)

# Find by id, external_id or domain
client.companies.find(7)
client.companies.find_by(external_id: "acme-1")
client.companies.find_by(domain: "acme.com")

# Create or update: matches an existing company by external_id, then domain
client.companies.create(external_id: "acme-1", name: "Acme", domain: "acme.com")

# Update and delete
client.companies.update(7, name: "Acme Inc")
client.companies.delete(7)

# List a company's contacts
client.companies.contacts(7)

# Company properties (custom fields)
client.company_properties.list
client.company_properties.create(name: "Monthly Spend", data_type: "number", description: "MRR in USD")
```

## Notes

```ruby
# Notes on a contact
client.contact_notes.list(42)

# Create a note; author_id is a teammate id
client.contact_notes.create(42, content: "Called about renewal", author_id: 9)

# Find, update and delete a note
client.contact_notes.find(42, 5)
client.contact_notes.update(42, 5, content: "…")
client.contact_notes.delete(42, 5)
```

`client.company_notes` takes a company id the same way:

```ruby
client.company_notes.list(7)
```

## Pipelines and stages

```ruby
# Pipelines
client.pipelines.list
client.pipelines.find(3)
client.pipelines.create(name: "Sales", stages: [{ name: "Lead", probability: 10 }, { name: "Won", probability: 100 }])
client.pipelines.update(3, name: "Sales")
# Deleting a pipeline that still has deals raises GistAPI::ApiError with status 409
client.pipelines.delete(3)

# Stages belong to a pipeline
client.stages.list(3)
client.stages.find(3, 11)
client.stages.create(3, name: "Demo", probability: 50)
client.stages.update(3, 11, name: "Demo booked")
client.stages.delete(3, 11)
```

## Deals

```ruby
# List deals (external_id isn't a filter: use find_by)
client.deals.list(pipeline_id: 3, status: "open")

# Find by id or external_id
client.deals.find(21)
client.deals.find_by(external_id: "crm-21")

# Create or update: matches an existing deal by external_id
client.deals.create(external_id: "crm-21", name: "Acme renewal", stage_id: 11, amount: 4990)

# Update and delete
client.deals.update(21, amount: 5000)
client.deals.delete(21)
```

## Articles and collections

```ruby
# Ids are the slug_id from the API responses
client.articles.list(status: "published")
client.articles.find("how-to-reset")
client.articles.search(search_text: "refund")
client.articles.settings

# Create, update and delete articles; parent_id is the collection's id
client.articles.create(
  parent_id: 2,
  translations: {
    en: { title: "Refunds", description: "How refunds work", html_text: "<p>…</p>", status: "draft", author_id: 9 }
  }
)
client.articles.update(
  "how-to-reset",
  translations: { en: { title: "Refund policy", html_text: "<p>…</p>", status: "published", author_id: 9 } }
)
client.articles.delete("how-to-reset") # removes every translation; => {"message"=>…}

# Collections
client.collections.list
client.collections.find("getting-started")
client.collections.create(translations: { en: { name: "Billing" } }, parent_collection_id: "getting-started")
# collections.update currently returns 500 from the API (fixed server-side separately)
client.collections.update("getting-started", translations: { en: { name: "Getting started" } })
client.collections.delete("getting-started") # => {"message"=>…}

# Collection and Help Center home contents (read language, page and per_page)
page = client.collections.contents("42", language: "en", page: 1, per_page: 50)
page.each { |item| puts item["position"], item["type"], item["id"] }
client.help_center.contents(language: "en")

# Updates send only a JSON object with one of order, move or remove
client.collections.update_contents("42", move: ["article_7", { type: "collection", id: 8 }], position: 1)
client.collections.update_contents("42", order: ["article_7", "collection_8"])
client.collections.update_contents("42", remove: ["collection_8"])
client.help_center.update_contents(order: ["collection_42", "collection_57"])
client.help_center.update_contents(remove: ["collection_57"])
```

Contents reads return `items` and a `page` hash. Updates accept exactly one of `order`, `move` or `remove`; `position` is allowed only with `move`, `order` must list every slot, `move`/`remove` take 1–100 unique entries, and home or `remove` accepts collections only. Entries are `article_N`/`collection_N` strings or `{ type: "article" | "collection", id: N }` objects and are sent unchanged. Updates return `{"success"=>true}` or raise `GistAPI::UnprocessableEntityError` for invalid combinations. These contents endpoints need a workspace API key; read-only keys can read but not update.

Until the API is fixed:
- The page links of `articles.search` drop `search_text`, so `next_page` returns unfiltered results. Pass `page:` yourself.

## Article redirects

```ruby
# List redirects (filters: locale, q, page, per_page up to 100)
redirects = client.article_redirects.list(locale: "en", q: "old", page: 1, per_page: 25)
redirects.each { |redirect| puts redirect["from_url"] }

# Find, create, update and delete
client.article_redirects.find(8)
client.article_redirects.create(
  from_url: "/article/42-old.md?ref=email",
  locale: "en",
  target_type: "article",
  target_id: 71,
  anchor: "#tags"
)
# PATCH replaces the destination; omitting anchor clears it
client.article_redirects.update(8, target_type: "collection", target_id: 99)
client.article_redirects.delete(8) # => {"id"=>8, "deleted"=>true}
```

These endpoints require a workspace API key; OAuth tokens are rejected. Read-only keys can list and find redirects but cannot create, update or delete them. `update` accepts only destination fields (`target_type`, `target_id`, `anchor`), and `delete` returns the whole `{"id", "deleted"}` body rather than a wrapped redirect.

## Ideas

```ruby
# List visible ideas with optional q/status filters and paging (default per_page 50, max 60)
ideas = client.ideas.list(q: "export report", status: "open", page: 1, per_page: 20)
ideas.each { |idea| puts idea["title"] }
ideas.pages
ideas.next_page

# Find, create and update ideas (flat title/description only)
client.ideas.find(42)
client.ideas.create(title: "Export reports as CSV", description: "Download the filtered report.")
client.ideas.update(42, title: "Export filtered reports as CSV", description: nil)

# Preview a status change first. Preview returns review without writing and takes no post version.
preview = client.ideas.status_preview(42, status: "in_progress", update_both: false)
# Have the caller review the proposed changes before applying them.
p preview.reject { |key, _| key == "review" }
print "Apply this status change? [y/N] "
if $stdin.gets&.strip&.downcase == "y"
  client.ideas.change_status(42, status: "in_progress", update_both: false, review: preview.fetch("review"))
end
```

`ideas.list` and `ideas.find` require the `read_ideas` OAuth scope or a workspace API key (read-only keys can read). `ideas.create` and `ideas.update` require `write_ideas` or a full workspace API key; `ideas.status_preview` and `ideas.change_status` require `publish_feedback` or a full workspace API key (read-only keys get `403`). `ideas.list` returns a `GistAPI::List` of visible ideas; filters are `q` and `status` and page links retain them. `total_count` stays on the wire outside the page. `title` is required to create and trimmed by the server; explicit `nil` clears `description` on update while omission keeps it. Status calls use the idea id throughout, never a post id or post `version`: preview returns `review` without changing data, and `change_status` requires repeating `status`, the optional `update_both` boolean (explicit `false` is preserved) and the caller-approved `review`. A stale review raises a `409` plain `GistAPI::ApiError`; preview again and ask the caller before submitting a fresh change (the gem never refreshes or resubmits it). `update_both: true` needs a linked published post with sync disabled. Writes are not retried after an uncertain delivery, read timeout, reset or 5xx.

## Idea issue links

Choose one link or creation example below. Use your workspace’s current destinations and revisions. Set `confirm: true` only after approval and supply a unique `request_id` for each new issue.

```ruby
# List linked issues and the provider/destination metadata (whole response, no paging)
result = client.idea_issues.list(42)
result["issues"]
result["providers"]
result["github_destination"]
result["jira_destination"]

# Search a connected external provider (POST /ideas/42/issues/search; read-only keys allowed)
client.idea_issues.search(42, provider: "app-27", query: "Export reports")

# Link an existing issue (Linear by default; GitHub accepts #8, repo#8 or an issue URL)
client.idea_issues.create(42, identifier: "ENG-7")
client.idea_issues.create(42, provider: "github", identifier: "#8", github_revision: "gh-revision")

# Create a new issue: the caller supplies request_id and explicit confirm: true
client.idea_issues.create(42, title: "Export reports", request_id: "create-1", confirm: true)
client.idea_issues.create(
  42, provider: "linear", title: "Export reports", request_id: "linear-1", confirm: true,
  destination: "linear-destination", projects_developer_app_id: 9
)

# GitHub creation uses the strings from github_destination
github = client.idea_issues.list(42).fetch("github_destination")
client.idea_issues.create(
  42, provider: "github", title: "Export reports", request_id: "gh-1", confirm: true,
  repository: github["repository"], repository_id: github["repository_id"], visibility: github["visibility"]
)

# Jira links and creation need confirm: true and jira_revision; fields are scalar values keyed by field ID
client.idea_issues.create(
  42, provider: "jira", identifier: "ENG-7", jira_revision: "jira-revision", confirm: true
)
client.idea_issues.create(
  42, provider: "jira", title: "Export reports", request_id: "jira-1", confirm: true,
  jira_revision: "jira-revision", fields: { "priority" => "3", "customfield_1" => 2.5 }
)

# External providers (provider "app-N") need confirm: true and provider_revision
client.idea_issues.create(
  42, provider: "app-27", identifier: "stable-id", provider_revision: "provider-revision", confirm: true
)
client.idea_issues.create(
  42, provider: "app-27", title: "Export reports", request_id: "app-1", confirm: true,
  provider_revision: "provider-revision"
)

# Sync control: PATCH with sync and explicit confirmation; returns the whole updated list
client.idea_issues.update(42, 7, sync: false, confirm: true)
client.idea_issues.update(42, 7, sync: true, confirm: true)

# Refresh a link from its provider (takes no attributes and sends no body)
client.idea_issues.refresh(42, 7)

# Unlink with explicit confirmation in the DELETE JSON body
client.idea_issues.unlink(42, 7, confirm: true)

# Link 8 belongs to the external provider. Use its application's OAuth grant.
require "securerandom"
# Reuse the same caller-owned delivery_id and timestamp when repeating a delivery.
delivery_id = SecureRandom.uuid
timestamp = Time.now.to_i
provider = GistAPI::Client.new(access_token: ENV.fetch("GIST_PROVIDER_OAUTH_TOKEN"))
provider.idea_issues.status_event(
  42, 8,
  delivery_id: delivery_id,
  timestamp: timestamp,
  external_id: "ext-7",
  state_type: "completed"
)
```

`idea_issues.list` and `idea_issues.search` require `read_ideas` or a workspace API key (read-only keys can list and search); `idea_issues.create` requires `write_ideas` or a full workspace API key. They return the complete response body as a Hash, validated by the `issues` marker, without envelope unwrapping or paging: `list` and `create` preserve `issues`, `providers`, `github_destination`, `jira_destination` and unknown keys; `search` takes only `provider` (an external `app-N` id) and `query`. `create` is one operation for both linking an existing issue (via `identifier`) and creating a new issue (via `title` and a caller-owned `request_id`), and returns the updated list result. `confirm: true` is required on every creation and on Jira and external links; Linear and GitHub links reject it, and the gem never adds or infers confirmation. GitHub creation requires the `repository`, `repository_id` and `visibility` strings returned in `github_destination`; GitHub links may include `github_revision`. Jira links and creation require `jira_revision`, and Jira creation takes `fields` keyed by field ID with scalar string or number values. External links and creation require `provider_revision` from the provider metadata. Stale revisions, changed destinations or reused `request_id` values with a different payload raise a plain `GistAPI::ApiError` with status `409` and message `Check the linked issues and request ID`.

The remaining mutations return the complete updated list result as a Hash validated by the `issues` marker, preserving `issues`, `providers`, `github_destination`, `jira_destination` and unknown keys. `update` requires `publish_feedback` or a full workspace API key and sends exactly `sync` and `confirm: true` (`false` is preserved and never inferred); `refresh` uses `write_ideas` or a full workspace API key, takes no attributes and sends a bodyless POST; `unlink` uses `write_ideas` or a full workspace API key and sends `confirm: true` in the DELETE JSON body, never the query string. Controlling links (`sync: true`) also need `publish_feedback` for refresh, status events and unlink. `status_event` uses `write_ideas` on a separate client authenticated with the linked external provider application's Gist OAuth grant—workspace keys and other OAuth applications get `403`—and returns the whole `{"accepted" => true}` body validated by the `accepted` marker; the caller owns `delivery_id` and `timestamp`, and repeating a duplicate completed delivery sends the same values without the client generating a new event. `update`, `refresh`, `status_event` and `unlink` do not apply business validation locally; server `422`, `409`, `404` and `403` errors raise typed errors. A missing or hidden idea or link raises `GistAPI::NotFoundError` (`404`, message `Couldn't find Idea_issue`). Writes and `search` are not retried after an uncertain delivery, read timeout, reset or 5xx (only 429 and pre-connection retries apply); `list` follows the GET retry rules.

## Insights

```ruby
# List visible insights with optional q, origin, source_name, kind, idea_id,
# from/to dates (YYYY-MM-DD) and paging (default per_page 50, max 60).
insights = client.insights.list(
  origin: "external", kind: "asked", idea_id: 7,
  from: "2026-01-01", to: "2026-02-01", page: 1, per_page: 20
)
insights.each { |insight| puts insight["quote"] }
insights.pages
insights.next_page

# Find one insight by id
client.insights.find(42)

# Capture external evidence (requires external insights enabled on the server)
client.insights.create(
  origin: "external",
  kind: "asked",
  quote: "Export all results",
  said_at: "2026-12-01T09:00:00Z",
  source_name: "Support call",
  source_url: "https://example.org/cases/12",
  external_id: "case-12",
  idea_id: 7,
  contact_id: 9,
  request_id: "case-12"
)

# Capture exact evidence from a customer message in a Gist conversation
client.insights.create(
  origin: "gist",
  conversation_id: 42,
  message_id: 7,
  quote: "Export all results",
  quote_start: 0,
  quote_length: 18,
  kind: "asked",
  idea_id: 7,
  request_id: "gist-1"
)

# Correct an insight; explicit nil clears nullable links and attribution
client.insights.update(42, kind: "struggled", quote: "Export selected rows", source_url: nil)
client.insights.update(42, idea_id: nil, contact_id: nil)

# Submit a confirmed transcript once with a caller-owned request ID.
# The gem never adds confirmation, generates request IDs or polls for the result.
transcript = client.insights.extract(
  request_id: "interview-42",
  confirm: true,
  messages: [
    { from: "teammate", text: "We export every Friday." },
    { from: "customer", text: "Need a calendar for me@example.org" }
  ]
)
transcript["status"] # => "queued"

# Retrieve the current extraction state explicitly with the same full key and request ID.
client.insights.extraction("interview-42")
```

`insights.list` and `insights.find` require the `read_insights` OAuth scope or a workspace API key (read-only keys can read). `insights.create` and `insights.update` require `write_insights` or a full workspace API key (read-only keys get `403`). An unavailable or hidden workspace, missing or foreign record, and disabled external capture raise `GistAPI::NotFoundError` (`404`). `insights.list` returns a `GistAPI::List` ordered by newest `said_at`; filters are `q`, `origin`, `source_name`, `kind`, `idea_id` and `from`/`to` dates, and page links retain them. `total_count` stays on the wire outside the page. Native captures send the conversation and message IDs with the exact normalized `quote` and integer `quote_start`/`quote_length` (zero offsets are preserved); external captures send `said_at` and nullable attribution. `request_id` is caller-owned and never generated: the same key and payload replay the existing insight, and the same key with a different payload raises a plain `409` `GistAPI::ApiError` (`code: "not_unique"`, field `request_id`). `update` accepts flat fields only: Gist-origin insights allow `kind` and `idea_id`, while external-origin insights also allow quote, `said_at`, contact and source fields. Explicit `nil` clears `idea_id` (any origin) and `contact_id`, `source_name`, `source_url` or `external_id` (external origin); omission keeps them. Writes are not retried after an uncertain delivery, read timeout, reset or 5xx.

`insights.extract` posts a JSON transcript to `/insights/extractions` and unwraps the `extraction` object in any state (`queued`, `running`, `completed` or `failed`); `insights.extraction` fetches it by the same opaque `request_id`. Both require a full workspace API key for the same workspace, never an OAuth token or read-only key. Only the same full key can retrieve the result: another full key, or a missing or expired request ID, raises `GistAPI::NotFoundError` (`404`, message `Couldn't find Insight_extraction`). Extraction state lives for one hour from creation or its last state replacement; after expiry, `insights.extraction` returns `404` and resubmitting can queue new work. The client sends `request_id`, `confirm` and ordered `messages` exactly as supplied; it performs no transcript business validation, never infers `confirm: true`, never generates an ID, never polls, and never resubmits on timeout, conflict or 5xx. The server validates 1–500 ordered `{ from, text }` messages with at least one `customer`; missing confirmation returns `422`, a reused request ID with a different payload raises a plain `409` `GistAPI::ApiError` (`code: "not_unique"`, field `request_id`), and read-only keys get `403`. `extraction` percent-encodes the opaque ID once as one path segment, follows GET retries, and never sends a POST. Transcripts and credentials are not included in inspect output or error diagnostics.

## Boards and roadmap

```ruby
# Boards are paging-only: page/per_page, default per_page 50, maximum 60.
boards = client.boards.list(page: 1, per_page: 20)
boards.each { |board| puts board["id"], board["name"] }
boards.pages
boards.next_page

# Retrieve one board by id.
client.boards.find(3)

# List live roadmap posts; optional board_id and status filters plus paging.
roadmap = client.roadmap.list(board_id: 3, status: "planned", page: 1, per_page: 20)
roadmap.each { |post| puts post["id"], post["title"], post["status"] }
roadmap.pages
roadmap.next_page
roadmap.auto_paging_each { |post| puts post["title"] }

# Retrieve one live post by its public post ID (not the idea ID).
client.roadmap.find(7)
```

`boards.list`, `boards.find`, `roadmap.list` and `roadmap.find` require the `read_ideas` OAuth scope or a workspace API key; read-only keys may read. The API needs Feedback availability and a ready portal; otherwise, and for a hidden workspace, it returns `404`. `boards.list` is paging only—passing board filters such as `board_id` or `q` is rejected by the server with `422` `GistAPI::UnprocessableEntityError`. `roadmap.list` accepts only `board_id` and `status` (`open`, `considering`, `planned`, `in_progress`, `shipped`, `not_planned`) plus paging, and returns only live published posts visible on the portal's roadmap (in progress, planned, considering when enabled, and recently shipped posts); unknown boards return an empty page while invalid filters or paging return `422`. Both lists return a `GistAPI::List`; filters and paging are kept in page links, `total_count` stays on the wire, and `next_page`/`auto_paging_each` fetch lazily. `roadmap.find` looks up by the public post ID, never the idea ID, and returns the live `id`, `title`, `body_html`, `board_id`, `status`, `votes` and `published_at`; a missing, draft or unpublished post raises `GistAPI::NotFoundError` (`404`, message `Couldn't find Public_roadmap`) without a draft lookup or fallback to `/posts`. The client does no business validation, rejects missing/blank/`.`/`..` path IDs locally with `ArgumentError`, percent-encodes path segments once, and follows the shared GET retry rules.

## Posts

```ruby
# List private posts with optional state ("draft", "published" or "unpublished"),
# idea_id and paging (default per_page 50, maximum 60).
posts = client.posts.list(state: "draft", idea_id: 42, page: 1, per_page: 20)
posts.each { |post| puts post["id"], post["draft"]["title"], post["state"] }
posts.pages
posts.next_page
posts.auto_paging_each { |post| puts post["draft"]["title"] }

# Retrieve one private post; draft and live payloads are separate fields.
client.posts.find(7)

# Create a draft post from an idea (idea_id only; duplicates raise 409).
client.posts.create(idea_id: 42)

# Replace the complete versioned draft; board_id and assignee_id accept nil.
client.posts.update(
  7,
  title: "Export filtered reports",
  body_html: "<p>Download the selected rows.</p>",
  board_id: 3,
  assignee_id: nil,
  version: 1
)

# Preview version 2 and inspect the proposed publication before approving.
preview = client.posts.preview(7, version: 2, status: "planned")
p preview.reject { |key, _| key == "review" }
print "Publish this version? [y/N] "
if $stdin.gets&.strip&.downcase == "y"
  client.posts.publish(7, version: 2, status: "planned", review: preview.fetch("review"))
end

# Unpublish an explicitly versioned post (version only).
print "Unpublish post 9 at version 4? [y/N] "
client.posts.unpublish(9, version: 4) if $stdin.gets&.strip&.downcase == "y"

# Preview a status change with explicit update_both false, inspect it, then apply separately.
status_preview = client.posts.status_preview(8, version: 4, status: "planned", update_both: false)
p status_preview.reject { |key, _| key == "review" }
print "Change this status? [y/N] "
if $stdin.gets&.strip&.downcase == "y"
  client.posts.change_status(
    8,
    version: 4,
    status: "planned",
    update_both: false,
    review: status_preview.fetch("review")
  )
end
```

`posts.list`, `posts.find`, `posts.create`, `posts.update`, `posts.preview`, `posts.publish`, `posts.unpublish`, `posts.status_preview` and `posts.change_status` require the `publish_feedback` OAuth scope or a full workspace API key; read-only keys are denied even on GET (`403`), with `Feedback access denied` for reads and `This API key is read only` for writes. The API needs Feedback availability and a ready portal; otherwise, and for an unavailable or hidden workspace, it returns `404` (`Couldn't find Post`). `posts.list` returns a `GistAPI::List` of private posts with `total_count` on the wire; `state` and `idea_id` filters and paging are preserved in page links and `next_page`/`auto_paging_each` fetch lazily. `posts.find` returns the private post with separate `draft` and `live` objects (`live` is `nil` until published) and supports draft or published states. `posts.create` sends only `idea_id` and returns a new draft; creating another post for the same idea raises a plain `409` `GistAPI::ApiError` (`code: "not_valid"`, field `post`, message `Feedback changed or already exists`) and never updates the existing post. `posts.update` sends the complete flat draft with `title`, `body_html`, `board_id`, `assignee_id` and integer `version`; explicit `nil` clears `board_id` or `assignee_id`, a stale version raises `409`, and server validation returns `422`. `posts.preview` sends exact `version` and `status` and returns the unwrapped preview with `review`, warning fields and the draft snapshot without writing. `posts.publish` sends exact `version`, `status` and the caller-reviewed `review`; a stale or mismatched review or version raises plain `409` `GistAPI::ApiError` and never publishes. `posts.unpublish` sends only `version` and returns the unpublished post with its version incremented. `posts.status_preview` requires `version` and `status` plus optional strict boolean `update_both` (explicit `false` is preserved, and `true` needs a live post with sync disabled); `posts.change_status` requires the same `version`, `status`, `update_both` and the caller-approved `review` from the preview, and a stale review or version raises `409` without refreshing it. The client never infers approval, review, status, update_both or version, never chains preview to publish/change_status, rejects missing/blank/`.`/`..` path IDs locally with `ArgumentError`, and percent-encodes path segments once. Reads follow the shared GET retry rules; writes retry only 429 and pre-connection failures and are never retried after an uncertain delivery, read timeout, reset or 5xx.

## Tickets

```ruby
# Ticket definitions (single page; archived: true selects archived types)
client.ticket_types.list
client.ticket_types.list(archived: true)
client.ticket_types.find(7)
client.ticket_types.find(7, archived: true)
client.ticket_states.list # includes archived states

# List and find tickets (kind: "customer" or "internal")
tickets = client.tickets.list(kind: "internal", page: 1, per_page: 50, order_by: "updated_at", order: "desc")
tickets.each { |ticket| puts ticket["title"] }
client.tickets.find(7)

# Follow an opaque cursor (including ascending updated_at cursors with a .bound suffix)
first = client.tickets.list(kind: "internal", order_by: "updated_at", order: "asc", per_page: 50)
cursor = first.pages["starting_after"]
if cursor && !cursor.empty?
  next_page = client.tickets.list(
    kind: "internal", order_by: "updated_at", order: "asc", per_page: 50,
    starting_after: cursor
  )
end

# Search tickets with filter_query criteria and time filters in the query
results = client.tickets.search(
  [{ criteria: [{ key: "kind", operator: "=", value: "internal" }] }],
  created_since: 1_735_000_000, updated_since: 1_735_000_100, per_page: 50
)
results.next_page
results.auto_paging_each { |ticket| puts ticket["id"] }

# Create customer and internal tickets (full key or OAuth write_tickets;
# customer creation and conversion also require write_conversations)
client.tickets.create(
  ticket_type_id: 9, title: "Refund", contact: { email: "ada@example.com" },
  message: { body: "I was charged twice", from: { type: "contact" } },
  teammate_id: 5
)
client.tickets.create(
  ticket_type_id: 10, title: "Stock", contact: { id: 42 },
  conversation_id: 101, team_assigned_id: nil, teammate_assigned_id: 9
)

# Convert a conversation to a customer ticket; a duplicate conversion raises
# GistAPI::ApiError with status 409 and the existing ticket in error.body
client.conversations.convert_to_ticket(101, ticket_type_id: 9, teammate_id: 9)
client.conversations.convert_to_ticket(
  101, ticket_type_id: 9, skip_notifications: false, fields: { "14" => "Billing" }
)

# Update a ticket (updates omit contact, message and assignment overrides)
client.tickets.update(7, title: "Recount", description: nil, fields: { "14" => "Billing" })
client.tickets.update(7, ticket_state_id: 3, skip_notifications: false, from: { type: "bot" })

# Read private notes on an internal ticket (read_tickets or read-only key)
notes = client.tickets.messages(7, page: 1, per_page: 50, order_by: "created_at", order: "desc")
notes.each { |note| puts note["author"]["type"], note["body"] }
notes.next_page

# Add a private note (actor required; replies are rejected; never posts to the conversation)
client.tickets.add_note(7, teammate_id: 5, body: "Stock checked", message_type: "note")
client.tickets.add_note(7, from: { type: "bot" }, body: "Automated stock check")

# Assign to a teammate or team, or clear the assignment with null
client.tickets.assign(7, assignee_id: 5, from: { type: "bot" })
client.tickets.assign(7, assignee_id: 9, assignee_type: "team")
client.tickets.assign(7, assignee_id: nil)

# Change state; snoozing needs a future Unix timestamp
client.tickets.change_status(
  7, state: "snoozed", snooze_until: Time.now.to_i + 3600, email: "ada@example.com"
)
client.tickets.change_status(7, state: "closed", from: { type: "bot" })

# Link or unlink an inbox conversation (conversation_id goes in the JSON body;
# unlink never sends it in the query string)
client.tickets.link(7, conversation_id: 42, from: { type: "bot" })
client.tickets.unlink(7, conversation_id: 42, teammate_id: 5)

# Ticket 8 is already linked to a customer conversation and has a shareable type.
client.tickets.share(8)
# Alternatively, client.tickets.share(8, email: "ada@example.com")

# Delete an internal ticket and return the deleted ticket (actor optional)
client.tickets.delete(7)
# Alternatively, client.tickets.delete(7, from: { type: "bot" })
```

`ticket_types.list`, `ticket_types.find`, `ticket_states.list`, `tickets.list`, `tickets.search`, `tickets.find` and `tickets.messages` require the `read_tickets` OAuth scope or a workspace API key (read-only keys can read, including `tickets.search` and private notes). `tickets.create`, `tickets.update`, `tickets.add_note`, `tickets.assign`, `tickets.change_status`, `tickets.link`, `tickets.unlink`, `tickets.share`, `tickets.delete` and `conversations.convert_to_ticket` require a full workspace API key or OAuth `write_tickets`; customer creation and conversion also require `write_conversations`. `tickets.create` accepts a customer ticket with `contact` and `message` (from the contact or an active teammate) or an internal ticket with `conversation_id`, `team_assigned_id` and `teammate_assigned_id`; an omitted `team_assigned_id` uses the ticket type's default team, while explicit `nil` keeps no team. `tickets.update` rejects contact, message and assignment overrides, preserves `false` `skip_notifications` and passes custom `fields` through. A duplicate `conversations.convert_to_ticket` raises plain `GistAPI::ApiError` with status `409` and the existing ticket under `"ticket"` in `error.body`. The private activity calls act on internal tickets only; a customer ticket raises `GistAPI::UnprocessableEntityError` (422, `use_conversation`) instead of touching its conversation. `tickets.messages` returns a `GistAPI::List` of private notes newest first; an empty result is `{"messages" => [], "pages" => {}}`, and cursor pages follow `pages["next"]` via GET. `tickets.add_note` requires an actor (`teammate_id`, `email`, or `from` with bot/teammate identity) and rejects `message_type` other than `"note"` with 422 `internal_ticket_notes_only`; `tickets.assign` accepts `assignee_id` (`nil` clears) and `assignee_type: "team"`; `tickets.change_status` accepts `state` `"open"`, `"closed"` or `"snoozed"` with a future Unix `snooze_until` for snoozed. `tickets.link`, `tickets.unlink`, `tickets.share` and `tickets.delete` also act on internal tickets only and accept optional actor fields (`teammate_id`, `email` or `from`). `tickets.link` sends `conversation_id` in the POST body and surfaces server refusals such as `other_contact`, `already_linked` and `shared`; `tickets.unlink` sends `conversation_id` in the DELETE JSON body (never the query string; a missing or non-JSON value returns 400 `invalid_parameters`) and surfaces the server's 422 `shared` refusal (`A shared ticket cannot be unlinked or moved.`). `tickets.share` sends an empty JSON object when attrs are omitted and surfaces refusals such as `already_shared`; `tickets.delete` omits the body and `Content-Type` when attrs are omitted and returns the deleted ticket from its 200 `ticket` envelope. Writes are not retried after an uncertain delivery, read timeout, reset or 5xx. `ticket_types` and `ticket_states` are single-page lists with no `pages` metadata. `tickets.list` and `tickets.search` return a `GistAPI::List`; an empty result comes back as `{"tickets" => {}}` and an empty list. `per_page` defaults to 50 and is capped at 150; `sort` or `order_by` accepts `updated_at` or `created_at` and `order` accepts `asc` or `desc`. Cursor pages return `pages["starting_after"]` and `pages["next"]`; `next_page` and `auto_paging_each` follow `pages["next"]`. `tickets.search` takes the `filter_query` array as its first argument and sends paging plus `created_since`/`updated_since` in the query; cursor pages re-POST the same original JSON body.

## Assets

```ruby
# Upload a file by path; the result has url, content_type and size
client.assets.upload("cover.png")

# Or pass an IO and content_type
File.open("cover.png", "rb") do |file|
  client.assets.upload(file, content_type: "image/png")
end
```

The API accepts JPEG, PNG, GIF and WebP files up to 5 MB. The gem reads the file into memory and never closes an IO you pass. Uploads are not retried on server errors.

## News

```ruby
# News centers
client.news_centers.list
client.news_centers.find(1)

# News items in a news center
client.news_items.list(1, status: "live")
client.news_items.find(1, 4)
# cover_image_url can be an assets.upload url
client.news_items.create(
  1,
  author_id: 9,
  status: "draft",
  translations: { en: { title: "New reports", content: "<p>…</p>" } }
)
client.news_items.update(1, 4, translations: { en: { title: "Updated reports" } })
client.news_items.delete(1, 4)

# Preview shipping ideas 42 and 57 in news center 3 without publishing.
# The request takes the news center slug ID only (never a news item ID).
preview = client.news_items.shipping_preview(
  3,
  idea_ids: [42, 57],
  ship_posts_on_publish: false
)
preview["review"]
preview["changes"]
```

`news_items.shipping_preview` requires a full workspace API key with publish access: OAuth tokens get `401` and read-only keys get `403`. Pass the news center slug ID and ordered `idea_ids` plus optional `ship_posts_on_publish`; explicit `false` is preserved and omission stays omitted. `idea_ids` must contain 1–20 distinct positive IDs, and server validation (including duplicates) returns `422` (`Invalid News shipping parameters`). The call returns the unwrapped `preview` with `review`, ordered `changes` and unknown fields, never publishes or creates a news item, and makes no follow-up request. The client rejects missing/blank/`.`/`..` center IDs, non-Hash attributes and any `shipping_review` key locally with `ArgumentError` before I/O, never sending `shipping_review`. The POST retries only 429 and pre-connection failures and is never retried after an uncertain delivery, read timeout, reset or 5xx.

## Ecommerce

```ruby
# client.ecommerce groups the ecommerce resources. Stores are identified by the
# store_id the API returns; customers, products, variants, categories and orders
# by the ids you send when you create them. Only stores can be listed, and only
# carts can be deleted.
store = client.ecommerce.stores.create(name: "Acme Store", domain: "https://shop.acme.com", currency_code: "USD")
store_id = store["store_id"]
client.ecommerce.stores.list
client.ecommerce.stores.find(store_id)
client.ecommerce.stores.update(store_id, name: "Acme")

client.ecommerce.customers.create(store_id, customer_id: "c1", email_address: "ada@example.com", first_name: "Ada")
client.ecommerce.customers.find(store_id, "c1")
client.ecommerce.customers.update(store_id, "c1", last_name: "Lovelace")

client.ecommerce.categories.create(store_id, category_id: "cat1", name: "Widgets")
client.ecommerce.categories.find(store_id, "cat1")
client.ecommerce.categories.update(store_id, "cat1", name: "Widgets and gadgets")

client.ecommerce.products.create(store_id, product_id: "p1", title: "Widget", price: 1000)
client.ecommerce.products.find(store_id, "p1")
client.ecommerce.products.update(store_id, "p1", price: 1200)

client.ecommerce.variants.create(store_id, "p1", product_variant_id: "v1", title: "Large widget", price: 1200)
client.ecommerce.variants.find(store_id, "p1", "v1")
client.ecommerce.variants.update(store_id, "p1", "v1", price: 1300)

line_items = [{ product_id: "p1", product_variant_id: "v1", quantity: 1, price: 1200 }]

# Create or replace the customer's active cart, then remove it
client.ecommerce.carts.create(store_id, "c1", currency_code: "USD", order_total: 1200, line_items: line_items,
                                              checkout_url: "https://shop.acme.com/cart")
client.ecommerce.carts.delete(store_id, "c1")

# Orders need processed_at; updates must send line_items too
client.ecommerce.orders.create(store_id, order_id: "o1", customer_id: "c1", currency_code: "USD", order_total: 1200,
                                         financial_status: "pending", processed_at: "2026-12-18T10:00:00",
                                         line_items: line_items)
client.ecommerce.orders.update(store_id, "o1", financial_status: "paid", line_items: line_items)
```

## Workspace

```ruby
client.token_info
# => {"workspace_id"=>"abcd1234", "token_type"=>"api_key", "expires_in"=>0}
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

Misuse raises `ArgumentError` (a missing or blank `id`, a missing parent id such as `contact_id is required`, `find_by` with zero or two identifiers, invalid client options). A 2xx response with invalid JSON raises `GistAPI::ApiError`; an empty 2xx response returns `nil`.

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

`script/smoke.rb` (with `script/smoke_more.rb`) is a manual smoke test against a live API. It creates, updates and deletes records across most resources (contacts, conversations, tags, companies, deals, pipelines, notes, draft articles and news items) and adds ecommerce records and an uploaded image that the API can't delete, so run it only against a test workspace and never in CI:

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
