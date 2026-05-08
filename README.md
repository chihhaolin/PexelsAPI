# Pexels Photo Widget

A small Rails 8.1 app that takes a [Pexels](https://www.pexels.com) collection ID and renders the photos in that collection. Built as the API integration exercise from [The Odin Project](https://www.theodinproject.com)'s Ruby on Rails curriculum.

The point of the exercise (and so the point of this codebase) is **not** the photo grid — it is the architectural question *"where does code go when it doesn't belong in a model or a controller?"* See [Architecture](#architecture) below.

## What it does

1. User opens the homepage and sees a single-field form.
2. User enters a Pexels collection ID (e.g. `sbnelkh`).
3. App calls the Pexels v1 API on submit and renders a grid of the collection's photos. Clicking a photo opens it on Pexels.com.
4. Errors (bad ID, private collection, missing API key, network failure) render an inline message — never a stack trace.

No database, no user accounts, no caching. Every submission hits Pexels live.

## Prerequisites

- **Ruby 3.4.6** (pinned in `.ruby-version`)
- **A Pexels API key** — sign up at https://www.pexels.com/api/ and copy the key from "Your API Key"
- **A Pexels collection** with at least one public photo — create one from the website by clicking the heart/`+` icon on any photo and saving it to a new collection. The collection ID is the last segment of the URL (`https://www.pexels.com/collections/my-title-XXXXXXX/` → ID is `XXXXXXX`).

## Setup

```bash
bin/setup --skip-server
```

This runs `bundle install`, creates the SQLite databases, and clears any stale logs.

Then store your API key in encrypted Rails credentials:

```bash
EDITOR="code --wait" bin/rails credentials:edit
```

Add (or replace the placeholder) under the `pexels` key:

```yaml
pexels:
  api_key: <your-real-pexels-api-key>
```

Save and close — Rails re-encrypts the file automatically. The app reads the key at runtime via `Rails.application.credentials.dig(:pexels, :api_key)`.

> `config/master.key` is the only thing that decrypts `config/credentials.yml.enc`. It's gitignored — never commit it. Back it up to a password manager.

## Run

```bash
bin/dev
```

Then open http://localhost:3000.

## Test, lint, security

```bash
bin/rails test     # Minitest — service + controller tests, no real HTTP
bin/rubocop        # rubocop-rails-omakase
bin/brakeman       # static security analysis
bin/ci             # full pipeline (setup, lint, audits, tests)
```

The service tests use Faraday's test adapter to stub HTTP responses, so they run offline and don't burn your Pexels rate limit.

## Architecture

```
                   ┌──────────────────────────┐
GET /  ───────────▶│ StaticPagesController    │
                   │ (params, error handling) │
                   └────────────┬─────────────┘
                                │ PexelsClient.new.collection_photos(id)
                                ▼
                   ┌──────────────────────────┐
                   │ PexelsClient (Service)   │ ◀── only place that knows
                   │ - Faraday + auth header  │     about HTTP / JSON / Pexels
                   │ - error class wrapping   │
                   │ - returns Photo Data     │
                   └────────────┬─────────────┘
                                │ Array<PexelsClient::Photo>
                                ▼
                   ┌──────────────────────────┐
                   │ home.html.erb (View)     │ ◀── only renders, never
                   │ form + photo grid        │     touches API
                   └──────────────────────────┘
```

Three layers, each with one job:

- **`app/controllers/static_pages_controller.rb`** — reads `params[:collection_id]`, asks the service for photos, catches the typed errors the service raises, and hands `@photos` / `@error` to the view.
- **`app/services/pexels_client.rb`** — the only file that imports Faraday, knows the Pexels base URL, parses JSON, or filters out videos. Returns immutable `Photo` value objects (Ruby 3.2+ `Data.define`) so callers can't accidentally couple to raw API field names.
- **`app/views/static_pages/home.html.erb`** — a GET-form (so URLs are shareable and refresh-safe) plus a CSS grid that adapts to viewport width.

There is **no `Photo` ActiveRecord model** and **no migration**. Pexels is the source of truth; persisting copies would just go stale. Recognising when *not* to reach for ActiveRecord is part of the exercise.

## Where things live

```
app/
├── assets/stylesheets/pexels_widget.css   # grid + form styling
├── controllers/static_pages_controller.rb # HTTP layer
├── services/pexels_client.rb              # API integration
└── views/static_pages/home.html.erb       # rendered template
config/
├── credentials.yml.enc                    # encrypted, contains pexels.api_key
├── master.key                              # gitignored decryption key
└── routes.rb                               # root → static_pages#home
test/
├── controllers/static_pages_controller_test.rb
├── services/pexels_client_test.rb
└── test_helper.rb                          # adds stub_class_method helper
```

## Notes for the curious

- **Why Faraday over `Net::HTTP` or HTTParty?** Faraday's middleware stack lets the JSON parsing, auth header, and "raise on 4xx/5xx" behaviour be declared once at construction time. The service code becomes pure parsing.
- **Why `Data.define` over `Struct` or a Hash?** `Data` is immutable, prints nicely, and gives keyword-argument constructors with no boilerplate. The view consumes `photo.thumbnail_url` instead of `photo[:thumbnail_url]`.
- **Why a custom `stub_class_method` test helper?** Rails 8.1 ships with Minitest 6, which dropped the bundled `Minitest::Mock` (and the `Object#stub` it added). Rather than pull in `mocha`, `test/test_helper.rb` defines a tiny replacement.
- **Why no caching?** The assignment doesn't ask for it, and personal-use traffic is well below Pexels' free-tier limit (200 req/hour). If/when caching is wanted, `Solid Cache` is already configured — the change is roughly: wrap the service call in `Rails.cache.fetch("pexels:#{id}", expires_in: 5.minutes) { ... }`.

## License

Personal learning project — no warranty, no license, do whatever you want with the code.
