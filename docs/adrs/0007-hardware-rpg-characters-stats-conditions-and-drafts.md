# ADR 0007: Hardware RPG Characters, Stats, Conditions, and Character Drafts

## Status

Accepted

## Context

In the *Hardware RPG* ruleset:
- Characters have three attributes — **Body (BOD)**, **Agility (AGL)**, and **Control (CTL)** — each with **Base** (`3d6`), **Max** (modified by installed cyberware), and **Current** values, plus **Stamina** (`1d6`, Current/Max only, dropping to `0` when all 10 pack slots are occupied).
- Defenses consist of two independent resources, **Armor** and **Buffer**, each capped at `3` (`highest base + sum of bonuses`), where non-cyberware pack protection items must be explicitly equipped to contribute.
- Critical attribute/stamina thresholds (`Stamina = 0`, `AGL = 0`, `CTL = 0`, `BOD = 0`) trigger prioritized status alerts (`Encumbered`, `Paralyzed`, `Cyberpsychosis`, `Dead`).
- **Wounds** (`1..12`, `Gunshot`/`Cutting`/`Crushing`) and **Strain** (`1..12`, `Stress`) occupy 1 Pack slot each and map to ruleset Severity/Effect tables.

## Decision

1. **Attributes, Stamina, & Status Alerts (`Character::Stats`):**
   - `characters` stores `body`/`agility`/`control` (with `*_base` and `*_max`) and `stamina`/`stamina_max`. `Character.roll_stats` rolls `3d6` per attribute and `1d6` for Stamina.
   - `effective_stamina` returns `0` when `inventory_full?` is true (`10/10` pack slots); `max_stat("control")` subtracts `installed_cyberware_count` (clamped `>= 0`).
   - `Character#status_alert` returns the highest-priority alert (`Dead` for `BOD = 0` > `Cyberpsychosis` for `CTL = 0` > `Paralyzed` for `AGL = 0` > `Encumbered` for `Stamina = 0`), displayed in both Character and Party headers (`characters/_status_alert.html.erb`).

2. **Dual Protection & Equipped State (`Item::Protectable`):**
   - Store independent `armor_kind`/`armor_value` (`"base"` / `"bonus"`, `1..3`), `buffer_kind`/`buffer_value` (`"base"` / `"bonus"`, `1..3`), and `equipped` (`boolean, default: false, null: false`) on `items`.
   - Non-cyberware protection items in a character's `Pack` contribute to `Character#armor` / `Character#buffer` only when `equipped: true` (toggled via `Items::EquippingsController#update` and cleared automatically if moved out of the pack or trashed).
   - Installed cyberware in `Installed Cyberware` is always equipped (`always_equipped?`, normalized to `equipped = true`), while cyberware carried in a pack or party storage never contributes.

3. **Top-Down, Pack-Movable Wounds & Strain (`Item::Conditionable`):**
   - `Item::Conditionable` defines `WOUND_TABLE` and `STRAIN_TABLE` (severity `1..12` + `condition_source`), exposing `condition_tier`, `condition_injury`, `condition_effect`, and `Item.condition_table_payload` as reference text.
   - `Container#add_condition!` places new conditions into `first_available_slot(size: 1)` (slot 1 onward) via the combined `Add Condition` modal (`Characters::ConditionsController#new`).
   - Players and GMs can move or swap Wounds and Strain within their character's own Pack (disallowed into petty, Trash, or other containers), and `BulkySlotPlanner` shifts them automatically when placing 2-slot bulky items.

4. **Signed-Token Character Creator (`Character::Draft`):**
   - `Character::Draft` (`ActiveModel::Model`) rolls starting stats, Creds (`3d6 * 20`), installed cyberware, and starter pack/petty items from `CatalogItem`, serializes the preview into a signed `draft_token`, and persists the confirmed character with pack protection items marked `equipped: true`.

## Consequences

- Character sheets, Party cards, and compact list views share a single source of truth for stats, defenses, status alerts, and ruleset condition effects.
- Players can organize Wounds and Strain inside their Pack and toggle equipped protection gear without duplicating stacking or validation logic.
