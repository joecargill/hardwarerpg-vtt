# ADR 0009: Persisted Item Categories, Multi-Subtype Cyberware, Hacks, and Installed Cyberware

## Status

Accepted

## Context

In [ADR 0007](0007-item-traits-tags-and-modal-editor.md), `Item#item_category` was inferred dynamically from populated columns (`die_sides`, `armor_value`, `uses_max`) because the four categories (`gear`, `weapon`, `armor`, `consumable`) were mutually exclusive and had disjoint columns.

Supporting *Hardware RPG*'s **Hacks** and **Cyberware** broke that assumption:
- **Hacks** occupy 1 pack slot and use a stress die (`d4`–`d12`) just like Weapons, making `die_sides.present?` ambiguous without a stored category.
- **Cyberware** can combine multiple subtypes simultaneously — **Utility** (passive effect, no die, protection, or trigger), **Weapon** (`die_sides`), **Protection** (`protection_*`), and **Trigger** (`trigger_die_sides` + `trigger_effect`) — so a single Cyberware item can carry multiple capabilities (e.g., `Kinetic Barrier`).
- Installed cyberware does not occupy pack slots, is displayed only on the character sheet (not on the party overview), and reduces the character's **Max CTL** by `1` per installed item.

## Decision

1. **Persist `item_category` on `items`:**
   - Add `item_category` (`string`, nullable for `wound`/`strain` conditions) supporting `gear`, `weapon`, `protection`, `consumable`, `cyberware`, and `hack`.
   - Enforce per-category field exclusivity and required fields in `Item` (`weapon`/`hack` require `die_sides`; `protection` requires `protection_*`; `consumable` requires `uses_max`; `cyberware` requires at least one active subtype).

2. **Represent Cyberware Subtypes Relationally Without JSON Blobs:**
   - Add `cyberware_utility` (`boolean, default: false, null: false`), `trigger_die_sides` (`integer`), and `trigger_effect` (`text`) on `items`, and derive `Item#cyberware_subtypes` from `[cyberware_utility?, die_sides.present?, protection?, has_trigger?]`.
   - Avoid serialized JSON arrays so queries, validations, and updates remain standard SQL and ActiveRecord.

3. **Dedicated `Installed Cyberware` Container per Character:**
   - Scope `Character#pack` (`kind: "pack"`, capacity `10`) and add `Character#installed_cyberware` (`kind: "cyberware"`, capacity `20`, position `1`), created automatically on character creation and backfilled for existing characters.
   - Enforce cyberware-only admission via `Container#accepts_item?`, `Item#only_cyberware_in_cyberware_container`, `Item::Movable`, and `Item::Trashable#restore!` (skipping `installed_cyberware` for non-cyberware items).
   - Render `Installed Cyberware` only on `characters/show` (never on `parties/show`), and compute `Character#max_stat("control")` dynamically as `[control_max - installed_cyberware_count, 0].max` while clamping `effective_stat("control")` to `max_stat("control")`.

## Consequences

- `CatalogItem` payloads and `db/seeds.rb` map directly to `item_category` and `cyberware_subtypes` for all Armory, Equipment, Cyberware, and Hack entries.
- Cyberware items can be carried in a pack or party container (without granting protection or costing Max CTL) and moved into `Installed Cyberware` when installed.
- Deleting or trashing an installed cyberware item immediately restores the character's Max CTL without manual stat edits.
