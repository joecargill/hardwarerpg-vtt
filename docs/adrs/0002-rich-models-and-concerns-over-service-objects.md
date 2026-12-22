# ADR 0002: Rich Models, Concerns, and CRUD Controllers Over Service Objects

- **Status:** Accepted
- **Date:** 2026-12-22

## Context

Many Rails codebases introduce a separate `app/services/` layer (`MoveItemService`, `TrashItemService`, `AdjustGoldService`) that extracts domain behavior out of ActiveRecord models into procedural command objects, leaving models as anemic data containers. In contrast, 37signals structures Rails applications around **Rich Domain Models**, **Focused Concerns**, and **Strictly RESTful CRUD Controllers**.

## Decision

We chose the **37signals / Rails Omakase style** with **no `app/services/` directory**:

1. **Domain behavior lives directly on models and internal POROs** that own the state (such as `Item#move_to!`, `Item#trash!`, `Character#adjust_stat!`, `GoldHolder#adjust_gold!`, and `Container::BulkySlotPlanner`).
2. **Concerns and namespaced POROs organize cohesive behavior** without bloating top-level model files: cross-model traits live in `app/models/concerns/` (e.g., `GoldHolder`), while single-model traits live in namespaced folders (e.g., `app/models/item/movable.rb`, `app/models/character/stats.rb`, `app/models/character/traits.rb`, `app/models/container/bulky_slot_planner.rb`).
3. **Controllers map every state transition to standard RESTful CRUD** via thin nested singular/plural resource controllers (e.g., `Items::MovesController`, `Items::TrashingsController`, `Characters::StatsController`) rather than custom verbs on monolithic controllers.

See [vanilla-rails-architecture.md](../guides/vanilla-rails-architecture.md) for conventions, examples, and code-comment rules.

## Alternatives Considered

- **Separate `app/services/` or interactor layer:** Rejected because it duplicates composition at call sites and turns ActiveRecord models into passive property bags.
- **Fat monolithic model files without concerns:** Rejected because `Item`, `Character`, and `Container` span distinct responsibilities (movement, trash, protection, stats, traits) that read much more clearly in focused concerns.
- **Custom non-RESTful controller actions (`POST /items/:id/move`):** Rejected in favor of uniform RESTful resource routing.

## Consequences

- Models read like natural domain language (`@item.trash!`, `@item.move_to!(...)`, `@character.adjust_gold!(5)`).
- Controllers remain thin and uniform across the application.
- Unit tests exercise real domain behavior directly on models without mocking service layers.

## Revisit Triggers

- Multi-system orchestration spanning external APIs/webhooks that genuinely does not belong to any single domain model.
- Team size or modular boundaries growing to a point where formal application-layer contracts are needed.
