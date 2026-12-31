# Design System Guide — Hardware RPG VTT

This guide documents the CSS-first monochrome design system for **Hardware RPG VTT**, built on **Tailwind CSS v4** (`@theme inline`, `@layer components`), **Propshaft**, and native **`color-scheme` / `light-dark()`** theming with zero extra Ruby gems or JS libraries.

A living preview of all tokens, typography, buttons, forms, badges, and inventory slots is available in development at `/styleguide` ([styleguides/show.html.erb](../../app/views/styleguides/show.html.erb)).

---

## 1. Typography (Self-Hosted WOFF2)

All fonts are self-hosted in `app/assets/fonts/` and declared in [fonts.css](../../app/assets/tailwind/fonts.css):

| Token / Class | Font Family | Weights | Role |
| :--- | :--- | :--- | :--- |
| `--font-sans` (default) | **Barlow** | 400, 400i, 500, 600, 700 | Headings (`.page-title`, `.section-title`, `.card-title`), body text, UI labels, descriptions, form inputs |
| `--font-mono` (`font-mono`) | **IBM Plex Mono** | 400, 500, 600, 700 | Slot numbers, stats, dice (`d4`–`d12`), Creds, kickers (`tabular-nums`) |
| `--font-display` (`font-display`) | **Chakra Petch** | 600, 700 | `.site-title` (`terminal`) only |

Do not use `font-serif` in application views.

---

## 2. Geometry & Border-Based Separation

