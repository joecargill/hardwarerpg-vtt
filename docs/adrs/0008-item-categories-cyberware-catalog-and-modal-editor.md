# ADR 0008: Item Categories, Multi-Subtype Cyberware, Catalog, and View-First Modal Editor

- **Status:** Accepted
- **Date:** 2026-12-22

## Context

Items in *Hardware RPG* span six categories (`Gear`, `Weapon`, `Protection`, `Consumable`, `Cyberware`, `Hack`), where Weapons and Hacks carry a die (`d4`–`d12`), Protection carries independent Armor and/or Buffer (`1..3` or `+1..+3`), Consumables track `uses`/`uses_max`, Cyberware can combine multiple subtypes simultaneously (**Utility**, **Weapon**, **Protection**, **Trigger**) and be carried or installed, and Petty items occupy 0 slots (`Gear` and `Consumable` only, mutually exclusive with `Bulky`).

## Decision

We chose **persisted `item_category` with normalized trait columns, a dedicated `Installed Cyberware` container, a static YAML catalog, and a view-first `<dialog>` modal**:

1. **Persisted `item_category` & normalized relational traits (`Item`):** Store `item_category` (`nil` for conditions) on `items`, enforcing per-category field exclusivity. Multi-subtype Cyberware is represented relationally via `cyberware_utility`, `die_sides`, `dual_wield`, `armor_*`, `buffer_*`, `trigger_die_sides`, and `trigger_effect`, alongside fixed ruleset tags in `item_tags`.
2. **Dedicated `Installed Cyberware` container:** Each character's `installed_cyberware` container (`kind: "cyberware"`, shown only on the Character view) accepts only `cyberware` items, never supports petty items, clears `bulky`, and reduces Max CTL by 1 per active installed item.
3. **YAML Item Catalog (`CatalogItem`):** `CatalogItem` (`Data.define`) loads `config/catalog/*.yml` for modal form autofill and `db/seeds.rb`.
4. **View-first `<dialog>` modal editor:** Clicking an item opens a read/use view (`GET /items/:id`) with category, traits, tags, description, inline Equip toggle, `-`/`+` uses stepper, and Move/Uninstall/Trash actions, with an explicit **Edit** transition to the full form.

See [domain-model.md](../guides/domain-model.md) and [hardware-rpg-ruleset.md](../guides/hardware-rpg-ruleset.md) for category rules and tags.

## Alternatives Considered

- **JSON attributes blob for category-specific fields:** Rejected to preserve SQLite-level queryability, ActiveRecord validations, and clean schema visibility in `db/schema.rb`.
- **STI or `delegated_type` per item category:** Rejected because items change categories or move between Pack/storage/Trash uniformly, and Cyberware frequently combines multiple subtypes on one row.
- **Database-backed editable catalog table:** Rejected while the catalog tracks the core *Hardware RPG* ruleset; static YAML keeps versioning in git and seeding trivial.
- **Inline editing inside slot cards:** Rejected because mobile/tablet slot cards are too compact for multi-subtype Cyberware, tags, and descriptions.

## Consequences

- Adding new catalog items or ruleset tags requires editing YAML or `Item::Taggable::TAGS` without schema migrations.
- Cyberware items move cleanly between storage, Pack, and `Installed Cyberware`, automatically updating Max CTL and Armor/Buffer.

## Revisit Triggers

- User-authored homebrew item catalogs scoped per party or campaign (warranting a DB-backed catalog model).
- Item categories diverging into complex category-specific workflows that justify `delegated_type`.
