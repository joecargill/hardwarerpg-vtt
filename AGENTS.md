# AGENTS.md — Hardware RPG VTT

**Hardware RPG VTT** is a Rails 8.1 (Ruby 3.3) virtual tabletop built in the **37signals Vanilla Rails** style: SQLite3 + Solid trio, Hotwire (Turbo 8 morphing + Stimulus), Importmap (`#nobuild`), Tailwind CSS v4, Dev Containers, and Kamal 2.

---

## Navigation — Read Before Editing

This file holds project invariants only. Before working on a task, read the relevant guide(s):

| When working on... | Read first |
| :--- | :--- |
| Models, concerns, POROs, controllers, routes | [docs/guides/vanilla-rails-architecture.md](docs/guides/vanilla-rails-architecture.md) |
| Gems, JS/Stimulus, Hotwire, ERB, Tailwind CSS, tests | [docs/guides/stack-and-frontend.md](docs/guides/stack-and-frontend.md) |
| UI tokens, typography, dark/light mode, `/styleguide` | [docs/guides/design-system.md](docs/guides/design-system.md) |
| Users, party roles, invites, inventory rules, slots, bulky items, trash, gold | [docs/guides/domain-model.md](docs/guides/domain-model.md) |
| Hardware RPG ruleset terms, attributes, cyberware, protection, wounds/strain | [docs/guides/hardware-rpg-ruleset.md](docs/guides/hardware-rpg-ruleset.md) |
| Deploying, hosting, Kamal, DigitalOcean, Cloudflare DNS, production ops, costs | [docs/guides/hosting-and-deployment.md](docs/guides/hosting-and-deployment.md) (production: https://terminal.hardwarerpg.com, ~$6/mo budget) |
| Major schema, state, or real-time design changes | [docs/adrs/README.md](docs/adrs/README.md) and [docs/adrs/0000-template.md](docs/adrs/0000-template.md) (read existing ADRs; follow the Nygard + MADR lifecycle) |
| Commit messages, git hooks, issue workflow (milestones & status), contributing | [CONTRIBUTING.md](CONTRIBUTING.md) |

---

## Non-Negotiable Invariants

1. **Stay Vanilla:** Fight hard before adding Ruby gems to `Gemfile`, and fight even harder before adding JS dependencies to `config/importmap.rb`. No Node/Webpack build steps, no React/SPA frameworks, no Redis, no RSpec/FactoryBot.
2. **No Service Objects (`app/services/`):** Put domain behavior directly on rich ActiveRecord models, focused concerns (`app/models/concerns/` or `app/models/<model>/`), and — when complexity genuinely justifies it — internal POROs / `ActiveModel::Model` classes inside `app/models/`.
3. **RESTful CRUD Everything:** Model state transitions as thin nested RESTful controllers (e.g., `Items::MovesController#update`, `Items::TrashingsController#create`), not custom verbs on monolithic controllers.
4. **Real-Time via Turbo 8 Morphing:** Keep `Party` using `broadcasts_refreshes` and child models using `belongs_to :party, touch: true`. Use native browser APIs + Stimulus (with optimistic UI + rollback where appropriate).
5. **Tailwind v4 `hidden` Rule:** Never put `hidden` on the same element as `flex`, `inline-flex`, `grid`, or `block` — wrap the flex element in a dedicated `<div class="hidden">`.
6. **Conventional Commits v1.0.0:** Every commit message MUST follow the [Conventional Commits v1.0.0 specification](https://www.conventionalcommits.org/en/v1.0.0/#specification) (`<type>[optional scope][!]: <description>`), enforced locally by `.githooks/commit-msg` (see [CONTRIBUTING.md](CONTRIBUTING.md)).
7. **User-Facing Brand (`Terminal`):** All user-facing UI, page titles, emails, and PWA metadata refer to the app as **Terminal** (`terminal.hardwarerpg.com`) — never leak `Hardware RPG VTT` into views or mailers (`Hardware RPG VTT` / `hardwarerpg-vtt` is strictly for engineering docs, repo, Rails module, and infrastructure).

---

## Devcontainer Commands

Local URL: `http://hardwarerpg-vtt.localhost` (Traefik on port 80) or `http://localhost:3000`.
Mailpit UI: `http://hardwarerpg-mail.localhost`.
Run all Rails, test, and lint commands inside the `rails-app` container:

```sh
# Start services (if not running)
docker compose -f .devcontainer/compose.yaml up -d

# Start local dev server (Puma + Tailwind watcher)
docker compose -f .devcontainer/compose.yaml exec rails-app bash -c "cd /workspaces/hardwarerpg-vtt && BINDING=0.0.0.0 bin/dev"

# Run Minitest suite
docker compose -f .devcontainer/compose.yaml exec rails-app bash -c "cd /workspaces/hardwarerpg-vtt && bin/rails test"

# Run Capybara/Selenium system tests
docker compose -f .devcontainer/compose.yaml exec rails-app bash -c "cd /workspaces/hardwarerpg-vtt && CAPYBARA_SERVER_PORT=3001 SELENIUM_HOST=selenium bin/rails test:system"

# Run RuboCop (Rails Omakase)
docker compose -f .devcontainer/compose.yaml exec rails-app bash -c "cd /workspaces/hardwarerpg-vtt && bin/rubocop"

# Run Brakeman security scan
docker compose -f .devcontainer/compose.yaml exec rails-app bash -c "cd /workspaces/hardwarerpg-vtt && bin/brakeman --no-pager -q"

# Migrations / seeds
docker compose -f .devcontainer/compose.yaml exec rails-app bash -c "cd /workspaces/hardwarerpg-vtt && bin/rails db:migrate db:seed"
```

---

## Quality Bar Before Committing

- `bin/rails test` passes with 0 failures / 0 errors.
- `bin/rubocop` reports 0 offenses.
- `bin/brakeman --no-pager -q` reports 0 security warnings.
- Significant architectural changes include a new numbered ADR using [docs/adrs/0000-template.md](docs/adrs/0000-template.md) and following the lifecycle in [docs/adrs/README.md](docs/adrs/README.md).
- Format all commit messages per [Conventional Commits v1.0.0](https://www.conventionalcommits.org/en/v1.0.0/#specification) (`<type>[optional scope][!]: <description>`, enforced by `.githooks/commit-msg`; see [CONTRIBUTING.md](CONTRIBUTING.md)): allowed types `feat`, `fix`, `build`, `chore`, `ci`, `docs`, `perf`, `refactor`, `revert`, `style`, `test`; optional lowercase `(scope)`; `!` and/or `BREAKING CHANGE:` footer for breaking changes; and one blank line before any body/footers.
- Commit logical, self-contained chunks as features progress rather than letting large multi-feature diffs accumulate.
