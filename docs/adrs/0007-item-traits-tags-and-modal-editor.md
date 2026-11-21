# ADR 0007: Structured Item Categories, Description, Fixed Tags, and View-First Modal Editor

## Status

Accepted

## Context

In the Cairn-based ruleset, items fall into one of four mutually exclusive categories (`Gear`, `Weapon`, `Armor`, `Consumable`), each surfacing only its relevant options while sharing tags and description:
- **Gear:** Plain equipment with no die, armor, or usage counter.
- **Weapon:** Carries a single die option (`d4`–`d12`).
- **Armor:** Carries a single armor option (`1`–`3` base Armor or `+1`–`+3` bonus Armor), where a Character's total Armor equals the highest base Armor plus the sum of bonus Armor values among carried pack items, capped at `3`.
- **Consumable:** Tracks usage counts (`uses` / `uses_max`) that stay in the slot at `0` until explicitly moved or trashed.
- **Tags & Description:** Any non-petty item can carry `Bulky` and fixed ruleset tags (`autofire`, `precise`, `slow`, `blast`). Items can also hold a `description` that should not clutter the inventory grid or Party view.

We considered parsing traits out of item names with regular expressions versus storing structured fields, allowing mixed Weapon/Armor/Consumable traits versus mutually exclusive categories, and exposing edit forms inline on the grid versus a View-first `<dialog>` modal workflow.

## Decision

1. **Structured Nullable Columns + Mutually Exclusive Categories (`Item`):**
   - Store `armor_kind` (`"base"` / `"bonus"`), `armor_value` (`1..3`), `die_sides` (`4, 6, 8, 10, 12`), `uses`, `uses_max`, and `description` (`text`, max 1000 chars) on `items`, backed by `Item::Armorable` and `Item::Usable`.
   - Enforce mutual exclusivity across Weapon (`die_sides`), Armor (`armor_kind`/`armor_value`), and Consumable (`uses`/`uses_max`), clearing inactive category fields automatically when `item_category` changes.
   - Keep `bulky` as its existing boolean column on `items` so slot sizing and `Container::BulkySlotPlanner` remain join-free.

2. **Normalized Relational `item_tags` Table with Fixed Vocabulary:**
   - Store tags in `item_tags(item_id, name)` with a unique index on `[item_id, name]` and `ON DELETE CASCADE`, managed via `Item::Taggable`.
   - Enforce a fixed ruleset vocabulary (`Item::Taggable::TAGS`) instead of arbitrary user strings or JSON blobs, disallowing tags on `petty` items and `condition` items.

3. **View-First `<dialog>` + `<turbo-frame>` Modal Workflow with Dynamic Edit Form & Minimal Inline Create:**
   - Keep `+ Empty slot` and `+ Add petty` as minimal 1-line inline name inputs (without a `Bulky` checkbox or description), offering an edit (pencil) button (`GET /containers/:container_id/items/new`) to enter the full creation modal before saving.
   - Existing inventory items open `<dialog id="item_editor_dialog">` (`<turbo-frame id="item_editor_frame">`) on click (`GET /items/:id`), displaying category, traits, tags, `description` (hidden on the Party inventory grid), the `-`/`+` uses stepper for Consumables via `Items::UsesController#update` (`PATCH /items/:item_id/uses`), and an **Edit** button (`GET /items/:id/edit`) in the header.
   - Inventory item cards show read-only current uses (`"X uses"`, without max) alongside a dedicated Move handle supporting Tap-to-Move and Pointer Drag-and-Drop.
   - In the edit/create modal, selecting `Gear`, `Weapon`, `Armor`, or `Consumable` dynamically shows and enables only that category's controls (pill radio buttons for Die or Armor, Current/Max inputs for Consumable) while always showing `Tags` (for non-petty items) and `Description`.

## Consequences

- Character Armor (`Character::Stats#armor`) is computed directly from active carried pack items (`[max_base + sum_bonus, 3].min`) and shown on individual character sheets and the My Characters roster (not on the party inventory card).
- Adding new fixed ruleset tags requires extending `Item::Taggable::TAGS` without schema migrations.
- `Wound` and `Strain` conditions continue to use their lightweight inline `1..12` stepper and reject armor, die, uses, description, and tags.
