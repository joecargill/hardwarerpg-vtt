# Next Steps Plan — Hardware RPG VTT

This plan captures the follow-up bug fixes, architectural refactors, ADR/documentation alignment, and test improvements identified during the codebase review.

Each numbered item is **self-contained** so it can be picked up in its own fresh conversation without loading the rest of the codebase into context first.

---

## How to Use This Plan

1. Start a fresh conversation and reference the item number (e.g., *"Let's complete Item 1 in `docs/NEXT_STEPS.md`"*).
2. Create a new branch off `main` using the item's suggested branch name.
3. Verify git author email is `dev@joecargill.net` (`git config --local user.email`) and follow Conventional Commits v1.0.0 (`CONTRIBUTING.md`).
4. Implement the item's tasks and run the verification suite inside the `rails-app` devcontainer:
   - `bin/rails test` (0 failures, 0 errors)
   - `bin/rubocop` (0 offenses)
   - `bin/brakeman --no-pager -q` (0 security warnings)
   - `bin/rails test:system` (when noted in the item)
5. Mark the item `[x]` in the Master Checklist below (and optionally link the PR number), then open a Pull Request against `main` using `.github/pull_request_template.md`.

---

## Master Progress Checklist

| Done | # | Item | Priority | Suggested Branch | Dependencies |
| :---: | :---: | :--- | :--- | :--- | :--- |
| [ ] | 1 | [Fix `Item::Movable` Bugs, Remove Narration Comments, & Bump Brakeman](#item-1-fix-itemmovable-bugs-remove-narration-comments--bump-brakeman) | High | `fix/movable-bugs-and-brakeman` | None |
| [ ] | 2 | [Rebuild ADRs, Establish ADR Lifecycle, & Sync Guides](#item-2-rebuild-adrs-establish-adr-lifecycle--sync-guides) | High | `docs/adr-lifecycle-and-doc-sync` | None |
| [ ] | 3 | [UI & CSS Cleanup — Inline SVGs & Monochrome Token Simplification](#item-3-ui--css-cleanup--inline-svgs--monochrome-token-simplification) | Medium | `refactor/inline-svgs-and-css-tokens` | None |
| [ ] | 4 | [Simplify `Characters::ConditionsController` to Turbo 8 Morphing](#item-4-simplify-charactersconditionscontroller-to-turbo-8-morphing) | Medium | `refactor/conditions-turbo-morphing` | None |
| [ ] | 5 | [Split `item_dialog_controller.js` into Focused Stimulus Controllers](#item-5-split-item_dialog_controllerjs-into-focused-stimulus-controllers) | High | `refactor/split-item-dialog-controller` | None |
| [ ] | 6 | [Add Targeted Capybara System Tests for Core Stimulus Workflows](#item-6-add-targeted-capybara-system-tests-for-core-stimulus-workflows) | High | `test/stimulus-system-tests` | Recommended after Item 5 |
| [ ] | 7 | [Refactor `Item` & `Container` Model Complexity and Parameter Lists](#item-7-refactor-item--container-model-complexity-and-parameter-lists) | Medium | `refactor/item-and-container-models` | None |
| [ ] | 8 | [Audit & Optional Cleanup of Repeated Controller Authorization Guards](#item-8-audit--optional-cleanup-of-repeated-controller-authorization-guards) | Low | `refactor/controller-authorization-concern` | None |

---

## Item 1: Fix `Item::Movable` Bugs, Remove Narration Comments, & Bump Brakeman

- **Priority:** High
- **Suggested Branch:** `fix/movable-bugs-and-brakeman`
- **Commit Scope:** `inventory`, `build`
- **Dependencies:** None

### Why / Context
- `Item::Movable#move_to_slot!` computes `effective_bulky = target_container.character_cyberware? ? false : bulky?`, but does not pass `effective_bulky` into `swap_with!`. Inside `swap_with!`, `needed_size = bulky? ? 2 : 1` ignores the cyberware-container rule, so swapping a bulky cyberware item into an occupied `Installed Cyberware` slot can miscompute space and slot size.
- `Item::Movable#place_in_open_slot!` and `swap_with!` call `update_columns(slot_position: nil)` before `update!`. If `update!` raises `ActiveRecord::RecordInvalid`, SQLite rolls back the transaction, but the in-memory Ruby `slot_position` attribute remains `nil` (unlike `Item#update_details!`, which explicitly rescues and restores `self.slot_position`).
- `app/models/item/movable.rb` (lines 209, 224, 236) still contains obvious narration comments (`# Place occupant into source container`), which `docs/guides/vanilla-rails-architecture.md` section 6 explicitly forbids.
- `bin/brakeman` prepends `--ensure-latest` and currently exits with code `5` because `Gemfile.lock` pins Brakeman 8.1.0 while 8.1.1 is available, causing CI (`scan_ruby`) to fail.

### Concrete Tasks
- [ ] Pass `effective_bulky` (or `needed_size`) from `Item::Movable#move_to_slot!` into `swap_with!` (`app/models/item/movable.rb`), and add a unit test in `test/models/inventory_test.rb` covering swapping a bulky cyberware item into an occupied `Installed Cyberware` slot.
- [ ] Capture and restore in-memory `slot_position` (and `occupant.slot_position` where applicable) on `ActiveRecord::RecordInvalid` after `update_columns(slot_position: nil)` in `place_in_open_slot!` and `swap_with!`, matching `Item#update_details!`. Add a regression test in `test/models/inventory_test.rb`.
- [ ] Remove the obvious narration comments in `app/models/item/movable.rb` (keeping the load-bearing `update_columns` comment explaining the partial unique index constraint).
- [ ] Run `bundle update brakeman` inside the devcontainer so `Gemfile.lock` is on the latest 8.1.x release and `bin/brakeman --no-pager` exits `0`.

### Key Files
- `app/models/item/movable.rb`
- `test/models/inventory_test.rb`
- `Gemfile.lock`

### Verification
- `bin/rails test` (0 failures, 0 errors)
- `bin/rubocop` (0 offenses)
- `bin/brakeman --no-pager` (exits `0`, 0 warnings)

---

## Item 2: Rebuild ADRs, Establish ADR Lifecycle, & Sync Guides

- **Priority:** High
- **Suggested Branch:** `docs/adr-lifecycle-and-doc-sync`
- **Commit Scope:** `adr`, `docs`, `agents`
- **Dependencies:** None

### Why / Context
- Several ADRs have drifted out of sync with the codebase:
  - ADRs `0002`, `0004`, and `0007` still reference `Character::Draft` and `character_creator_controller.js` (replaced in commit `06d4eae` by editable blank/generated creation with `Character::Traits` and `character_form_controller.js`).
  - ADR `0007` omits the `Exposed` status alert (`Stamina = 0`) and describes `Encumbered` as `Stamina = 0` instead of `10/10 Pack slots`.
  - ADR `0009` does not mention `ThemePreference` (`HttpOnly` `theme` cookie for unauthenticated pages).
- Guides also have minor drift: `docs/guides/stack-and-frontend.md` line 26 still mentions "Pointer-Events Drag-and-Drop" (contradicting Tap-to-Move in ADR `0004` and `docs/guides/domain-model.md`), and `CONTRIBUTING.md` line 50 still references `HP overrides` instead of `Stamina`.
- We need an industry-standard **Nygard + MADR** ADR lifecycle so future architectural changes mark superseded/deprecated ADRs cleanly rather than letting stale ADRs mislead developers and coding agents.

### Concrete Tasks
- [ ] Create `docs/adrs/README.md` documenting:
  - Status lifecycle: `Proposed` -> `Accepted` -> `Deprecated` or `Superseded by [ADR NNNN](NNNN-short-title.md)`.
  - Rules for superseding/amending an ADR (update the old ADR's `Status` + add a short supersession note at the top; link `Supersedes: [ADR NNNN](...)` in the new ADR; never silently delete historical context once superseded).
  - Role split: `docs/guides/` is the single living reference for *"how it works today"*, while `docs/adrs/` is the durable log of *"why we chose X over Y, and when to revisit"* (avoiding volatile method/controller/seed inventories inside ADRs).
  - An index table of all ADRs (`0001`–`0010`+) with Title, Status, and Date.
- [ ] Create `docs/adrs/0000-template.md` with standard sections: `Status`, `Date`, `Supersedes` / `Superseded by` (optional), `Context`, `Decision`, `Alternatives Considered`, `Consequences`, and `Revisit Triggers`.
- [ ] Rebuild/rewrite `docs/adrs/0001-*.md` through `0010-*.md` to the current system state as a clean baseline using the standardized header format:
  - Remove stale `Character::Draft` and `character_creator_controller.js` references from ADRs `0002`, `0004`, and `0007` (reflecting `Character::Traits` and `character_form_controller.js`).
  - Update ADR `0007` to include the `Exposed` status alert (`Stamina = 0`) and clarify `Encumbered` (`10/10 Pack slots`).
  - Update ADR `0009` to include `ThemePreference` (`HttpOnly` `theme` cookie).
  - Trim volatile implementation inventories that already live in `docs/guides/`.
- [ ] Fix `docs/guides/stack-and-frontend.md` line 26 (remove stale "Pointer-Events Drag-and-Drop" phrasing; align with Tap-to-Move).
- [ ] Fix `CONTRIBUTING.md` line 50 (`HP overrides` -> `Stamina`) and link `docs/adrs/README.md` and `docs/adrs/0000-template.md` in both `AGENTS.md` and `CONTRIBUTING.md`.

### Key Files
- `docs/adrs/README.md` (new)
- `docs/adrs/0000-template.md` (new)
- `docs/adrs/0001-*.md` .. `docs/adrs/0010-*.md`
- `docs/guides/stack-and-frontend.md`
- `AGENTS.md`
- `CONTRIBUTING.md`

### Verification
- Check all markdown links across `AGENTS.md`, `CONTRIBUTING.md`, `docs/guides/`, and `docs/adrs/` resolve to existing files.
- `bin/rails test`, `bin/rubocop`, `bin/brakeman --no-pager -q` pass.

---

## Item 3: UI & CSS Cleanup — Inline SVGs & Monochrome Token Simplification

- **Priority:** Medium
- **Suggested Branch:** `refactor/inline-svgs-and-css-tokens`
- **Commit Scope:** `ui`, `design-system`
- **Dependencies:** None

### Why / Context
- `app/views/parties/show.html.erb` (lines 103 and 187) contains two inline `<svg>` chevron tags, violating `docs/guides/design-system.md` rule 3 (*"Icons belong in `IconHelper`, not inline `<svg>` tags in ERB templates"*).
- `app/assets/tailwind/tokens.css` (395 lines) defines `--ds-armor-*`, `--ds-buffer-*`, `--ds-wound-*`, `--ds-strain-*`, `--ds-hack-*`, `--ds-weapon-*`, `--ds-trigger-*`, and `--ds-cyberware-*` four times each (light, dark, `@media` fallback, `light-dark()`) even though all of them resolve to the exact same monochrome tokens.

### Concrete Tasks
- [ ] Add a `chevron_down_icon` helper (accepting `classes:` and optional `data:`) in `app/helpers/icon_helper.rb` and replace both inline `<svg>` tags in `app/views/parties/show.html.erb`.
- [ ] Simplify the redundant monochrome domain token definitions in `app/assets/tailwind/tokens.css` into single-line aliases pointing at `--ds-ink`, `--ds-surface`, `--ds-control-hover`, and `--ds-line-strong` while preserving every `@theme inline` utility class (`text-armor-ink`, `bg-wound-surface`, etc.).
- [ ] Run `bin/rails tailwindcss:build` inside the devcontainer and verify `/styleguide`, Party view, and Character sheet render identically in light and dark modes.

### Key Files
- `app/helpers/icon_helper.rb`
- `app/views/parties/show.html.erb`
- `app/assets/tailwind/tokens.css`

### Verification
- `bin/rails tailwindcss:build` succeeds.
- `bin/rails test`, `bin/rubocop`, `bin/brakeman --no-pager -q` pass.

---

## Item 4: Simplify `Characters::ConditionsController` to Turbo 8 Morphing

- **Priority:** Medium
- **Suggested Branch:** `refactor/conditions-turbo-morphing`
- **Commit Scope:** `characters`
- **Dependencies:** None

### Why / Context
- `Characters::ConditionsController#respond_to_condition_change` (`app/controllers/characters/conditions_controller.rb` lines 71–95) is the only controller action in the app rendering manual `turbo_stream.replace` (`app/views/characters/conditions/character_card.turbo_stream.erb`) and parsing `request.referer` to guess whether the user is on `/characters/:id` or `/parties/:id`.
- Every other mutation (`Characters::StatsController`, `Items::UsesController`, `Items::EquippingsController`) uses standard redirects + Turbo 8 page-refresh morphing (`turbo_refreshes_with method: :morph, scroll: :preserve`).

### Concrete Tasks
- [ ] Replace `respond_to_condition_change` and its `character_sheet_request?` referer-sniffing in `app/controllers/characters/conditions_controller.rb` with standard `redirect_back_or_to @character` (matching `Characters::StatsController`).
- [ ] Remove `app/views/characters/conditions/character_card.turbo_stream.erb` once nothing references it.
- [ ] Update any controller tests in `test/controllers/inventory_flow_test.rb` (or related test files) that assert a `turbo_stream` response for condition changes, and verify adding, adjusting, updating, and removing Wounds/Strain updates both Party and Character views cleanly.

### Key Files
- `app/controllers/characters/conditions_controller.rb`
- `app/views/characters/conditions/character_card.turbo_stream.erb`
- `test/controllers/inventory_flow_test.rb`

### Verification
- `bin/rails test` (0 failures, 0 errors)
- `bin/rubocop` (0 offenses)
- `bin/brakeman --no-pager -q` (0 warnings)

---

## Item 5: Split `item_dialog_controller.js` into Focused Stimulus Controllers

- **Priority:** High
- **Suggested Branch:** `refactor/split-item-dialog-controller`
- **Commit Scope:** `ui`, `inventory`
- **Dependencies:** None

### Why / Context
- `app/javascript/controllers/item_dialog_controller.js` has grown to 1,018 lines and 64 Stimulus targets because it owns five distinct responsibilities on the persistent `<dialog id="item_editor_dialog">`:
  1. Modal `<dialog>` lifecycle, backdrop click, Turbo Frame submit handling, and autofocus.
  2. Catalog & transport autocomplete combobox search and autofill.
  3. Item category, size (`standard`/`bulky`/`petty`), and cyberware-subtype form state.
  4. Five separate `-`/`+` stepper implementations (die, armor, buffer, trigger die, uses max, generic number).
  5. Wound/Strain severity, source, and live table preview.

### Concrete Tasks
- [ ] Slim `app/javascript/controllers/item_dialog_controller.js` down to a thin `<dialog>` shell (~80–100 lines: `open`, `close`, `recordPointerDown`, `backdropClick`, `handleSubmitEnd`, `clearFrame`, `startMove`, autofocus).
- [ ] Extract focused `#nobuild` Stimulus controllers mounted *inside* `<turbo-frame id="item_editor_frame">` templates:
  - `catalog_autocomplete_controller.js` — combobox search, keyboard navigation, and dispatching a custom selection event (reused by `app/views/items/_form.html.erb` and `app/views/containers/_form.html.erb`).
  - `item_form_controller.js` — category/size/petty/cyberware-subtype visibility, dual-wield and armor/buffer protection toggles, and applying catalog autofill events (`app/views/items/_form.html.erb`).
  - `condition_form_controller.js` — Wound/Strain kind toggle, source toggle, severity stepper sync, and live injury/tier/effect preview (`app/views/characters/conditions/new.html.erb`).
  - `stepper_controller.js` — reusable `-`/`+` stepper for discrete lists (`d4..d12`) and bounded integers (armor/buffer `1..3`, `uses_max` `1..999`, severity `1..12`, container capacity, Creds in `app/views/shared/_gold_modal.html.erb`).
- [ ] Ensure zero new JS dependencies in `config/importmap.rb` and strict adherence to the Tailwind v4 `hidden` rule across all updated templates.

### Key Files
- `app/javascript/controllers/item_dialog_controller.js`
- `app/javascript/controllers/catalog_autocomplete_controller.js` (new)
- `app/javascript/controllers/item_form_controller.js` (new)
- `app/javascript/controllers/condition_form_controller.js` (new)
- `app/javascript/controllers/stepper_controller.js` (new)
- `app/views/items/_form.html.erb`
- `app/views/containers/_form.html.erb`
- `app/views/characters/conditions/new.html.erb`
- `app/views/shared/_gold_modal.html.erb`

### Verification
- `bin/rails test`, `bin/rubocop`, `bin/brakeman --no-pager -q` pass.
- Manual or system-test verification of Item create/edit (all 6 categories + cyberware subtypes + catalog autofill), Container create/edit, Condition add/preview, and Creds modal.

---

## Item 6: Add Targeted Capybara System Tests for Core Stimulus Workflows

- **Priority:** High
- **Suggested Branch:** `test/stimulus-system-tests`
- **Commit Scope:** `test`
- **Dependencies:** Recommended after Item 5 (so tests lock down the refactored Stimulus controllers)

### Why / Context
- `test/system/` is currently empty even though `capybara`, `selenium-webdriver`, `ApplicationSystemTestCase`, and a `selenium` service in `.devcontainer/compose.yaml` are already configured, and `.github/workflows/ci.yml` runs `bin/rails db:test:prepare test:system`.
- ~1,900 lines of custom Stimulus JS (`item_dialog_controller.js` / split form controllers, `inventory_move_controller.js`, `swipe_delete_controller.js`, `character_form_controller.js`) currently have zero automated browser coverage.

### Concrete Tasks
- [ ] Add focused Capybara system tests in `test/system/`:
  - Item modal workflow: open empty slot modal, search & autofill from catalog, toggle categories/cyberware subtypes/protection/steppers, submit, and verify persistence.
  - Tap-to-move workflow (`inventory_move_controller.js`): select move handle, swap slots within a pack, move an item to petty, move across containers, and verify optimistic rollback + error toast on a rejected move.
  - Character creation & conditions workflow (`character_form_controller.js` + condition modal): roll individual fields / Roll All, create character, open Add Condition modal, and verify live severity/source preview + submission.
- [ ] Verify `bin/rails test:system` runs cleanly inside the devcontainer against the `selenium` service (`SELENIUM_HOST=selenium CAPYBARA_SERVER_PORT=3001`) and passes without flakiness.

### Key Files
- `test/application_system_test_case.rb`
- `test/system/` (new test files)

### Verification
- `bin/rails test` (0 failures, 0 errors)
- `bin/rails test:system` (all new system tests pass, 0 skips)
- `bin/rubocop` (0 offenses)
- `bin/brakeman --no-pager -q` (0 warnings)

---

## Item 7: Refactor `Item` & `Container` Model Complexity and Parameter Lists

- **Priority:** Medium
- **Suggested Branch:** `refactor/item-and-container-models`
- **Commit Scope:** `inventory`
- **Dependencies:** None

### Why / Context
- `app/models/item.rb` (441 lines) and `app/models/container.rb` (410 lines) have grown large:
  - Category and cyberware-subtype normalization/validation (~130 lines) live directly in `Item`.
  - `Item#update_details!` (`app/models/item.rb` lines 153–265) takes 15 keyword arguments with an `UNCHANGED` sentinel; `Container#add_item!` (`app/models/container.rb` lines 201–277) takes 17 keyword arguments; `ItemsController#assign_optional_trait_attributes` duplicates the same attribute list.
  - `Container#destroy_and_trash_items!` clears `container_id` and `slot_position` and sets `trashed_at`, and should also clear `equipped: false` defensively in SQL.

### Concrete Tasks
- [ ] Extract category and cyberware-subtype normalization/validation from `app/models/item.rb` into a focused concern (`app/models/item/categorizable.rb`).
- [ ] Simplify `Item#update_details!` and `Container#add_item!` parameter lists (and `ItemsController#assign_optional_trait_attributes`) using clean attributes hashes (and/or a small internal `app/models/` PORO if warranted) without introducing `app/services/`.
- [ ] Update `Container#destroy_and_trash_items!` to also set `equipped: false` on trashed items.
- [ ] Add/update unit tests in `test/models/inventory_test.rb` as needed.

### Key Files
- `app/models/item.rb`
- `app/models/item/categorizable.rb` (new)
- `app/models/container.rb`
- `app/controllers/items_controller.rb`
- `test/models/inventory_test.rb`

### Verification
- `bin/rails test` (0 failures, 0 errors)
- `bin/rubocop` (0 offenses)
- `bin/brakeman --no-pager -q` (0 warnings)

---

## Item 8: Audit & Optional Cleanup of Repeated Controller Authorization Guards

- **Priority:** Low
- **Suggested Branch:** `refactor/controller-authorization-concern`
- **Commit Scope:** `auth`
- **Dependencies:** None

### Why / Context
- Several controllers (`CharactersController`, `ItemsController`, `PartiesController`, `Characters::ConditionsController`, `Characters::GoldsController`, `Parties::MembershipsController`, `Parties::TrashesController`, `Parties::InvitesController`) repeat similar `require_game_master`, `require_character_manager`, and `manageable_by?` redirect/flash guards.
- A light review can determine whether a thin controller concern reduces boilerplate cleanly without hiding per-endpoint access nuances (such as players moving items *into* teammates' packs).

### Concrete Tasks
- [ ] Audit all `before_action` authorization guards across `app/controllers/`.
- [ ] Extract a small, explicit concern (e.g., `app/controllers/concerns/party_authorization.rb`) only for guards that are genuinely identical across multiple controllers, keeping controller-specific exceptions explicit.
- [ ] Verify all authorization and role-flow tests pass without behavior changes.

### Key Files
- `app/controllers/concerns/party_authorization.rb` (if warranted)
- `app/controllers/**/*_controller.rb`

### Verification
- `bin/rails test` (0 failures, 0 errors)
- `bin/rubocop` (0 offenses)
- `bin/brakeman --no-pager -q` (0 warnings)
