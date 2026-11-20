# ADR 0003: Soft-Delete Trash, Partial Unique Indexes, and Atomic Slot Swapping

## Status

Accepted

## Context

In a tabletop RPG VTT, players frequently discard items (e.g., consuming rations, dropping a spent torch, or accidentally removing gear) and need an easy way to restore them. At the same time, drag-and-drop inventory management must guarantee that two active items can never occupy the same slot in a container—even when players swap two occupied slots or act concurrently.

## Decision

1. **Database-Enforced Slot Uniqueness via Partial Unique Index:**
   We added a SQLite partial unique index on `items (container_id, slot_position)` scoped with:
   ```sql
   WHERE trashed_at IS NULL AND slot_position IS NOT NULL
   ```
   This guarantees that active slotted items cannot collide, while allowing multiple petty items (`slot_position IS NULL`) and multiple trashed items (`trashed_at IS NOT NULL`) to coexist freely on the same container.

2. **Optimistic Locking (`lock_version`):**
   `items` includes Rails' built-in `lock_version` column so concurrent updates to the same item fail safely with `ActiveRecord::StaleObjectError` instead of silently overwriting each other.

3. **Atomic Slot Swapping:**
   When an active item is dragged onto an occupied slot, `Item::Movable#swap_with!` executes inside an `ActiveRecord::Base.transaction`:
   - Temporarily clears the moving item's `slot_position` (`update_columns(slot_position: nil)`) to satisfy the unique index.
   - Moves the existing occupant into the moving item's former `(container, slot_position, petty)` spot.
   - Places the moving item into the target `(container, slot_position)`.

4. **In-Place Soft-Delete Trash (`trashed_at`):**
   - `item.trash!` sets `trashed_at = Time.current` and `slot_position = nil`, while preserving `container_id` and `petty` as provenance.
   - `item.restore!` returns the item to its original container (in its petty area if petty, or the first available slot if slotted), automatically falling back to any open slot in the party if the original container is now full.
   - Players can also drag an item directly out of Trash onto any specific empty slot (or into Trash from any slot).

## Consequences

- Data integrity is guaranteed at the database layer, not just in Ruby validations.
- Accidental deletions are immediately reversible with one click or a drag-and-drop gesture.
- Party Trash has a clear provenance label ("from Bram's Pack") without needing a separate `trashed_items` table.
