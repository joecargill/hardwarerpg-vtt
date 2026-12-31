# Domain Model & Invariants

Quick reference for the core domain models and rules in **Hardware RPG VTT**. See [hardware-rpg-ruleset.md](hardware-rpg-ruleset.md) for ruleset mechanics.

---

## Core Models

- **`User`** (`app/models/user.rb`)
  - Rails 8 built-in authentication (`has_secure_password`, normalized lowercase `email_address`, optional `name` up to 80 chars, `password >= 8` chars, `has_many :sessions`, expiring signed password reset tokens, `demo` boolean flag).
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
  - Includes `GoldHolder` (`gold >= 0`, does not consume slots) and a `demo` boolean flag for the shared demo sandbox (`DemoSandbox`).
  - `broadcasts_refreshes` for real-time Turbo 8 morphing across party members.
  - Owns `party_memberships`, `party_invites`, `characters`, shared storage `containers` (`as: :owner`), `all_containers`, and `items`.
  - Exposes `Party.create_with_game_master`, role helpers (`member?`, `game_master?`, `player?`), `build_character_for`, `generate_invite!`, `revoke_active_invite!`, `remove_player!`, `trashed_items`, and `create_container_from_preset!`.

- **`Character`** (`app/models/character.rb`)
  - Includes `GoldHolder`, `Character::Stats` (`body`, `agility`, `control` with `*_base` validated within `3..18` (`3d6` range), independent `*_max` (`>= 1`, able to exceed `18` via cyberware/items), and current stats, plus `stamina` with `stamina_max`; rolled as `3d6` for attributes and `1d6` for Stamina via `Character.roll_stats`), and `Character::Traits` (required `age` rolled as `2d20+10`, 8 required `d10` traits: `physique`, `skin`, `hair`, `face`, `speech`, `clothing`, `virtue`, `vice` rendered as a bolded paragraph summary, period-terminated ordered custom `character_traits` (fixed `"Custom"` label + `value`), and ordered `character_bonds` via `CharacterBond` (required `name` stored as entered/stripped, optional period-terminated `description`, plus `value` and `value_max` initialized to `character.max_stat("control")` at creation and clamped to `0..value_max`; displayed as a compact clickable list on Character View opening a `.modal-dialog-auto` detail modal via `Characters::BondsController#show` with `Characters::BondValuesController#update` stepper controls)).
  - Requires a predefined `background` key (`characters.background`, `NOT NULL`, validated against `Background.keys`, normalized lowercase) backed by `Background` (`app/models/background.rb`, `Data.define` loaded from `config/backgrounds.yml` with `key`, `name`, `description`, and `starting_items` structured for future character-creation starter kits).
  - `belongs_to :party, touch: true` and optional `belongs_to :user`.
  - Automatically creates two owned containers via `after_create :create_default_containers!`:
    - `has_one :pack` (`kind: "pack"`, `capacity: 10`)
    - `has_one :installed_cyberware` (`kind: "cyberware"`, internal `capacity: 30` — never displayed or exposed to players)
  - Supports free-to-carry **petty items** (`petty: true`, `slot_position: nil`, `bulky: false`; mutually exclusive with Bulky, restricted to `gear` and `consumable`, no other tags), top-down unmovable pack-bound **Wound** and **Strain** conditions (`add_condition!` / `update_condition!` / `remove_condition!`, values `1..12`, `recovery_progress` tracking), unmovable pack-bound **Fatigue** entries (`add_fatigue!` / `remove_fatigue!` / `rest!`), unified Recovery (`Character::Recovery#short_rest!`, `nights_rest!`, `recover!`), automatic post-recovery stat improvement rolls (`Character::RecoveryImprovement`), recovered injury/strain log (`CharacterScar`, `has_many :scars`), and player adoption/unassignment (`adopt_by!`, `unassign!`).
  - Includes `Character::Deprivation`: a manual **Deprived** character status stored as `characters.deprived` (boolean, default `false`; `deprive!` / `undeprive!`), toggled via `Characters::DeprivationsController` (`resource :deprivation`, create/destroy, owner or GM). It is deliberately separate from the Wound/Strain/Fatigue `Item::Conditionable` concept (avoid the word "condition"). While deprived, `short_rest!`, `nights_rest!`, and `recover!` skip Stamina, Attribute, and Fatigue recovery (`recovery_blocked_by_deprivation?`), and increasing Stamina is blocked (`adjust_stat!("stamina", +n)` is a no-op, and `apply_stamina_max_improvement!` / `update_profile` do not raise `stamina` when `stamina_max` increases; decreasing Stamina and adjusting Attributes remain allowed); `RecoveryResult#deprived` drives UI feedback.
  - `effective_stamina` returns `0` when all 10 pack slots are full (`inventory_full?`) and restores the underlying `stamina` once a slot is freed.
  - `status_alert` (`Character::Stats#status_alert`) returns the highest-priority condition alert (`Dead` for `BOD = 0` > `Cyberpsychosis` for `CTL = 0` > `Paralyzed` for `AGL = 0` > `Encumbered` for full 10/10 inventory > `Exposed` for `Stamina = 0`).
  - `max_stat(stat)` computes dynamic attribute ceilings from `*_max` plus active `Item::Modifiable` modifiers (`set` then `delta`) and, for `control`, subtracts `installed_cyberware_ctl_cost` (the signed sum of `effective_cyberware_ctl_cost` clamped at `>= 0`, and clamped overall at `>= 0`). `can_install_cyberware?(item)` / `can_install_cyberware_items?(items)` enforce that installing cyberware does not push Max CTL below `0` (while allowing `0`-cost or offsetting negative-cost implants even at Max CTL `0`).
  - `armor` and `buffer` compute `[highest_base + sum_bonus, 3].min` independently across active equipped non-cyberware pack items (`equipped: true`) and active `installed_cyberware` items (`MAX_ARMOR = 3`, `MAX_BUFFER = 3`).
  - Supports blank or generated full-page character creation (`new_party_character_path` / `?mode=generated`) with per-field roll buttons and editable background/stats/creds/traits (without starter inventory or cyberware), owner/GM Character Edit (`edit_character_path`, `Character#update_profile`) for Identity and Attributes, separate modal editors for Traits (`Characters::TraitsController`), Bonds (`Characters::BondsController`), and optional `notes` (`<= 10,000` chars, `Characters::NotesController`) accessible from their Character View sections.

