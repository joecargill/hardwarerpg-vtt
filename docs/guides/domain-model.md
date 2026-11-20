# Domain Model & Invariants

Quick reference for the core domain models and rules in **Hardware RPG VTT**.

---

## Core Models

- **`Party`** (`app/models/party.rb`)
  - Includes `GoldHolder` (`gold >= 0`, does not consume slots).
  - `broadcasts_refreshes` for real-time Turbo 8 morphing across players.
  - Owns `characters`, shared storage `containers` (`as: :owner`), `all_containers`, and `items`.
  - Exposes `trashed_items` and `create_container_from_preset!(kind)`.

- **`Character`** (`app/models/character.rb`)
  - Includes `GoldHolder` and `Character::Stats` (`strength`, `dexterity`, `willpower`, `hp`, each with `*_max`; rolled as `3d6` for attributes and `1d6` for HP via `Character.roll_stats`).
  - `belongs_to :party, touch: true`.
  - `has_one :pack, as: :owner, class_name: "Container"` — automatically created with `capacity: 10` (`kind: "pack"`) via `after_create :create_default_pack!`.
  - Supports free-to-carry **petty items** (`petty: true`, `slot_position: nil`, `bulky: false`) and non-editable **Fatigue** (`add_fatigue!` / `remove_fatigue!`).
  - `effective_hp` returns `0` when all 10 pack slots are full (`inventory_full?`) and restores the underlying `hp` once a slot is freed.

- **`Container`** (`app/models/container.rb`)
  - `belongs_to :party, touch: true` and `belongs_to :owner, polymorphic: true` (`Character` or `Party`).
  - Presets (`Container::PRESETS`): `wagon` (6 slots), `mule` (4 slots), `vault` (30 slots), plus custom containers (`1..100` slots).
  - Only `character_pack?` containers support petty items (`supports_petty?`).
  - Exposes `slots` (array of `Container::Slot` structs with `position`, `span`, `item`), `occupied_slot_count`, `available_slot_count`, `resolve_bulky_slot!`, `compact_slots!`, and `add_item!`.

- **`Item`** (`app/models/item.rb`)
  - `belongs_to :party, touch: true`, `belongs_to :container, touch: true`.
  - Includes `Item::Movable` (`move_to!`) and `Item::Trashable` (`trash!`, `restore!`).
  - Uses optimistic locking (`lock_version`).
  - Slot sizing (`slot_size`):
    - Petty: `0` slots (`petty: true, slot_position: nil, bulky: false`)
    - Standard: `1` slot (`slot_position: N`)
    - Bulky: `2` consecutive slots (`bulky: true`, occupies `[N, N + 1]`)

---

## Key Invariants

1. **Active Slot Uniqueness:** Enforced in SQLite via partial unique index on `(container_id, slot_position) WHERE trashed_at IS NULL AND slot_position IS NOT NULL`, plus model-level overlap validation for 2-slot bulky items.
2. **Same-Party Boundary:** Items can only move between containers belonging to the same `Party`.
3. **Bulky Last-Slot Shift:** Placing or toggling a bulky item in the last slot (`capacity - 1`) automatically shifts it up to `capacity - 2` if free.
4. **Bulky Auto-Reorganization (`Container::BulkySlotPlanner`):** When placing or toggling a bulky item, `Container#resolve_bulky_slot!` delegates to the internal PORO `Container::BulkySlotPlanner`, which uses order-preserving minimum-displacement planning to place the bulky item at (or as close as possible to) the target slot while keeping existing items as close to their original slots as possible.
5. **Soft-Delete Trash:** `trash!` sets `trashed_at` and clears `slot_position` while preserving `container_id`, `petty`, and `bulky` for restoration. `restore!` returns the item to its original container or falls back to the first party container with enough space.
6. **Gold:** Stored as non-negative integers on `Party` and `Character`; never occupies inventory slots.
