# ADR 0007: Hardware RPG Characters, Stats, Conditions, and Editable Creation

- **Status:** Accepted
- **Date:** 2026-12-22

## Context

In the *Hardware RPG* ruleset:
- Characters have three attributes—**Body (BOD)**, **Agility (AGL)**, and **Control (CTL)**—each with **Base** (`3d6`), **Max** (modified by installed cyberware), and **Current** values, plus **Stamina** (`1d6`, Current/Max only, dropping to `0` when all 10 Pack slots are occupied).
- Defenses consist of two independent resources, **Armor** and **Buffer**, each capped at `3` (`highest base + sum of bonuses`), where non-cyberware pack protection items must be explicitly equipped to contribute.
- Critical thresholds trigger prioritized status alerts (`Dead`, `Cyberpsychosis`, `Paralyzed`, `Encumbered`, `Exposed`).
- **Wounds** (`1..12`, `Gunshot`/`Cutting`/`Crushing`) and **Strain** (`1..12`, `Stress`) occupy 1 Pack slot each and map to ruleset Severity/Effect tables.
- Players need to create characters either from scratch or by rolling stats, Creds, age, and traits (`Character::Traits`), and edit those profile fields later.

## Decision

We chose **domain-backed stats, dual protection, pack-slotted conditions, and direct editable character creation/editing**:

1. **Attributes, Stamina, & Prioritized Status Alerts (`Character::Stats`):** `characters` stores `body`/`agility`/`control` (`*_base`, `*_max`, current) and `stamina`/`stamina_max`. `effective_stamina` returns `0` when `inventory_full?` (`10/10` Pack slots occupied), and `max_stat("control")` subtracts `installed_cyberware_count` (clamped `>= 0`). `Character#status_alert` returns the highest-priority alert: `Dead` (`BOD = 0`) > `Cyberpsychosis` (`CTL = 0`) > `Paralyzed` (`AGL = 0`) > `Encumbered` (`10/10` Pack slots occupied) > `Exposed` (`Stamina = 0` without a full Pack).
2. **Dual Protection & Equipped State (`Item::Protectable`):** Independent `armor_*` and `buffer_*` columns (`base` or `bonus`, `1..3`) plus `equipped` on `items`. Non-cyberware pack protection contributes only when `equipped: true` (cleared if moved out of the pack or trashed); items in `Installed Cyberware` are always equipped, while carried cyberware never contributes.
3. **Pack-Slotted Wounds & Strain (`Item::Conditionable`):** Conditions occupy 1 Pack slot in top-down order (`first_available_slot`), can be moved or swapped within the character's own Pack (never into petty, Trash, or other containers), shift automatically when `Container::BulkySlotPlanner` places 2-slot bulky items, and display ruleset effects as reference text.
4. **Editable Full-Page Creation & Traits (`Character::Traits`, `character_form_controller.js`):** Characters are created blank or pre-rolled (`?mode=generated`) on a full-page form with per-field roll buttons (stats, Creds, age, and 8 `d10` traits plus bond), persisting directly to `Character` without signed draft tokens or auto-seeded starter gear, and remaining editable by the owner or GM.

See [hardware-rpg-ruleset.md](../guides/hardware-rpg-ruleset.md) and [domain-model.md](../guides/domain-model.md) for full ruleset tables and invariants.

## Alternatives Considered

- **Signed-token draft creator with auto-assigned starter gear:** Previously implemented and replaced because players wanted direct control over blank/rolled fields, post-creation profile editing, and manual equipment selection from the catalog.
- **Separate `conditions` table instead of pack-slotted items:** Rejected because Wounds and Strain physically consume Pack slots in *Hardware RPG* and interact directly with bulky-slot planning and `inventory_full?`.
- **Automating Wound/Strain mechanical penalties in code:** Rejected to keep the VTT faithful to tabletop adjudication while surfacing exact ruleset effect text.

## Consequences

- Character sheets, Party cards, and compact list views share a single source of truth for stats, defenses, status alerts, traits, and condition reference text.
- Players can organize Wounds and Strain inside their Pack, toggle equipped protection gear, and edit character profile fields without duplicating validation or stacking logic.

## Revisit Triggers

- Ruleset Backgrounds or automated starter-kit selection returning to character creation.
- Ruleset changes requiring automated mechanical penalties from Wounds/Strain or temporary attribute modifiers.