- **`Container`** (`app/models/container.rb`)
  - `belongs_to :party, touch: true` and `belongs_to :owner, polymorphic: true` (`Character` or `Party`).
  - Presets (`Container::PRESETS`): `motorcycle` (2 slots), `car` (6 slots), `van` (10 slots), `vault` (30 slots), plus custom containers (`1..100` slots).
  - `character_pack?` (`owner_type == "Character" && kind == "pack"`), `character_cyberware?` (`owner_type == "Character" && kind == "cyberware"`), `party_storage?` (`owner_type == "Party"`).
  - Only non-cyberware containers (`!character_cyberware?`, i.e. Character Packs and Shared Storage) support petty items (`supports_petty?`). Only `cyberware` items are accepted in `character_cyberware?` (`accepts_item?`). Container names are unique (case-insensitively) per `(party_id, owner_type, owner_id)`.
  - Exposes `slots`, `occupied_slot_count`, `available_slot_count`, `first_available_slot`, `last_available_slot`, `resolve_bulky_slot!`, and `add_item!`.

- **`Item`** (`app/models/item.rb`)
  - `belongs_to :party, touch: true`, `belongs_to :container, touch: true`.
  - Includes `Item::Movable`, `Item::Trashable`, `Item::Conditionable`, `Item::Fatigable`, `Item::Protectable`, `Item::Usable`, `Item::Taggable` (16 ruleset tags), `Item::Modifiable` (`BOD`/`AGL`/`CTL` `delta`/`set` modifiers and `cyberware_ctl_cost`), and `Item::Categorizable`.
  - Persisted `item_category` (`gear`, `weapon`, `protection`, `consumable`, `cyberware`, `hack`; `nil` for conditions):
    - `weapon` and `hack`: `die_sides` (`4`, `6`, `8`, `10`, `12` -> `d4`–`d12`).
    - `protection`: independent `armor_option` and/or `buffer_option` (`1..3` base or `+1..+3` bonus, stored as `armor_kind`/`armor_value` and `buffer_kind`/`buffer_value`).
    - `consumable`: `uses` / `uses_max` (`1..999`).
    - `cyberware`: optional multi-select `cyberware_subtypes` (`weapon`, `protection`, `trigger` with `trigger_die_sides` and `trigger_effect`, `advanced` for custom `cyberware_ctl_cost` and `BOD`/`AGL`/`CTL` modifiers, `cosmetic` defaulting to `0` `cyberware_ctl_cost`; non-`advanced`, non-`cosmetic` cyberware always costs `1` Max CTL).
  - Conditions (`wound` / `strain`) store `condition_kind`, `condition_value` (`1..12`, fixed at creation and immutable afterward), `condition_source` (`gunshot`/`cutting`/`crushing` for wounds, editable via `update_condition!`; `stress` for strain), and normalized `recovery_progress` (`condition_value * 7` points required), exposing `condition_tier`, `condition_injury`, `condition_effect`, and `advance_recovery!`.
  - Fatigue (`fatigue: true`) occupies 1 Pack slot with no severity, source, tags, or traits, and clears all active Fatigue entries on `Character#rest!`.
  - Uses optimistic locking (`lock_version`).

