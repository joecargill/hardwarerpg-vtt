# AGENTS.md — Hardware RPG VTT

This file guides AI assistants and human contributors working on **Hardware RPG VTT**, a modern Ruby on Rails 8 virtual tabletop application.

---

## Tech Stack & Environment

- **Framework:** Ruby on Rails 8.1 (Ruby 3.3), following Rails Omakase defaults.
- **Database:** SQLite3 (multi-database production configuration with Solid Cache, Solid Queue, and Solid Cable).
- **Frontend:** Hotwire (Turbo 8 with Page Refreshes & Morphing + Stimulus), Importmap (no Node/Webpack build step), Tailwind CSS v4 (`tailwindcss-rails`).
- **Development:** Docker + Dev Containers (`.devcontainer/compose.yaml`).
  - Local URL: `http://hardwarerpg-vtt.localhost` (routed via local Traefik on port 80) or `http://localhost:3000`.
- **Production:** Kamal 2 + Thruster (`Dockerfile`, `config/deploy.yml`).

### Running Commands in the Devcontainer

Run all Rails, test, and lint commands inside the `rails-app` container:

```sh
# Start the devcontainer services
docker compose -f .devcontainer/compose.yaml up -d

# Run tests
docker compose -f .devcontainer/compose.yaml exec rails-app bash -c "cd /workspaces/hardwarerpg-vtt && bin/rails test"

# Run RuboCop (Omakase style)
docker compose -f .devcontainer/compose.yaml exec rails-app bash -c "cd /workspaces/hardwarerpg-vtt && bin/rubocop"

# Run Brakeman security scan
docker compose -f .devcontainer/compose.yaml exec rails-app bash -c "cd /workspaces/hardwarerpg-vtt && bin/brakeman --no-pager"

# Run migrations / seeds
docker compose -f .devcontainer/compose.yaml exec rails-app bash -c "cd /workspaces/hardwarerpg-vtt && bin/rails db:migrate db:seed"
```

---

## Architectural Philosophy (37signals / Rails Omakase)

Follow the conventions popularized by 37signals (Basecamp, HEY, Campfire):

1. **Rich Domain Models & Concerns — No Service Objects:**
   - Do **not** create `app/services/`.
   - Place domain logic directly on ActiveRecord models and organize cohesive behaviors into concerns:
     - Shared cross-model concerns live in `app/models/concerns/` (e.g., `GoldHolder`).
     - Single-model concerns live in a namespaced directory matching the model (e.g., `app/models/item/movable.rb`, `app/models/item/trashable.rb`).

2. **RESTful CRUD Everything:**
   - Avoid custom controller actions (`move`, `trash`, `restore`, `update_gold`) on monolithic controllers.
   - Instead, model state transitions as nested singular/plural RESTful resources:
     - `PATCH /items/:item_id/move` → `Items::MovesController#update`
     - `POST /items/:item_id/trashing` → `Items::TrashingsController#create`
     - `DELETE /items/:item_id/trashing` → `Items::TrashingsController#destroy`
     - `PATCH /characters/:character_id/gold` → `Characters::GoldsController#update`
   - Keep controllers thin (~15–30 lines) and delegate business logic to models.

3. **Database-Enforced Integrity:**
   - Prefer relational tables, foreign keys, partial unique indexes, and optimistic locking (`lock_version`) over serialized JSON blobs.
   - Wrap multi-row mutations (such as swapping two occupied inventory slots) in `ActiveRecord::Base.transaction`.

4. **`delegated_type` Policy:**
   - Use `delegated_type` only when subtypes require distinct database columns and schemas (e.g., if `Item` later splits into `Weapon`, `Armor`, and `Spellbook` with unique attributes).
   - Do not introduce `delegated_type` for subtypes that differ only by a string `kind` or `capacity` value (see [ADR 0001](docs/adrs/0001-relational-inventory-and-polymorphic-containers.md)).

5. **Real-Time UI via Turbo 8 Morphing + Solid Cable:**
   - The layout enables `turbo_refreshes_with method: :morph, scroll: :preserve`.
   - `Party` uses `broadcasts_refreshes`; child models declare `belongs_to :party, touch: true`.
   - Prefer page refreshes with morphing over brittle, fine-grained manual Turbo Stream DOM replacements.
   - Keep JavaScript minimal: small, focused Stimulus controllers using native browser APIs (HTML5 Drag-and-Drop, `<details>`, `<dialog>`). Do not introduce heavy JS frameworks or npm build steps.

---

## Core Domain Model

- **`Party`**: Owns `characters`, shared storage `containers` (`as: :owner`), `items`, and `gold`.
- **`Character`**: Belongs to a `Party`, tracks `gold`, and automatically creates a 10-slot `pack` (`Container`) upon creation. Supports free-to-carry `petty` items (`slot_position: nil`).
- **`Container`**: Polymorphically owned by either a `Character` (10-slot Pack) or a `Party` (Wagon: 6, Mule: 4, Vault: 30, or custom).
- **`Item`**: Belongs to a `Party` and `Container`. Active slotted items enforce uniqueness on `(container_id, slot_position)` via a partial unique index. Trashed items set `trashed_at` and `slot_position: nil` while retaining `container_id` for restoration.

---

## Architecture Decision Records (ADRs)

All significant architectural decisions are documented in `docs/adrs/` using numbered Markdown files (`NNNN-short-title.md`). Before changing core data modeling, state management, or real-time sync patterns:
1. Read existing ADRs in `docs/adrs/`.
2. Add a new ADR explaining the context, decision, alternatives considered, and consequences.

---

## Quality Bar Before Committing

- All Minitest unit and integration tests pass (`bin/rails test`).
- Zero RuboCop offenses (`bin/rubocop`).
- Zero Brakeman security warnings (`bin/brakeman --no-pager`).
- Avoid leaving unused files or unverified migrations in the working tree.
