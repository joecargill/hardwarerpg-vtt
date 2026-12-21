# ADR 0008: Item Categories, Multi-Subtype Cyberware, Catalog, and View-First Modal Editor

## Status

Accepted

## Context

Items in *Hardware RPG* span six categories (`Gear`, `Weapon`, `Protection`, `Consumable`, `Cyberware`, `Hack`), where:
- **Weapons** and **Hacks** both carry a single die (`d4`–`d12`, with optional `dual_wield` on Weapons/Cyberware).
- **Protection** carries independent **Armor** and/or **Buffer** (`1..3` or `+1..+3`).
- **Consumables** track `uses` / `uses_max` (`1..999`), staying in their slot at `0` until moved or trashed.
- **Cyberware** can combine multiple subtypes simultaneously (**Utility**, **Weapon**, **Protection**, and **Trigger** with `trigger_die_sides` + `trigger_effect`) and can be carried in a Pack/container or installed into a character's `Installed Cyberware` container (reducing Max CTL by 1 per active installed item).
- **Petty** items occupy 0 slots, are restricted to `Gear` and `Consumable` (displaying `x<uses>` when applicable), and cannot be `Bulky` or carry other tags.

## Decision

1. **Persisted `item_category` & Normalized Relational Traits (`Item`):**
   - Store `item_category` (`gear`, `weapon`, `protection`, `consumable`, `cyberware`, `hack`; `nil` for conditions) on `items`, enforcing per-category field exclusivity and required fields.
   - Represent multi-subtype Cyberware relationally without JSON blobs via `cyberware_utility` (`boolean`), `die_sides`, `dual_wield`, `armor_*`, `buffer_*`, `trigger_die_sides`, and `trigger_effect`, deriving `Item#cyberware_subtypes`.
   - Store fixed ruleset tags (`Item::Taggable::TAGS`) in `item_tags(item_id, name)` with a unique index and `ON DELETE CASCADE`.

2. **Dedicated `Installed Cyberware` Container & Install/Uninstall Workflows:**
   - Each character's `installed_cyberware` container (`kind: "cyberware"`, capacity `20`, shown only on `characters/show`) accepts only `cyberware` items (`Container#accepts_item?`, `Item#only_cyberware_in_cyberware_container`), never supports petty items, and clears `bulky`.
   - Players and GMs can install cyberware from the character's Pack, shared party storage, or the catalog (`Characters::CyberwareInstallationsController`) and uninstall it back to an eligible container (`Items::UninstallsController`).

3. **YAML Item Catalog (`CatalogItem`) & View-First `<dialog>` Modal Editor:**
   - `CatalogItem` (`Data.define`) loads `config/catalog/{armory,equipment,cyberware,hacks,prototypes}.yml` for form autofill, `Character::Draft`, and `db/seeds.rb`.
   - Clicking an item opens `<dialog id="item_editor_dialog">` (`GET /items/:id`) showing category, traits, tags, `description`, an inline Equip toggle for pack protection, a `-`/`+` uses stepper (`Items::UsesController#update`), Move/Uninstall/Trash actions, and an **Edit** button (`GET /items/:id/edit`).

## Consequences

- Adding new catalog items or ruleset tags requires editing YAML or `Item::Taggable::TAGS` without schema migrations.
- Cyberware items move cleanly between storage, Pack, and `Installed Cyberware`, automatically updating Max CTL and Armor/Buffer.
