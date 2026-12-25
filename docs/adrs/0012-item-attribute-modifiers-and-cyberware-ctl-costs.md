# ADR 0012: Item Attribute Modifiers and Cyberware Max CTL Costs

- **Status:** Accepted
- **Date:** 2026-12-25

## Context

Previously, `Character::Stats#max_stat("control")` deducted `1` Max CTL per active item in `Installed Cyberware`, and items had no structured way to modify `BOD`, `AGL`, or `CTL`. Ruleset items such as **Full Body Conversion** (`Max BOD 19`, `5 Max CTL`) and **Chrome Compressor** (`-3` Max CTL offset across itself and up to 3 other installed cyberware without raising Max CTL above Base CTL) existed only as description text.

## Decision

We chose to store per-attribute modifier pairs (`body_modifier_kind` / `body_modifier_value`, `agility_modifier_kind` / `agility_modifier_value`, `control_modifier_kind` / `control_modifier_value` supporting `delta` and `set` modes) and a signed integer `cyberware_ctl_cost` (default `1` for cyberware, `nil` for non-cyberware) directly on `items` via `Item::Modifiable` (see [domain-model.md](../guides/domain-model.md) and [hardware-rpg-ruleset.md](../guides/hardware-rpg-ruleset.md)).

Key invariants:
- `Character::Stats#max_stat` applies active `set` modifiers first (`max(stored_max, set_values...)`), adds `delta` modifiers, and for `control` subtracts `installed_cyberware_ctl_cost` (the signed sum of `effective_cyberware_ctl_cost` clamped at `>= 0` so negative offsets never raise Max CTL above its pre-cyberware ceiling).
- Cyberware modifiers and `cyberware_ctl_cost` apply only while active in `Installed Cyberware`. Non-cyberware items do not support attribute modifiers, and cyberware without the `advanced` subtype always costs `1` Max CTL and clears attribute modifiers.
- `Utility` was removed as a cyberware subtype so all cyberware subtypes (`Weapon`, `Protection`, `Trigger`, `Advanced`) are optional and freely toggleable.
- `can_install_cyberware_items?` permits installing 0-cost or net-negative-cost cyberware even when `max_stat("control")` is already `0`, and `Character#install_cyberware!` sorts batch installs by `effective_cyberware_ctl_cost` ascending so offsetting implants are installed before high-cost implants.

## Alternatives Considered

- **Separate `item_attribute_modifiers` join table:** Rejected because there are only three fixed attributes (`body`, `agility`, `control`) and flat columns avoid extra joins and N+1 queries during party/character rendering.
- **Hardcoding special catalog keys (`chrome-compressor`, `full-body-conversion`) in Ruby:** Rejected because custom/homebrew items created in the UI could not use the same mechanics.

## Consequences

- Supports both catalog ruleset items and custom/homebrew items with arbitrary `BOD`/`AGL`/`CTL` modifiers and cyberware Max CTL costs.
- Provides the foundation for 0-cost cosmetic cyberware without special-casing item names.

## Revisit Triggers

- If items later need conditional or temporary modifiers (e.g., per-turn triggers or consumable durations), or if the number of modifiable character stats grows significantly beyond `BOD`/`AGL`/`CTL`.
