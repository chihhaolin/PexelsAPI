# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project status

Freshly-generated Rails 8.1 application (`PexelsApi` module, see `config/application.rb`). No domain code exists yet — `config/routes.rb` only defines the `/up` health check, and `app/{models,controllers,...}` contain only the Rails-default base classes. The directory name suggests the eventual goal is a Pexels API integration, but nothing is wired up.

Ruby version is pinned to **3.4.6** (`.ruby-version`).

## Common commands

```bash
bin/setup                    # Install gems, prepare DBs, then exec bin/dev (use --skip-server to stop before booting)
bin/dev                      # Start the dev server (alias for bin/rails server)
bin/rails test               # Run the Minitest suite (parallelized — see test/test_helper.rb)
bin/rails test path/to/test.rb           # Run a single test file
bin/rails test path/to/test.rb:LINE      # Run a single test by line number
bin/rails test:system        # System tests (Capybara + Selenium)
bin/rubocop                  # Lint with rubocop-rails-omakase
bin/brakeman                 # Static security analysis
bin/bundler-audit            # Audit gems for known CVEs
bin/importmap audit          # Audit JS dependencies pulled via importmap
bin/ci                       # Full CI pipeline (setup, rubocop, security audits, tests, seed replant) — see config/ci.rb
```

`bin/jobs` runs the Solid Queue worker. `bin/kamal` and `bin/thrust` wrap the deploy/serve tooling.

## Architecture

**Rails 8 "Solid Trifecta"** — Active Record, Solid Cache, Solid Queue, and Solid Cable all run against SQLite, with one database per concern in production:

- `storage/production.sqlite3` — primary
- `storage/production_cache.sqlite3` — Solid Cache (`db/cache_schema.rb`, migrations under `db/cache_migrate`)
- `storage/production_queue.sqlite3` — Solid Queue (`db/queue_schema.rb`, `db/queue_migrate`)
- `storage/production_cable.sqlite3` — Solid Cable (`db/cable_schema.rb`, `db/cable_migrate`)

Development and test use a single SQLite file in `storage/`. See `config/database.yml`. Recurring jobs are configured in `config/recurring.yml`.

**Frontend** uses Hotwire (Turbo + Stimulus) with Propshaft asset pipeline and importmap-rails — there is no Node/bundler step. JS goes in `app/javascript/` and is served as ES modules.

**Deployment** is via Kamal (`config/deploy.yml`, `.kamal/`) running the app in Docker behind Thruster (`bin/thrust`), which adds HTTP caching, compression, and X-Sendfile in front of Puma.

## Style

Ruby style is enforced by `rubocop-rails-omakase` (see `.rubocop.yml`). Run `bin/rubocop -a` to autocorrect before committing — `bin/ci` will fail otherwise.
