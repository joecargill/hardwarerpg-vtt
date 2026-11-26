# ADR 0008: Attributes (BOD/AGL/CTL), Stamina, and Dual Protection (Armor & Buffer)

## Status

Accepted

## Context

The initial prototype used generic OSR/Cairn stat names (`STR`, `DEX`, `WIL`, `HP`) and a single `Armor` defense (`armor_kind`, `armor_value` via `Item::Armorable`). In the *Hardware RPG* ruleset:
- Characters have three attributes — **Body (BOD)**, **Agility (AGL)**, and **Control (CTL)** — each with **Base** (rolled `3d6` at creation), **Max** (Base modified by installed cyberware or other permanent effects), and **Current** values.
- **Stamina** (rolled `1d6`, replacing HP) has only **Current** and **Max** values (no `Base`) and drops to `0` when all 10 pack slots are occupied.
- Defenses consist of two independent resources, **Armor** (physical damage reduction) and **Buffer** (stress reduction), each capped at `3` and following the same `highest base + sum of bonuses` stacking rule.

We considered keeping `armor_*` columns and adding separate `buffer_*` columns on `items` versus unifying both under a shared `Protection` concept (`protection_type`, `protection_kind`, `protection_value`).

## Decision

1. **Rename Character Stat Columns and Add `*_base` for Attributes (`Character::Stats`):**
   - Rename `strength`/`dexterity`/`willpower`/`hp` (and their `*_max` columns) to `body`/`agility`/`control`/`stamina` (and `*_max`), and add `body_base`, `agility_base`, and `control_base`.
   - `Character.roll_stats` sets `*_base`, `*_max`, and current values equal to the `3d6` roll for each attribute, and sets `stamina` / `stamina_max` from `1d6`.
   - Keep `stamina` without a `stamina_base` column and compute `effective_stamina` as `0` when `inventory_full?` is true.

2. **Unify `Armor` and `Buffer` Under `Item::Protectable`:**
   - Replace `Item::Armorable` with `Item::Protectable`, renaming `armor_kind` → `protection_kind` (`"base"` / `"bonus"`) and `armor_value` → `protection_value` (`1..3`), and adding `protection_type` (`"armor"` / `"buffer"`).
   - Enforce all-or-nothing pairing across `protection_type`, `protection_kind`, and `protection_value`, and share a single `1..3` + bonus-toggle UI in the item form.

3. **Compute `Character#armor` and `Character#buffer` Independently Without N+1 Queries:**
   - Compute both via a shared `calculate_protection(type, cap)` helper (`MAX_ARMOR = 3`, `MAX_BUFFER = 3`) reading from `pack.items.loaded?` and `installed_cyberware.items.loaded?` when eager-loaded.
   - Exclude uninstalled cyberware sitting in `pack` so protection from cyberware only applies once installed.

## Consequences

- `Armor` and `Buffer` are tracked independently without duplicating item-form steppers, validations, or stacking logic.
- Adding a new protection type in the future only requires extending `Item::Protectable::PROTECTION_TYPES` without schema changes.
- Existing character and item rows migrate cleanly with `*_base = *_max` and `protection_type = "armor"`.
