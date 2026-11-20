# ADR 0004: Turbo 8 Page Refreshes with Morphing & Native HTML5 Drag-and-Drop

## Status

Accepted

## Context

The Party Inventory board displays multiple characters, multiple party storage containers, gold counters, and a shared Trash area simultaneously. Moving a single item can update two different containers' slot occupancy counts, swap items across cards, or move an item into/out of Trash—and in a VTT, other players viewing the same party should see those changes in real time.

Maintaining dozens of hand-crafted Turbo Stream templates to target individual DOM IDs across every combination of source/target container is brittle and verbose.

## Decision

1. **Turbo 8 Page Refreshes with Morphing + `broadcasts_refreshes`:**
   - The application layout enables `<%= turbo_refreshes_with method: :morph, scroll: :preserve %>`.
   - `Party` declares `broadcasts_refreshes`, and child models (`Character`, `Container`, `Item`) declare `belongs_to :party, touch: true`.
   - The party view subscribes via `<%= turbo_stream_from @party %>`.
   - Any mutation anywhere in the party (adding, moving, swapping, trashing, restoring, or adjusting gold) smoothly morphs the DOM in place—preserving scroll position—for both the acting player and all other connected players over Solid Cable.

2. **Zero-Dependency Native HTML5 Drag-and-Drop via Stimulus:**
   - `inventory_drag_controller.js` uses the browser's native Drag and Drop API (`draggable="true"`, `dragstart`, `dragover`, `drop`) with no external JS library (no SortableJS, no React/Node build pipeline).
   - Drop targets declare semantic `data-drop-kind` (`slot`, `petty`, or `trash`), sending a single `PATCH /items/:id/move` or `POST /items/:id/trashing` request.

3. **Inline Slot Creation via Stimulus:**
   - `inline_slot_controller.js` reveals a lightweight inline text input when clicking any empty slot or "+ Add petty", avoiding heavy modal dialogs for rapid tabletop item entry.

## Consequences

- Zero JavaScript build step (pure Importmap + Stimulus + Tailwind v4 standalone CLI).
- Real-time multiplayer synchronization works out of the box with Solid Cable.
- Eliminates brittle manual DOM synchronization bugs when swapping items across disparate containers.
