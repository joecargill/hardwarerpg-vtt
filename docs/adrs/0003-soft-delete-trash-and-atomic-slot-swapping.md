# ADR 0003: Soft-Delete Trash, Partial Unique Indexes, and Atomic Slot Swapping

## Status

Accepted

## Context

In a tabletop RPG VTT, players frequently discard items (e.g., spent consumables, dropped gear, or items from a deleted shared container) and need an easy way to inspect and restore them. At the same time, inventory operations must guarantee that two active items can never occupy the same slot in a container—even when swapping occupied slots, placing 2-slot bulky items, or acting concurrently.

## Decision

1. **Database-Enforced Slot Uniqueness via Partial Unique Index:**
   `items (container_id, slot_position)` has a SQLite partial unique index scoped with:
   ```sql
   WHERE trashed_at IS NULL AND slot_position IS NOT NULL
   ```
   This guarantees active slotted items cannot collide, while allowing multiple petty items (`slot_position IS NULL`) and multiple trashed items (`trashed_at IS NOT NULL`) to coexist freely.

2. **Optimistic Locking (`lock_version`):**
   `items` includes Rails' built-in `lock_version` column so concurrent updates to the same item fail safely with `ActiveRecord::StaleObjectError` instead of silently overwriting each other.

3. **Atomic Slot Swapping & 2-Slot Bulky Planning:**
   - When an active item moves onto an occupied slot, `Item::Movable#swap_with!` executes inside an `ActiveRecord::Base.transaction`, temporarily clearing `slot_position` (`update_columns(slot_position: nil)`) to satisfy the partial unique index before placing each item into its target spot.
   - `Container::BulkySlotPlanner` resolves contiguous 2-slot placement for `bulky` items, automatically shifting existing 1-slot items or conditions when space exists.

4. **In-Place Soft-Delete Trash (`trashed_at` & `trashed_from_label`):**
   - `item.trash!` sets `trashed_at = Time.current` and `slot_position = nil` while preserving `container_id`, `petty`, and `bulky` as provenance (conditions are destroyed directly instead of trashed).
   - `Container#destroy_and_trash_items!` moves items from a deleted shared container into Party Trash with `container_id: nil` and `trashed_from_label` set to the deleted container's label.
   - Trashed items are read-only in the Trash modal (`Parties::TrashesController#show`): they cannot be edited, have uses adjusted, or be individually deleted. Players and GMs can either **Restore** (`Item#restore!(for_user:)`, falling back to another open container that `accepts_item?`) or **Move** (`Items::MovesController#edit`) them into an eligible destination (`Item#move_destinations(for_user:)`).
   - Permanent deletion happens only when the Game Master empties the whole Party Trash (`Party#empty_trash!`, `DELETE /parties/:party_id/trash`).

## Consequences

- Data integrity is enforced at the SQLite layer as well as in Ruby validations.
- Accidental deletions and deleted shared containers are reversible without a separate `trashed_items` table.
- Players can retrieve trashed items into their own character's pack or shared party storage while `Installed Cyberware` stays protected by `Container#accepts_item?`.
