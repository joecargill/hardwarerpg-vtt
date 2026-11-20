# Vanilla Rails Architecture Guide

This guide distills 37signals' [Vanilla Rails is plenty](https://dev.37signals.com/vanilla-rails-is-plenty/) philosophy as applied to **Hardware RPG VTT**.

---

## 1. No Separate Application / Service Layer

Do **not** create `app/services/`, `app/interactors/`, `app/commands/`, or `app/repositories/`.

- Domain models (both ActiveRecord models and POROs) **are** our application API.
- Controllers and jobs call domain models directly — either via plain CRUD for simple operations or via expressive, plain-English domain methods on models.

```ruby
# GOOD — natural domain API called directly from a thin controller
@item.move_to!(target_container: target_container, slot_position: params[:slot_position])
@item.trash!
@character.adjust_gold!(5)

# BAD — procedural service object shifting composition onto the caller
Items::MoveService.new(@item, target_container, params[:slot_position]).call
```

---

## 2. Rich Domain Models Without "Fat Models"

We want models with a rich, intuitive public interface while keeping internal implementations small and cohesive (interface-level facade vs. implementation-level SRP). Use two tactics:

### Tactic A: Concerns for Distinct Responsibilities
Group cohesive behaviors into focused concerns:
- **Cross-model shared traits** live in `app/models/concerns/` (e.g., `GoldHolder`).
- **Single-model traits** live in a namespaced directory matching the model (e.g., `app/models/item/movable.rb`, `app/models/item/trashable.rb`).

```ruby
class Item < ApplicationRecord
  include Item::Movable
  include Item::Trashable
end
```

### Tactic B: Delegate Complex Operations to Internal POROs in `app/models/`
When a single operation grows genuinely complex, keep the high-level method on the model/concern and delegate the internal work to a plain Ruby object (or `ActiveModel::Model`) inside `app/models/` — **not** `app/services/`.

```ruby
# Example: If slot reorganization or character generation becomes complex,
# keep the public API on the domain model and delegate internally:
module Container::Compacting
  def compact_slots!(excluding: nil)
    Compactor.new(self, excluding: excluding).run
  end
end

# app/models/container/compactor.rb (PORO living in app/models/)
class Container::Compactor
  def initialize(container, excluding: nil)
    # ...
  end

  def run
    # ...
  end
end
```

For multi-attribute workflows that don't map 1:1 to a single table (e.g., a future character creation wizard or party import), model the domain concept as a noun using `ActiveModel::Model` inside `app/models/` (e.g., `Character::Creation` or `Party::Import`) rather than a verb-named `*Service`.

**Rule of thumb:** Don't pre-extract a PORO when 15 lines in a concern are clearer. Extract when complexity justifies it.

---

## 3. Strictly RESTful CRUD Controllers

Avoid adding custom actions (`move`, `trash`, `restore`, `update_gold`) to existing controllers. Instead, model state transitions as nested singular or plural RESTful resources:

| Domain Action | Route | Controller Action |
| :--- | :--- | :--- |
| Move / swap item | `PATCH /items/:item_id/move` | `Items::MovesController#update` |
| Trash item | `POST /items/:item_id/trashing` | `Items::TrashingsController#create` |
| Restore item | `DELETE /items/:item_id/trashing` | `Items::TrashingsController#destroy` |
| Adjust gold | `PATCH /characters/:character_id/gold` | `Characters::GoldsController#update` |

Keep controllers thin (~15–30 lines). They find records, invoke one domain method, and respond.

---

## 4. `delegated_type` Policy

Use `delegated_type` only when subtypes share a common wrapper table **and** require distinct database columns/schemas (e.g., if `Item` later delegates to `Weapon`, `Armor`, and `Spellbook` with unique attributes). Do **not** introduce `delegated_type` when subtypes only differ by a `kind` string or integer `capacity` (see [ADR 0001](../adrs/0001-relational-inventory-and-polymorphic-containers.md)).

---

## 5. Database-Enforced Integrity

- Prefer relational tables, foreign keys, partial unique indexes, and optimistic locking (`lock_version`) over serialized JSON blobs.
- Wrap multi-row mutations (such as slot swaps or container compaction) in `ActiveRecord::Base.transaction`.
