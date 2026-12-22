# ADR 0001: Relational Inventory & Polymorphic Containers

- **Status:** Accepted
- **Date:** 2026-12-22

## Context

Characters carry items in a fixed 10-slot Pack (plus free-to-carry petty items) and install cyberware in a dedicated `Installed Cyberware` container, while a Party can own multiple shared storage containers of varying capacities (`Motorcycle`, `Car`, `Van`, `Vault`, or custom `1..100` slots). Players need to move items seamlessly within a container, between characters, and between characters and party containers in a multiplayer VTT environment.

## Decision

We chose **normalized relational tables with polymorphic ownership on `Container`**:

- `Party` owns `characters`, shared storage `containers` (`as: :owner`), and Creds (`gold`) via `GoldHolder`.
- `Character` belongs to `party` (and optionally `user`), automatically creates two owned containers (`pack` with `kind: "pack"`, capacity `10`; `installed_cyberware` with `kind: "cyberware"`, capacity `20`), and tracks Creds (`gold`) via `GoldHolder`.
- `Container` belongs to `party` and polymorphic `owner` (`Character` or `Party`), storing `name`, `capacity`, `kind`, and `position`.
- `Item` belongs to `party` and optional `container`, storing slot placement, item category/traits, equipped/trashed state, and `lock_version`.

See [domain-model.md](../guides/domain-model.md) and [vanilla-rails-architecture.md](../guides/vanilla-rails-architecture.md) for current schema details and invariants.

## Alternatives Considered

- **Serialized JSON blobs on `characters` and `parties`:** Rejected because JSON blobs lack database-level uniqueness constraints, foreign keys, and row-level concurrency protection; concurrent edits to shared party inventory would overwrite each other.
- **Rails `delegated_type` for container or item subtypes:** Rejected for now because `Motorcycle`, `Car`, `Van`, `Vault`, custom storage, `Pack`, and `Installed Cyberware` share the exact same `containers` schema, and splitting `SlottedItem` / `PettyItem` would require destroying and recreating delegated rows whenever an item moves between a numbered slot and a petty area.

## Consequences

- Every move across the party (character-to-character, character-to-vehicle, vehicle-to-vault, pack-to-cyberware) is a single uniform operation on `Item`.
- Creds are tracked as a dedicated integer column (`gold`) via `GoldHolder` on `Party` and `Character`, never consuming inventory slots.
- SQLite enforces active slot integrity directly via a partial unique index.

## Revisit Triggers

- Containers or item categories later diverge into genuinely disjoint schemas or workflows (for example, vehicle fuel/hull/crew systems on transport containers), making `delegated_type` the idiomatic next step.
