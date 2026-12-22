# ADR 0004: Turbo 8 Page Refreshes with Morphing & Touch-First Stimulus UI

- **Status:** Accepted
- **Date:** 2026-12-22

## Context

The Party and Character views display multiple inventories, stats, Creds counters, and shared storage containers simultaneously. A single mutation (moving or swapping an item, equipping armor, installing cyberware, or trashing an item) can update multiple containers' slot counts and character defenses—and in a multiplayer VTT, other connected party members should see those updates in real time. At the same time, tabletop players frequently use phones and tablets alongside desktop browsers, making native HTML5 drag-and-drop unreliable on touch screens.

## Decision

We chose **Turbo 8 page refreshes with morphing, touch-first Tap-to-Move, native `<dialog>` modals, and `#nobuild` Stimulus**:

1. **Turbo 8 page refreshes with morphing + `broadcasts_refreshes`:** The layout enables `turbo_refreshes_with method: :morph, scroll: :preserve`. `Party` declares `broadcasts_refreshes` and child models declare `belongs_to :party, touch: true`, so any mutation morphs the DOM in place—preserving scroll position—for all connected party members over Solid Cable.
2. **Two-tier Tap-to-Move (`inventory_move_controller.js`):** Replaced HTML5 drag-and-drop with a touch-first Tap-to-Move workflow and sticky bottom move banner. Players tap an item's move handle to select it, then tap a destination slot/petty area in the current container or pick another container via the Move Destination modal, with optimistic UI updates and automatic `rollback()` on failure.
3. **View-first `<dialog>` + `<turbo-frame>` modal workflow (`item_dialog_controller.js`):** Inspecting or editing items, conditions, Creds, cyberware, containers, Trash, and party management runs inside a shared native `<dialog>` backed by `<turbo-frame>`.
4. **Zero-build Stimulus controllers (Importmap `#nobuild`):** Focused Stimulus controllers (such as `inventory_move_controller.js`, `item_dialog_controller.js`, and `character_form_controller.js`) provide targeted client-side polish without a JS bundler.

See [stack-and-frontend.md](../guides/stack-and-frontend.md) for current frontend conventions and rules.

## Alternatives Considered

- **Manual Turbo Stream partial broadcasts per mutation:** Rejected because cross-container moves and equipment changes affect multiple DOM regions (slot counts, Armor/Buffer, Encumbered state), making manual stream targeting brittle.
- **Client-side SPA framework (React/Vue) with JSON APIs:** Rejected to avoid build tooling, duplicated state management, and departing from Vanilla Rails.
- **HTML5 / Pointer-Events drag-and-drop:** Rejected because mobile touch scrolling and cross-container drag targets are unreliable across phone/tablet viewports.

## Consequences

- Zero JavaScript build step (pure Importmap + Stimulus + Tailwind v4 standalone CLI).
- Real-time multiplayer synchronization works out of the box with Solid Cable.
- Touch devices and desktop browsers share one consistent, predictable interaction model.

## Revisit Triggers

- High-frequency real-time interactions (such as live canvas token dragging or cursor presence) where full-page HTML morphing introduces noticeable latency.