- **Sharp corners with chamfered physical items & beveled module headers:** All panels, buttons, inputs, badges, empty slots, and Conditions/Fatigue use crisp `0px` corners (`--radius-outer: 0px`, `--radius-inner: 0px`). Physical items (`.slot-card` excluding Wound/Strain/Fatigue, and `.petty-item`) carry a flat-edged bottom-right bevel (`10px` on slotted items, `8px` on petty pills) via `corner-shape: bevel` with a `clip-path` + `linear-gradient` fallback; slotted physical items use a `4px` left border while `.petty-item` keeps a uniform `2px` border, Conditions/Fatigue (`.slot-card-wound`, `.slot-card-strain`, `.slot-card-fatigue`) carry a filled `12px` bottom-right corner triangle, and addable empty slots (`.slot-empty-addable`) always show a light `var(--ds-line)` `+` that darkens on hover/focus. Character Sheet stats use `.stat-module` (a `22px` top-left and bottom-right beveled `var(--ds-line-strong)`-filled container with uniform `8px`/`10px` walls & gutters and an inverted `"Attributes"` `.stat-module-heading` bar) housing 6 `.stat-tile.stat-module-tile` cards (`AGL`, `BOD`, `CTL`, `Stamina`, plus two separate `Armor` and `Buffer` `.stat-module-defense` cards inside `.stat-module-defenses`), each with a `16px` top-left tapered corner (with both `Armor` and `Buffer` defense tiles carrying parallel `16px` bottom-right bevels) revealing the filled container background—arranged as a 2×2 attribute grid (`8px` gutters) above a 2-column `Armor` / `Buffer` row on `< 768px` and 5 equal columns (`10px` gutters, with `Armor` and `Buffer` stacked in column 5) on `>= 768px`. Do not use `rounded-full` or rounded corners on borders.
- **Border discipline:** Borders are reserved strictly for outer structural panels (`.panel`, `.panel-dashed`, `.panel-module`, `.stat-tile`, `.dialog-shell`), interactable controls/items/slots (`.btn`, `.field-input`, `.slot-card`, `.slot-empty`, `.petty-item`, `.petty-empty`, `.trash-item`), and item tags (`.badge` on items). Non-interactable labels, counts, read-only fields, prose blocks, and stepper wrappers remain borderless. Character Sheet Inventory, Cyberware, Traits, Bonds, Scars, and Notes panels, Party View (character cards, list cards, and shared storage containers), and the Parties &amp; Characters index views use the **Module Frame** (`.panel-module`: a `2px` `--ds-line-strong` frame with a `22px` cut-off top-left bevel and clean `var(--ds-surface)` body) and single-row inverted **Module Bar** (`.panel-module-bar`).
  - **Light mode:** pure white (`oklch(1 0 0)`) backgrounds everywhere; black (`--ds-line-strong`) `1px` borders on outer panels, items, primary stat badges, buttons, and inputs; grey (`--ds-line`) `1px` borders on empty slots (dashed), depleted items, dividers, and non-primary tags.
  - **Dark mode:** uniform soft charcoal (`oklch(0.21 0 0)`, close to Apple's `#1C1C1E` grouped background) backgrounds everywhere, with nested option wells one step lighter (`oklch(0.24 0 0)`); light grey (`--ds-line-strong`, `oklch(0.82 0 0)`) `1px` borders on outer panels, items, primary stat badges, buttons, and inputs; grey (`--ds-line`) `1px` borders on empty slots (dashed), depleted items, dividers, and non-primary tags.
  - Hover states use a subtle neutral shift (`--ds-control-hover`) and primary actions use inverted solid fills (`--ds-accent` / `--ds-accent-ink`). Red (`--ds-danger-*`) is reserved for delete/remove actions (`.btn-danger`, `.btn-danger-soft`, and `.btn-danger-monochrome`), and muted green (`--ds-positive-solid*`) is reserved for positive add/restore actions (`.btn-positive`).

---

## 3. Monochrome Tokens & Light/Dark Theming

The app defaults to the OS `prefers-color-scheme` via `<meta name="color-scheme" content="light dark">` in [application.html.erb](../../app/views/layouts/application.html.erb) and `:root { color-scheme: light dark; }` in [tokens.css](../../app/assets/tailwind/tokens.css). Users can override it (`System`, `Light`, `Dark`) in Account Settings (`edit_profile_path`), which persists `User#theme` in the database and renders the saved scheme directly in `<meta name="color-scheme">` across devices, with live preview via [theme_controller.js](../../app/javascript/controllers/theme_controller.js). Explicit `light` and `dark` choices are also mirrored into a first-party `HttpOnly` `theme` cookie (cleared for `system` and skipped for the shared demo account) via [theme_preference.rb](../../app/controllers/concerns/theme_preference.rb) so unauthenticated pages such as sign-in retain the most recently signed-in account's theme without FOUC.

| Semantic Token | Light Mode | Dark Mode | Usage |
| :--- | :--- | :--- | :--- |
| `bg-canvas` / `bg-surface` | `oklch(1 0 0)` | `oklch(0.21 0 0)` | Uniform page, panel, item, and input backgrounds |
| `bg-surface-well` / `-raised` | `oklch(1 0 0)` | `oklch(0.24 0 0)` | Nested option rows inside dialogs (one elevation step up) |
| `bg-control-hover` | `oklch(0.94 0 0)` | `oklch(0.28 0 0)` | Subtle hover feedback on items and buttons |
| `bg-accent` / `text-accent-ink` | `oklch(0.10 0 0)` / `1` | `oklch(0.88 0 0)` / `0.21` | Primary CTA buttons, active toggles |
| `text-ink` / `-muted` / `-subtle` | `0.10` / `0.46` / `0.55` | `0.90` / `0.74` / `0.66` | Primary ink (black/off-white) vs muted/grey text |
| `border-line-strong` | `oklch(0.12 0 0)` | `oklch(0.82 0 0)` | Panels, items, primary badges, buttons, inputs |
| `border-line` | `oklch(0.70 0 0)` | `oklch(0.52 0 0)` | Empty slots, depleted items, non-primary tags, dividers |

### Dark Mode Contrast Guidelines

Dark mode deliberately avoids pure black and pure white to reduce halation and eye strain, following [Apple HIG Dark Mode](https://developer.apple.com/design/human-interface-guidelines/dark-mode) (soft `#1C1C1E`-style base, dimmer secondary labels, lighter elevated surfaces) and [Material Design dark theme](https://m2.material.io/design/color/dark-theme.html) (dark grey base, ~87% white body text). Keep every pairing at or above WCAG AA, measured against `bg-surface` (`oklch(0.21 0 0)`):

| Pairing | Contrast | Target |
| :--- | :--- | :--- |
| `text-ink` (`0.90`) | ~13.2:1 | AAA body text (previously 17.7:1, too harsh) |
| `text-ink-muted` (`0.74`) | ~7.7:1 | AAA body text |
| `text-ink-subtle` (`0.66`) | ~5.7:1 | AA body text |
| `text-accent-ink` on `bg-accent` | ~12.3:1 | AAA body text |
| `border-line-strong` (`0.82`) | ~10.3:1 | ≥ 3:1 UI components |
| `border-line` (`0.52`) | ~3.2:1 | ≥ 3:1 UI components |

When adding dark tokens, do not exceed `oklch(0.90 0 0)` for ink or drop below `oklch(0.21 0 0)` for surfaces, and re-check the ratios above.

---

## 4. Primary Stats vs Non-Primary Tags

All symbols and badges are monochrome (black on white in light mode, off-white on charcoal in dark mode):

- **Primary stats** (`.badge-primary`, `.badge-armor`, `.badge-buffer`, `.badge-wound`, `.badge-strain`, `.badge-hack`, `.badge-weapon`, `.badge-trigger`, `.badge-cyberware`): `border-line-strong` + `text-ink`.
- **Non-primary tags & depleted states** (`.badge-tag`, `.badge-neutral`): `border-line` + `text-ink-muted` (matching empty slot grey).

---

## 5. Component Primitives & Rules

Defined in [components.css](../../app/assets/tailwind/components.css):

- **Typography:** `.site-title`, `.page-title`, `.section-title`, `.card-title`, `.kicker`
- **Containers:** `.panel`, `.panel-dashed`, `.panel-header`, `.panel-footer`, `.panel-module` (Module Frame), `.panel-module-bar` (single-row inverted Module Bar), `.panel-module-bar-action` (flush full-height inverted heading-bar action button), `.panel-module-bar-toggle` (inline full-height inverted heading-bar collapse toggle button), `.panel-module-title`, `.panel-module-meta`, `.panel-module-actions`, `.stat-tile`, `.stat-module`, `.stat-module-heading`, `.stat-module-grid`, `.stat-module-tile`, `.stat-module-defenses`, `.stat-module-defense`, `.dialog-shell`, `.modal-dialog`, `.modal-header`, `.modal-body`, `.modal-footer`, `.modal-footer-row`, `.form-actions`, `.popover-panel`, `.move-banner`
  - **Popovers (`<details>` + `.popover-panel`):** Pair `<details data-controller="popover" data-action="toggle->popover#toggle" class="relative">` and `<summary aria-expanded="false" class="... list-none [&::-webkit-details-marker]:hidden">` with `<div data-popover-target="panel" class="popover-panel ... max-w-[calc(100vw-1rem)]">` so popovers sync `aria-expanded`, dismiss on `Escape` or outside click, and clamp inside mobile viewports.
- **Buttons:** `.btn` + size (`.btn-md`, `.btn-sm`, `.btn-xs`, `.btn-icon`, `.btn-icon-lg`, `.btn-stepper`, `.btn-stepper-lg`) + variant (`.btn-primary`, `.btn-secondary`, `.btn-elevated`, `.btn-ghost`, `.btn-danger`, `.btn-danger-soft`, `.btn-danger-monochrome`, `.btn-wound`, `.btn-strain`, `.btn-positive`, `.btn-armor`, `.btn-cyberware`)
  - Responsive `@media (min-width: 640px)` height ladder: `.btn-md` (`44px → 40px`), `.btn-sm` (`40px → 32px`), `.btn-xs` (`36px → 28px`), `.btn-icon` (`40px → 32px`), `.btn-icon-lg` (`44px → 32px` with `h-5 w-5 sm:h-4 sm:w-4` close icons), `.btn-stepper` (`40px → 28px`), `.btn-stepper-lg` (`48px → 40px`, paired inputs `h-12 sm:h-10`).
  - **Modal layout & footers (`.modal-dialog` / `.modal-dialog-auto` / `.modal-header` / `.modal-body` / `.modal-footer` / `.modal-footer-row`):** Edit/form `item_editor_frame` modals share `.modal-dialog` (`100dvh - 1.5rem` on mobile, `max-width: 32rem` and `min(44rem, 100dvh - 2rem)` on `sm+`) with a pinned `.modal-header` (`border-b border-line` spanning full dialog width), independently scrollable `.modal-body`, and pinned `.modal-footer` (`border-t border-line` spanning full dialog width); read-only/compact modals (plus Add Condition and Recovery) add `.modal-dialog-auto` so mobile users can tap below the modal to dismiss it. Footer rows use equal-width 2-column grids on both mobile and desktop (`Cancel | Save`, `Remove | Edit`); a 3rd unique action (`Move`, `Uninstall`) sits full-width on a row above using `.btn-primary`; single-CTA footers span full width. All modal deletes use `.btn-danger-monochrome`. Action buttons include their `IconHelper` icon (`h-4 w-4`); generic buttons (`Cancel`, `Save`, `Apply`, `Confirm`, `Done`) stay text-only.
- **Forms, Choice Controls & Alerts:** `.field-label`, `.field-input`, `.field-readonly`, `.choice-pill` (`40px → 32px`), `.choice-row` (`44px → 36px`), `.alert-danger`, `.alert-positive`, `.toast-danger`
- **Badges:** `.badge` (+ `.badge-md`) + `.badge-primary`, `.badge-neutral`, `.badge-tag`, `.badge-accent`, and domain aliases
- **Inventory Internals:** `.slot-card`, `.slot-card-depleted`, `.slot-card-wound`, `.slot-card-strain`, `.slot-empty`, `.petty-item`, `.petty-item-depleted`, `.petty-empty`, `.trash-item`

### Non-Negotiable View Rules
1. **No raw Tailwind color scales** (`stone-*`, `amber-*`, `rose-*`, etc.) in `app/views/`, `app/helpers/`, or `app/javascript/`. Always use semantic design-system tokens/classes.
2. **Respect the Tailwind v4 `hidden` rule:** never put `hidden` on the same element as `.btn`, `.panel`, `flex`, `inline-flex`, `grid`, or `block`. Wrap hidden regions in a dedicated `<div class="hidden">`.
3. **Icons belong in `IconHelper`** ([icon_helper.rb](../../app/helpers/icon_helper.rb)), not inline `<svg>` tags in ERB templates.
