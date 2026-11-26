# ADR 0010: Immovable Bottom-Filling Wounds and Strain with Ruleset Effects

## Status

Accepted

## Context

Previously, `Wound` and `Strain` conditions behaved like movable 1-slot items that filled packs from slot 1 downward (`first_available_slot`), stored only a `1..12` integer, and had no source or effect text. Under *Hardware RPG* rules (`../hardwarerpg/playtest/wounds-and-strain.md`), Wounds and Strain:
- Have a severity (`1..12`) and a source (`Gunshot`, `Cutting`, or `Crushing` for Wounds; `Stress` for Strain) that determine a severity tier, injury label, and effect text.
- Should sit at the bottom of a character's pack rather than crowding top equipment slots, and should not be manually dragged or swapped by players — shifting only when a 2-slot bulky item requires contiguous space.

## Decision

1. **Extract `Item::Conditionable` with Ruleset Lookup Tables:**
   - Add `condition_source` (`string`) on `items` with `CONDITION_VALUE_RANGE` `1..12`.
   - Define `WOUND_TABLE` and `STRAIN_TABLE` in `Item::Conditionable` (omitting recovery and 1d8 wound location per scope) and expose `condition_tier`, `condition_injury`, and `condition_effect` on `Item`, plus `Item.condition_table_payload` so the New Condition modal renders live previews without duplicating ruleset text in JavaScript.
   - Display effects as reference text only without automating mechanical penalties in the app.

2. **Bottom-Up Slot Placement (`Container#last_available_slot`):**
   - `Container#add_condition!` places new Wounds and Strain into `last_available_slot(size: 1)` (filling from slot 10 upward).

3. **Immovable Manually, Auto-Shiftable for Bulky Items:**
   - Reject all manual `Item#move_to!` and `swap_with!` operations involving conditions in `Item::Movable`.
   - Mark condition cards and slots with `data-item-immovable="true"` and `data-immovable-slot="true"` in `app/views/containers/_slot.html.erb` and `inventory_move_controller.js` so tapping selects only the View (Eye) button without starting a drag/move, while swipe-to-delete remains active.
   - Keep `Container::BulkySlotPlanner` able to shift conditions upward via `update_all` when a bulky item needs 2 contiguous slots and space exists.

## Consequences

- Wounds and Strain remain cleanly separated at the bottom of the pack and cannot be accidentally dragged into party storage or swapped with gear.
- Ruleset effect text has a single source of truth in `Item::Conditionable`.
- Bulky item placement still succeeds cleanly even when conditions occupy slots 9–10, as long as at least 2 total slots are free.
