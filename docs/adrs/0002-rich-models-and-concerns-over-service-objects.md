# ADR 0002: Rich Models, Concerns, and CRUD Controllers Over Service Objects

## Status

Accepted

## Context

Many Rails codebases introduce a separate `app/services/` layer (`MoveItemService`, `TrashItemService`, `AdjustGoldService`) that extracts domain behavior out of ActiveRecord models into procedural command objects, leaving models as anemic data containers.

In contrast, 37signals (Basecamp, HEY, Campfire, Fizzy) structures Rails applications around **Rich Domain Models**, **Focused Concerns**, and **Strictly RESTful CRUD Controllers**.

## Decision

We adopt the 37signals / Rails Omakase style:

1. **No `app/services/` directory.** Domain operations live directly on the models that own the state:
   - `item.move_to!(target_container:, slot_position:, petty:)` (in `Item::Movable`)
   - `item.trash!` and `item.restore!` (in `Item::Trashable`)
   - `container.add_item!(name:, slot_position:, petty:)` (in `Container`)
   - `holder.adjust_gold!(delta)` and `holder.set_gold!(amount)` (in `GoldHolder`)
2. **Concerns organize cohesive behavior** without bloating the top-level model files. Shared cross-model behavior lives in `app/models/concerns/` (e.g., `GoldHolder`), while single-model traits live in namespaced folders (e.g., `app/models/item/movable.rb`, `app/models/item/trashable.rb`).
3. **Controllers map every action to standard RESTful CRUD** rather than adding custom controller verbs:
   - Moving an item: `PATCH /items/:item_id/move` (`Items::MovesController#update`)
   - Trashing an item: `POST /items/:item_id/trashing` (`Items::TrashingsController#create`)
   - Restoring an item: `DELETE /items/:item_id/trashing` (`Items::TrashingsController#destroy`)
   - Updating gold: `PATCH /characters/:character_id/gold` (`Characters::GoldsController#update`) and `PATCH /parties/:party_id/gold` (`Parties::GoldsController#update`)

## Consequences

- Models read like a natural domain language (`@item.trash!`, `@item.move_to!(...)`, `@character.adjust_gold!(5)`).
- Controllers remain tiny (15–30 lines) and uniform across the application.
- Unit tests test real domain behavior directly on models without mocking service layers.
