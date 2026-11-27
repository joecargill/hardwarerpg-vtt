# ADR 0004: Turbo 8 Page Refreshes with Morphing & Touch-First Stimulus UI

## Status

Accepted

## Context

The Party and Character views display multiple inventories, stats, Creds counters, and shared storage containers simultaneously. A single mutation (moving or swapping an item, equipping armor, installing cyberware, or trashing an item) can update multiple containers' slot counts and character defenses—and in a multiplayer VTT, other connected party members should see those updates in real time.

At the same time, tabletop players frequently use phones and tablets alongside desktop browsers, making native HTML5 drag-and-drop unreliable on touch screens and inline slot text inputs cramped for rich item metadata.

## Decision

1. **Turbo 8 Page Refreshes with Morphing + `broadcasts_refreshes`:**
   - The application layout enables `<%= turbo_refreshes_with method: :morph, scroll: :preserve %>`.
   - `Party` declares `broadcasts_refreshes`, and child models (`Character`, `Container`, `Item`) declare `belongs_to :party, touch: true` (plus `User#touch_parties` when display names change).
   - Party and Character views subscribe via `<%= turbo_stream_from @party %>` so any mutation morphs the DOM in place—preserving scroll position—for all connected party members over Solid Cable.

2. **Two-Tier Tap-to-Move (`inventory_move_controller.js`):**
   - Replaced HTML5 drag-and-drop with a touch-first Tap-to-Move workflow and a sticky bottom move banner (`shared/_move_banner.html.erb`).
   - Players tap an item's move handle (`.item-move-handle`) to select it, then tap any destination slot/petty area in the current container or choose another container via the Move Destination picker modal (`Items::MovesController#edit`), sending `PATCH /items/:id/move`.

3. **View-First `<dialog>` + `<turbo-frame>` Modal Workflow (`item_dialog_controller.js`):**
   - Clicking an item, `+` empty slot, `+` petty button, Condition, Creds, Cyberware Install/Uninstall, Container edit, Trash, or Manage/View Party opens `<dialog id="item_editor_dialog">` (`<turbo-frame id="item_editor_frame">`).
   - Item creation and editing support `CatalogItem` autofill payloads and dynamic category-specific form controls (`Gear`, `Weapon`, `Protection`, `Consumable`, `Cyberware`, `Hack`).

4. **Zero-Build Stimulus Controllers (Importmap `#nobuild`):**
   - `swipe_delete_controller.js`: Touch swipe-to-trash/delete reveal on slotted items, petty items, and installed cyberware.
   - `view_mode_controller.js`: Client-persisted (`localStorage`) Gallery vs. Compact List toggle on the Party view.
   - `section_toggle_controller.js`: Collapsible Party Members and Shared Storage sections.
   - `tag_overflow_controller.js`, `clipboard_controller.js`, `theme_controller.js`, `character_creator_controller.js`.

## Consequences

- Zero JavaScript build step (pure Importmap + Stimulus + Tailwind v4 standalone CLI).
- Real-time multiplayer synchronization works out of the box with Solid Cable.
- Touch devices and desktop browsers share one consistent, predictable interaction model.