---

## Key Invariants

1. **Per-Party Roles & Unassigned GM Characters:** Every `Party` created assigns its creator as `game_master`. Only `player` members can be assigned to `Character` rows; Game Masters always create unassigned characters (`user_id: nil`), while Players create characters assigned to themselves and can adopt unassigned characters (`adopt_by!`). Only GMs can delete characters or remove player memberships (`Party#remove_player!`, which unassigns their characters).
2. **Player Access Rules & GM Full Access:** Controller queries scope records to parties the signed-in `User` belongs to. Players can only modify their own assigned characters and shared storage containers; for other characters (owned by another player or unassigned), they have read-only access except they can (a) move active items into another character's pack into the next available slot and (b) take items from Trash for their own character or shared storage. Game Masters can manage all characters in their party as if owner.
3. **Single Active Invite Per Party:** Enforced in SQLite via partial unique index on `party_invites.party_id WHERE revoked_at IS NULL`.
4. **Active Slot Uniqueness:** Enforced in SQLite via partial unique index on `(container_id, slot_position) WHERE trashed_at IS NULL AND slot_position IS NOT NULL`, plus model-level overlap validation for 2-slot bulky items.
5. **Same-Party Boundary & Cyberware Container Boundary:** Items can only move between containers in the same `Party`, only `cyberware` items can enter `Installed Cyberware`, and cyberware cannot be installed when Max CTL is `0` (in addition to the hidden internal `30`-slot ceiling).
6. **Pack-Scoped Top-Down Conditions & Fatigue:** Wounds, Strain, and Fatigue are added to `first_available_slot`, are unmovable pack-bound entries (cannot be manually moved or swapped, nor moved into petty, Trash, or other containers, though they shift automatically when adding or toggling a 2-slot bulky item requires contiguous space), and are permanently deleted on removal (never sent to Party Trash).
7. **Two-Tier Tap-to-Move:** Tap-to-move (no drag-to-move) lets players pick a specific slot within the item's current container, or select another container as a whole for automatic slot placement. Normal items cannot be moved into Petty Items via tap-to-move (toggle **Petty** in the item editor via `Item#update_details!`, and move existing petty items between containers via the item modal's Move menu `Items::MovesController#edit`).
8. **Soft-Delete Trash:** `trash!` sets `trashed_at` and clears `slot_position` while preserving `container_id`, `petty`, and `bulky` for restoration (respecting `Container#accepts_item?`). Deleting a shared container (`Container#destroy_and_trash_items!`) moves its items to Trash with `container_id: nil` and `trashed_from_label` set to the deleted container's label. Trashed items are read-only (no edit, uses changes, or individual delete) and can only be restored or moved (`Items::MovesController#edit` picker via `Item#move_destinations`). Permanent deletion happens only when the GM empties the whole trash (`Party#empty_trash!`, `Parties::TrashesController#destroy`).
9. **Protection Caps (`3` Armor / `3` Buffer):** Base protection does not stack (highest wins); bonus protection stacks additively; each resource is capped at `3` independently. Non-cyberware pack protection items must be explicitly equipped (`equipped: true`); installed cyberware is always equipped.
