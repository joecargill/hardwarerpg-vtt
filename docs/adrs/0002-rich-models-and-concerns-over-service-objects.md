# ADR 0002: Rich Models, Concerns, and CRUD Controllers Over Service Objects

## Status

Accepted

## Context

Many Rails codebases introduce a separate `app/services/` layer (`MoveItemService`, `TrashItemService`, `AdjustGoldService`) that extracts domain behavior out of ActiveRecord models into procedural command objects, leaving models as anemic data containers.

In contrast, 37signals structures Rails applications around **Rich Domain Models**, **Focused Concerns**, and **Strictly RESTful CRUD Controllers**.

## Decision

We adopt the 37signals / Rails Omakase style:

1. **No `app/services/` directory.** Domain operations live directly on the models and POROs that own the state:
   - `item.move_to!(target_container:, slot_position:, petty:)` (`Item::Movable`)
   - `item.trash!` and `item.restore!(for_user:)` (`Item::Trashable`)
   - `item.set_equipped!(value)` (`Item::Protectable`)
   - `container.add_item!(...)`, `container.add_catalog_item!(...)`, `container.destroy_and_trash_items!`, and `Container::BulkySlotPlanner`
   - `holder.adjust_gold!(delta)` and `holder.set_gold!(amount)` (`GoldHolder`)
   - `character.adopt_by!(user)`, `character.unassign!`, `character.adjust_stat!(stat, delta)` (`Character::Stats`), and `Character::Draft`
   - `party.remove_player!(membership)` and `party.empty_trash!`
2. **Concerns and namespaced POROs organize cohesive behavior** without bloating top-level model files. Shared cross-model behavior lives in `app/models/concerns/` (e.g., `GoldHolder`), while single-model traits live in namespaced folders (e.g., `app/models/item/movable.rb`, `app/models/item/protectable.rb`, `app/models/character/stats.rb`, `app/models/character/draft.rb`, `app/models/container/bulky_slot_planner.rb`).
3. **Controllers map every state transition to standard RESTful CRUD** rather than adding custom controller verbs:
   - Moving an item: `GET/PATCH /items/:item_id/move` (`Items::MovesController`)
   - Equipping/unequipping protection: `PATCH /items/:item_id/equipping` (`Items::EquippingsController#update`)
   - Trashing/restoring an item: `POST/DELETE /items/:item_id/trashing` (`Items::TrashingsController`)
   - Installing/uninstalling cyberware: `Characters::CyberwareInstallationsController`, `Items::UninstallsController`
   - Adjusting consumable uses: `PATCH /items/:item_id/uses` (`Items::UsesController#update`)
   - Managing conditions, stats, Creds, party trash, and party memberships: `Characters::ConditionsController`, `Characters::StatsController`, `Characters::GoldsController`, `Parties::GoldsController`, `Parties::TrashesController`, `Parties::ManagementsController`, `Parties::MembershipsController`

## Consequences

- Models read like a natural domain language (`@item.trash!`, `@item.move_to!(...)`, `@character.adjust_gold!(5)`).
- Controllers remain thin and uniform across the application.
- Unit tests exercise real domain behavior directly on models without mocking service layers.
