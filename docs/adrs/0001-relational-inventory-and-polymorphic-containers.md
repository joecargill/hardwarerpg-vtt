# ADR 0001: Relational Inventory & Polymorphic Containers (vs. JSON Blobs and `delegated_type`)

## Status

Accepted

## Context

Characters carry items in a fixed 10-slot Pack (plus free-to-carry petty items) and install cyberware in a dedicated `Installed Cyberware` container, while a Party can own multiple distinct shared storage containers of varying capacities (`Motorcycle`: 2 slots, `Car`: 6 slots, `Van`: 10 slots, `Vault`: 30 slots, or custom containers from `1` to `100` slots). Players need to move items seamlessly within a container, between characters, and between characters and party containers in a multiplayer VTT environment.

We evaluated three architectural approaches:
1. **Serialized JSON strings** on `characters` and `parties`.
2. **Rails `delegated_type`** for container types (`Motorcycle`, `Car`, `Van`, `Vault`, `CharacterPack`) or item types (`SlottedItem`, `PettyItem`).
3. **Normalized relational tables with polymorphic container ownership** (`Container belongs_to :owner, polymorphic: true` -> `Character` or `Party`, and `Item belongs_to :container`).

## Decision

We chose **normalized relational tables with polymorphic ownership on `Container`**:

- `Party` has many `characters`, has many shared `containers` (`as: :owner`), and tracks Creds (`gold`) directly via `GoldHolder`.
- `Character` belongs to `party` (and optionally `user`), automatically creates two owned containers (`pack` with `kind: "pack"`, capacity `10`; `installed_cyberware` with `kind: "cyberware"`, capacity `20`), and tracks Creds (`gold`) directly via `GoldHolder`.
- `Container` belongs to `party` and polymorphic `owner` (`Character` or `Party`), with `name`, `capacity`, `kind`, and `position`.
- `Item` belongs to `party` and optional `container`, with `name`, `item_category`, `slot_position` (`0...capacity`), `petty`, `bulky`, `equipped`, `trashed_at`, `trashed_from_label`, and `lock_version`.

### Why Not JSON Blobs?
JSON string blobs lack database-level uniqueness constraints, foreign keys, and row-level concurrency protection. In a multiplayer VTT, concurrent edits to a shared party inventory would overwrite each other and lose items.

### Why Not `delegated_type` (Yet)?
37signals uses `delegated_type` when multiple record types share a common wrapper table *and* each delegated type has its own distinct schema columns and behavior. In this application:
- `Motorcycle`, `Car`, `Van`, `Vault`, custom storage, `Pack`, and `Installed Cyberware` share the exact same `containers` schema (`name`, `capacity`, `kind`, `position`). Creating separate tables per container type with zero unique columns would add join overhead and boilerplate without domain value.
- Similarly, splitting `SlottedItem` and `PettyItem` via `delegated_type` would require destroying and recreating delegated rows whenever an item moves between a numbered slot and a petty area.

### When to Revisit `delegated_type`
If containers or item categories later diverge into genuinely disjoint schemas or workflows (for example, vehicle fuel/hull/crew systems on transport containers), `delegated_type` becomes the idiomatic next step.

## Consequences

- Every move across the entire party (character-to-character, character-to-vehicle, vehicle-to-vault, pack-to-cyberware) is a single uniform operation on `Item` (`item.move_to!(target_container:, slot_position:, petty:)`).
- Creds are tracked as a dedicated integer column (`gold`) via `GoldHolder` on `Party` and `Character`, never consuming inventory slots.
- SQLite enforces active slot integrity directly via a partial unique index.
