# ADR 0001: Relational Inventory & Polymorphic Containers (vs. JSON Blobs and `delegated_type`)

## Status

Accepted

## Context

Characters carry items in a fixed 10-slot pack (plus free-to-carry petty items), while a Party can own multiple distinct shared storage containers of varying capacities (e.g., Wagon: 6 slots, Mule: 4 slots, Vault: 30 slots, or custom containers). Players need to move items seamlessly within a container, between characters, and between characters and party containers in a multiplayer VTT environment.

We evaluated three architectural approaches:
1. **Serialized JSON strings** (as used in Kettlewright) on `characters` and `parties`.
2. **Rails `delegated_type`** for container types (`Wagon`, `Vault`, `Mule`, `CharacterPack`) or item types (`SlottedItem`, `PettyItem`).
3. **Normalized relational tables with polymorphic container ownership** (`Container belongs_to :owner, polymorphic: true` -> `Character` or `Party`, and `Item belongs_to :container`).

## Decision

We chose **normalized relational tables with polymorphic ownership on `Container`**:

- `Party` has many `characters`, has many shared `containers` (`as: :owner`), and tracks `gold` directly.
- `Character` belongs to `party`, has one 10-slot `pack` (`as: :owner, class_name: "Container"`), and tracks `gold` directly.
- `Container` belongs to `party` and polymorphic `owner` (`Character` or `Party`), with `name`, `capacity`, and `kind`.
- `Item` belongs to `party` and `container`, with `name`, `slot_position` (`0...capacity`), `petty` (`boolean`), `trashed_at` (`datetime`), and `lock_version` (`integer`).

### Why Not JSON Blobs?
JSON string blobs lack database-level uniqueness constraints, foreign keys, and row-level concurrency protection. In a multiplayer VTT, concurrent edits to a shared party inventory would overwrite each other and lose items.

### Why Not `delegated_type` (Yet)?
37signals uses `delegated_type` when multiple record types share a common wrapper table *and* each delegated type has its own distinct schema columns and behavior (e.g., Basecamp's `Recording` delegating to `Document`, `Todo`, `Upload`).

In our MVP:
- A `Wagon`, `Vault`, `Mule`, and `Character` pack share the exact same schema (`name`, `capacity`, `kind`). Creating separate tables per container type with zero unique columns would add join overhead and boilerplate without domain value.
- Similarly, splitting `SlottedItem` and `PettyItem` via `delegated_type` would require destroying and recreating delegated rows whenever an item is dragged between a numbered slot and a character's petty area.

### When to Revisit `delegated_type`
When items or containers evolve distinct schemas—for example, if `Weapon` (`damage_die`, `bulky`), `Armor` (`armor_rating`, `equipped`), and `Spellbook` (`charges`) need distinct columns, or if `Mount` containers gain HP/speed stats—`delegated_type` on `Item` (e.g., `Item delegated_type :itemable`) or `Container` will become the idiomatic next step.

## Consequences

- Every move across the entire party (character-to-character, character-to-wagon, wagon-to-vault) is a single uniform operation on `Item` (`item.move_to!(target_container:, slot_position:, petty:)`).
- Gold is tracked as a dedicated integer column via the `GoldHolder` concern on `Party` and `Character`, never consuming inventory slots.
- SQLite enforces slot integrity directly via a partial unique index.
