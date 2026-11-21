# Domain Model & Invariants

Quick reference for the core domain models and rules in **Hardware RPG VTT**.

---

## Core Models

- **`User`** (`app/models/user.rb`)
  - Rails 8 built-in authentication (`has_secure_password`, normalized lowercase `email_address`, optional `name` up to 80 chars, `password >= 8` chars, `has_many :sessions`, expiring signed password reset tokens).
  - Exposes `display_name` (returns `name` when set, falling back to `email_address`) and touches joined parties on name change so Turbo 8 refreshes open party views.
  - Connected to parties through `party_memberships` and owns `characters` (`dependent: :nullify`).
  - Exposes `player_characters` (characters assigned to this user in parties where they hold the `player` role) plus `accessible_characters`, `accessible_containers`, and `accessible_items` scoped to joined parties.

- **`PartyMembership`** (`app/models/party_membership.rb`)
  - Join model linking `User` and `Party` with `role` (`"game_master"` or `"player"`).
  - Uniqueness constraint on `[party_id, user_id]` ensures one role per user per party while allowing different roles across different parties.

- **`PartyInvite`** (`app/models/party_invite.rb`)
  - `belongs_to :party, touch: true` and `belongs_to :created_by, class_name: "User"`.
  - Uses `has_secure_token :token` and soft revocation via `revoked_at`.
  - `accept!(user)` adds non-members as `player` (or leaves an existing member's role untouched).

- **`Party`** (`app/models/party.rb`)
  - Includes `GoldHolder` (`gold >= 0`, does not consume slots).
  - `broadcasts_refreshes` for real-time Turbo 8 morphing across party members.
  - Owns `party_memberships`, `party_invites`, `characters`, shared storage `containers` (`as: :owner`), `all_containers`, and `items`.
  - Exposes `Party.create_with_game_master`, role helpers (`member?`, `game_master?`, `player?`), `build_character_for`, `generate_invite!`, `revoke_active_invite!`, `trashed_items`, and `create_container_from_preset!`.

- **`Character`** (`app/models/character.rb`)
  - Includes `GoldHolder` and `Character::Stats` (`strength`, `dexterity`, `willpower`, `hp`, each with `*_max`; rolled as `3d6` for attributes and `1d6` for HP via `Character.roll_stats`).
  - `belongs_to :party, touch: true` and optional `belongs_to :user`.
  - `has_one :pack, as: :owner, class_name: "Container"` — automatically created with `capacity: 10` (`kind: "pack"`) via `after_create :create_default_pack!`.
  - Supports free-to-carry **petty items** (`petty: true`, `slot_position: nil`, `bulky: false`), slot-occupying **Wound** and **Strain** conditions (`add_condition!` / `update_condition!` / `remove_condition!`, values `1..12`), and player adoption/unassignment (`adopt_by!`, `unassign!`).
  - `effective_hp` returns `0` when all 10 pack slots are full (`inventory_full?`) and restores the underlying `hp` once a slot is freed.
  - `armor` computes `[highest_base_armor + sum_bonus_armor, 3].min` across active items in the character's pack (`Character::Stats::MAX_ARMOR = 3`).

- **`Container`** (`app/models/container.rb`)
  - `belongs_to :party, touch: true` and `belongs_to :owner, polymorphic: true` (`Character` or `Party`).
  - Presets (`Container::PRESETS`): `wagon` (6 slots), `mule` (4 slots), `vault` (30 slots), plus custom containers (`1..100` slots).
  - Only `character_pack?` containers support petty items (`supports_petty?`).
  - Exposes `slots` (array of `Container::Slot` structs with `position`, `span`, `item`), `occupied_slot_count`, `available_slot_count`, `resolve_bulky_slot!`, `compact_slots!`, and `add_item!`.

- **`Item`** (`app/models/item.rb`)
  - `belongs_to :party, touch: true`, `belongs_to :container, touch: true`.
  - Includes `Item::Movable` (`move_to!`), `Item::Trashable` (`trash!`, `restore!`), `Item::Armorable` (`armor_option`, `1..3` base or `+1..+3` bonus), `Item::Usable` (`uses`, `uses_max`, `adjust_uses!`), and `Item::Taggable` (`item_tags`, fixed ruleset tags `autofire`, `precise`, `slow`, `blast`).
  - Mutually exclusive `item_category` (`gear`, `weapon`, `armor`, `consumable`): optional `die_sides` (`4`, `6`, `8`, `10`, `12` -> `d4`–`d12`) for weapons, `armor_option` for armor, and `uses`/`uses_max` for consumables; plus optional `description` (up to 1000 chars, shown in the Item Details modal rather than inventory grid cards).
  - Uses optimistic locking (`lock_version`).
  - Slot sizing (`slot_size`):
    - Petty: `0` slots (`petty: true, slot_position: nil, bulky: false`; tags disallowed, stripped automatically when moved to petty)
    - Standard: `1` slot (`slot_position: N`)
    - Bulky: `2` consecutive slots (`bulky: true`, occupies `[N, N + 1]`)

---

## Key Invariants

1. **Per-Party Roles & Unassigned GM Characters:** Every `Party` created assigns its creator as `game_master`. Only `player` members can be assigned to `Character` rows; Game Masters always create unassigned characters (`user_id: nil`), while Players create characters assigned to themselves and can adopt unassigned characters (`adopt_by!`).
2. **Collaborative Intra-Party Access:** Controller queries scope records strictly to parties the signed-in `User` belongs to, but impose no ownership locks on interacting with other characters within the same party.
3. **Single Active Invite Per Party:** Enforced in SQLite via partial unique index on `party_invites.party_id WHERE revoked_at IS NULL`.
4. **Active Slot Uniqueness:** Enforced in SQLite via partial unique index on `(container_id, slot_position) WHERE trashed_at IS NULL AND slot_position IS NOT NULL`, plus model-level overlap validation for 2-slot bulky items.
5. **Same-Party Boundary:** Items can only move between containers belonging to the same `Party`.
6. **Bulky Last-Slot Shift & Auto-Reorganization (`Container::BulkySlotPlanner`):** Placing or toggling a bulky item in the last slot shifts up to `capacity - 2`, and `Container#resolve_bulky_slot!` delegates to `Container::BulkySlotPlanner` for minimum-displacement reorganization.
7. **Soft-Delete Trash:** `trash!` sets `trashed_at` and clears `slot_position` while preserving `container_id`, `petty`, and `bulky` for restoration.
8. **Gold:** Stored as non-negative integers on `Party` and `Character`; never occupies inventory slots.
9. **Character Armor Cap (`3`):** Active pack items with base Armor (`1`–`3`) do not stack (highest wins), active pack items with bonus Armor (`+1`–`+3`) stack additively with base Armor, and total Armor is capped at `3`. Trashed items and items in party containers do not contribute.
10. **Mutually Exclusive Categories, Usage Tracking & Fixed Tags:** An item can only be one of Weapon (`die_sides`), Armor (`armor_option`), or Consumable (`uses`/`uses_max`), or plain Gear. Consumables clamp `uses` within `0..uses_max` and remain in their slot at `0` until explicitly moved or trashed. `ItemTag` accepts only fixed ruleset tags (`autofire`, `precise`, `slow`, `blast`) and is disallowed on petty items and conditions (`wound`/`strain`). Conditions also reject armor, die, uses, description, and tags.
