# ADR 0003: Soft-Delete Trash, Partial Unique Indexes, and Atomic Slot Swapping

- **Status:** Accepted
- **Date:** 2026-12-22

## Context

In a tabletop RPG VTT, players frequently discard items (spent consumables, dropped gear, or items from a deleted shared container) and need an easy way to inspect and restore them. At the same time, inventory operations must guarantee that two active items can never occupy the same slot in a container—even when swapping occupied slots, placing 2-slot bulky items, or acting concurrently.

## Decision

We chose **database-enforced slot uniqueness, optimistic locking, transactional swapping, and in-place soft-delete Trash**:

1. **Database-enforced slot uniqueness:** `items (container_id, slot_position)` has a SQLite partial unique index (`WHERE trashed_at IS NULL AND slot_position IS NOT NULL`), preventing active slot collisions while allowing multiple petty items (`slot_position IS NULL`) and trashed items (`trashed_at IS NOT NULL`) to coexist.
2. **Optimistic locking (`lock_version`):** `items` includes Rails' built-in `lock_version` so concurrent updates fail safely with `ActiveRecord::StaleObjectError` instead of silently overwriting each other.
3. **Atomic slot swapping & 2-slot bulky planning:** Moving onto an occupied slot executes inside `ActiveRecord::Base.transaction`, temporarily clearing `slot_position` (`update_columns(slot_position: nil)`) to satisfy the partial unique index before placing each item. `Container::BulkySlotPlanner` resolves contiguous 2-slot placement for `bulky` items, shifting 1-slot items or conditions when space exists.
4. **In-place soft-delete Trash (`trashed_at` & `trashed_from_label`):** Trashing sets `trashed_at` and clears `slot_position` while preserving `container_id`, `petty`, and `bulky` as provenance (conditions delete directly instead of entering Trash; deleted shared containers move their items to Trash with `container_id: nil` and `trashed_from_label`). Trashed items remain read-only until restored/moved or permanently cleared by the GM via Empty Trash.

See [domain-model.md](../guides/domain-model.md) for current trash, restore, and bulky-slot invariants.

## Alternatives Considered

- **Separate `trashed_items` table:** Rejected because duplicating item columns/traits and copying rows back and forth adds schema drift and migration overhead.
- **Application-only uniqueness validation without a DB partial unique index:** Rejected because concurrent requests in a multiplayer VTT could still race into duplicate slot assignments.
- **Hard delete without undo/trash:** Rejected because accidental discards and deleted shared containers would permanently lose campaign gear.

## Consequences

- Data integrity is enforced at the SQLite layer as well as in Ruby validations.
- Accidental deletions and deleted shared containers are reversible without a separate archive table.
- Players can retrieve trashed items into their own character's pack or shared party storage while `Installed Cyberware` remains protected by `Container#accepts_item?`.

## Revisit Triggers

- Audit or version-history requirements beyond a single recoverable Trash bin.
- Trashed item counts growing large enough to affect query performance on `items`.
