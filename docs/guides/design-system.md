# Design System Guide — Hardware RPG VTT

This guide documents the CSS-first design system for **Hardware RPG VTT**, built on **Tailwind CSS v4** (`@theme inline`, `@layer components`), **Propshaft**, and native **`color-scheme` / `light-dark()`** theming with zero extra Ruby gems or JS libraries.

A living preview of all tokens, typography, buttons, forms, badges, and inventory slots is available in development at `/styleguide` ([styleguides/show.html.erb](../../app/views/styleguides/show.html.erb)).

---

## 1. Typography (Self-Hosted WOFF2)

All fonts are self-hosted in `app/assets/fonts/` and declared in [fonts.css](../../app/assets/tailwind/fonts.css):

| Token / Class | Font Family | Weights | Role |
| :--- | :--- | :--- | :--- |
| `--font-sans` (default) | **Barlow** | 400, 400i, 500, 600, 700 | Body text, UI labels, descriptions, form inputs |
| `--font-mono` (`font-mono`) | **IBM Plex Mono** | 400, 500, 600, 700 | Slot numbers, stats, dice (`d4`–`d12`), Creds, kickers (`tabular-nums`) |
| `--font-display` (`font-display`) | **Chakra Petch** | 600, 700 | `.site-title`, `.page-title`, `.section-title`, `.card-title`, character monograms |

Do not use `font-serif` in application views.

---

## 2. Geometry & Surface Rules

- **Outer containers = sharp corners (`--radius-outer: 0px`, `rounded-outer`):** `.panel`, `.panel-dashed`, `.stat-tile`, `.dialog-shell`, `.popover-panel`, `.move-banner`.
- **Internals = slightly rounded corners (`--radius-inner: 0.25rem`, `rounded-inner`):** `.slot-card`, `.slot-empty`, `.petty-item`, `.petty-empty`, `.btn`, `.field-input`, `.badge`, `.alert-*`. Do not use `rounded-full` pills on buttons or petty items.
- **Flat borderless buttons & items:** All `.btn` variants use flat background fills with `border: 0` (and `@media (forced-colors: active) { border: 1px solid ButtonBorder; }` for High Contrast Mode). Item cards (`.slot-card`, `.petty-item`, `.trash-item`) are likewise borderless at rest (`border: 1px solid transparent`) and reveal a border on hover or move-selection. Structural `1px` borders are reserved for outer panels, dividers, inputs, badges, and empty slots.

---

## 3. Curated Neutrals & Light/Dark Theming

The app defaults to the OS `prefers-color-scheme` via `<meta name="color-scheme" content="light dark">` in [application.html.erb](../../app/views/layouts/application.html.erb) and `:root { color-scheme: light dark; }` in [tokens.css](../../app/assets/tailwind/tokens.css). Users can override it (`System`, `Light`, `Dark`) in Account Settings (`edit_profile_path`), which persists `User#theme` in the database and renders the saved scheme directly in `<meta name="color-scheme">` across devices, with live preview via [theme_controller.js](../../app/javascript/controllers/theme_controller.js).

| Semantic Token | Light Mode | Dark Mode | Usage |
| :--- | :--- | :--- | :--- |
| `bg-canvas` | `oklch(1 0 0)` (white) | `oklch(0.155 0 0)` (dark grey) | Page background |
| `bg-surface` | `oklch(0.97 0 0)` | `oklch(0.205 0 0)` | Outer panels, header, dialogs |
| `bg-surface-raised` | `oklch(0.915 0 0)` | `oklch(0.265 0 0)` | Filled inventory slots, petty items, trash items |
| `bg-surface-well` | `oklch(0.955 0 0)` | `oklch(0.13 0 0)` | Form inputs, panel footers, recessed wells |
| `bg-control` / `-hover` | `oklch(0.92 0 0)` / `0.86` | `oklch(0.27 0 0)` / `0.33` | Secondary flat buttons, toggle chips |
| `bg-accent` / `text-accent-ink` | `oklch(0.16 0 0)` / `0.99` | `oklch(0.86 0 0)` / `0.15` | Primary CTA buttons, active selections |
| `text-ink` / `-muted` / `-subtle` | `0.15` / `0.42` / `0.54` | `0.93` / `0.71` / `0.56` | Text hierarchy |
| `border-line` / `-strong` | `0.84` / `0.68` | `0.32` / `0.45` | Hairline borders, input borders |

---

## 4. Harmonized Domain Palette

Every domain color has paired `*-ink`, `*-surface`, `*-surface-hover`, and `*-border` tokens tuned in `oklch` for >= 4.5:1 text contrast in both light and dark modes:

| Domain | Utility Prefix | Meaning |
| :--- | :--- | :--- |
| **Armor** | `armor-*` | Physical protection, Move actions |
| **Buffer** | `buffer-*` | Stress protection |
| **Wound / Danger** | `wound-*` | Wounds, destructive actions, errors |
| **Strain / Warning** | `strain-*` | Strain, Pack Full warning |
| **Hack / Positive** | `hack-*` | Hacks, Restore, Yours badge, notices |
| **Weapon** | `weapon-*` | Weapon attack dice |
| **Trigger** | `trigger-*` | Cyberware trigger dice & effects |
| **Cyberware / Creds** | `cyberware-*` | Installed cyberware, `-Max CTL`, Creds |

---

## 5. Component Primitives & Rules

Defined in [components.css](../../app/assets/tailwind/components.css):

- **Typography:** `.site-title`, `.page-title`, `.section-title`, `.card-title`, `.kicker`
- **Containers:** `.panel`, `.panel-dashed`, `.panel-header`, `.panel-footer`, `.stat-tile`, `.dialog-shell`, `.popover-panel`, `.move-banner`
- **Buttons:** `.btn` + size (`.btn-md`, `.btn-sm`, `.btn-xs`, `.btn-icon`, `.btn-icon-lg`, `.btn-stepper`, `.btn-stepper-lg`) + variant (`.btn-primary`, `.btn-secondary`, `.btn-ghost`, `.btn-danger`, `.btn-danger-soft`, `.btn-wound`, `.btn-strain`, `.btn-positive`, `.btn-armor`, `.btn-cyberware`)
- **Forms & Alerts:** `.field-label`, `.field-input`, `.field-readonly`, `.alert-danger`, `.alert-positive`, `.toast-danger`
- **Badges:** `.badge` (+ `.badge-md`) + `.badge-neutral`, `.badge-accent`, `.badge-armor`, `.badge-buffer`, `.badge-wound`, `.badge-strain`, `.badge-hack`, `.badge-weapon`, `.badge-trigger`, `.badge-cyberware`, `.badge-tag`
- **Inventory Internals:** `.slot-card`, `.slot-card-depleted`, `.slot-card-wound`, `.slot-card-strain`, `.slot-empty`, `.petty-item`, `.petty-item-depleted`, `.petty-empty`

### Non-Negotiable View Rules
1. **No raw Tailwind color scales** (`stone-*`, `amber-*`, `rose-*`, etc.) in `app/views/`, `app/helpers/`, or `app/javascript/`. Always use semantic design-system tokens/classes.
2. **Respect the Tailwind v4 `hidden` rule:** never put `hidden` on the same element as `.btn`, `.panel`, `flex`, `inline-flex`, `grid`, or `block`. Wrap hidden regions in a dedicated `<div class="hidden">`.
3. **Icons belong in `IconHelper`** ([icon_helper.rb](../../app/helpers/icon_helper.rb)), not inline `<svg>` tags in ERB templates.
