# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this app does

Single-page Rails 8.1 app (`PexelsApi` module) that takes a Pexels collection ID via a GET form on `/` and renders the collection's photos. Built as the API-integration exercise from The Odin Project's Rails curriculum (see `docs/assignment.md`). No database tables, no users, no caching — every submission calls the Pexels v1 API live.

Ruby is pinned to **3.4.6** (`.ruby-version`).

## Common commands

```bash
bin/setup                    # bundle install, db:prepare, log/tmp:clear, then exec bin/dev (use --skip-server to stop before booting)
bin/dev                      # Start the dev server (alias for bin/rails server)
bin/rails test               # Minitest — runs offline, no Pexels calls
bin/rails test path/to/test.rb           # Run a single test file
bin/rails test path/to/test.rb:LINE      # Run a single test by line number
bin/rubocop                  # Lint with rubocop-rails-omakase
bin/brakeman                 # Static security analysis
bin/bundler-audit            # Audit gems for known CVEs
bin/ci                       # Full CI pipeline — see config/ci.rb
EDITOR="code --wait" bin/rails credentials:edit   # Edit encrypted secrets
bin/rails credentials:show   # Read-only dump of decrypted credentials
```

## Architecture — the three layers

The whole app is intentionally three files of domain code, each with one responsibility:

```
app/controllers/static_pages_controller.rb   # HTTP boundary — params + error handling
app/services/pexels_client.rb                # API integration — only file that knows Faraday/JSON/Pexels exist
app/views/static_pages/home.html.erb         # rendering — never touches the API
```

The exercise's *point* is the existence of `app/services/`. Pexels integration is the canonical case of code that doesn't belong in a model (no DB) or a controller (would bloat it and prevent reuse). When adding similar third-party integrations (Stripe, OpenAI, Slack, etc.), add another file in `app/services/` following the same shape — never inline HTTP calls into controllers.

`PexelsClient` accepts a `connection:` kwarg in its constructor specifically so tests can inject a stubbed `Faraday::Adapter::Test` connection — production code passes the API key, tests pass a stubbed connection. Don't break this contract.

`PexelsClient::Photo` is a `Data.define` value object (immutable, Ruby 3.2+). Views consume `photo.thumbnail_url`, never raw API hashes — the JSON shape from Pexels stays inside the service.

## Secrets

API key lives in `config/credentials.yml.enc` under:
```yaml
pexels:
  api_key: ...
```
Read at runtime via `Rails.application.credentials.dig(:pexels, :api_key)`. `config/master.key` decrypts the file and is gitignored (`/config/*.key`). Never commit it. To rotate after a leak: `bin/rails credentials:rotate`.

## Test setup gotchas

- **Minitest 6 dropped `Minitest::Mock`.** `test/test_helper.rb` defines a `stub_class_method(klass, name, replacement) { ... }` helper as a replacement; controller tests use it to swap `PexelsClient.new`. Don't `require "minitest/mock"` — it doesn't exist in this minitest version.
- Service tests stub HTTP via `Faraday::Adapter::Test::Stubs` (zero real network calls).
- Tests parallelize by default (`parallelize(workers: :number_of_processors)` in `test_helper.rb`).

## Rails 8 platform context

**Solid Trifecta on SQLite.** Active Record, Solid Cache, Solid Queue, and Solid Cable each have their own SQLite database in production (`storage/production*.sqlite3`), with separate schema files (`db/{cache,queue,cable}_schema.rb`) and migration paths. Development/test share one DB. See `config/database.yml`.

**Frontend.** Hotwire (Turbo + Stimulus) + Propshaft + importmap-rails. No Node, no bundler, no build step. The home page form intentionally uses `local: true` so submission is a normal browser GET (URLs are shareable and refresh-safe).

**Deployment.** Kamal (`config/deploy.yml`, `.kamal/`) runs the app in Docker behind Thruster (HTTP caching/compression in front of Puma). `RAILS_MASTER_KEY` must be set in production (Kamal handles this).

## Style

`rubocop-rails-omakase` is enforced; `bin/ci` fails on any offense. Run `bin/rubocop -a` to autocorrect before committing.
