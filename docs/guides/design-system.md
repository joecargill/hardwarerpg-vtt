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

- **Sharp corners everywhere (`--radius-outer: 0px`, `--radius-inner: 0px`):** All panels, slots, buttons, inputs, and badges use crisp `0px` corners. Do not use `rounded-full` or rounded corners on borders.
- **Border discipline:** Borders are reserved strictly for outer structural panels (`.panel`, `.panel-dashed`, `.stat-tile`, `.dialog-shell`), interactable controls/items/slots (`.btn`, `.field-input`, `.slot-card`, `.slot-empty`, `.petty-item`, `.petty-empty`, `.trash-item`), and item tags (`.badge` on items). Non-interactable labels, counts, read-only fields, prose blocks, and stepper wrappers remain borderless.
  - **Light mode:** pure white (`oklch(1 0 0)`) backgrounds everywhere; black (`--ds-line-strong`) `1px` borders on outer panels, items, primary stat badges, buttons, and inputs; grey (`--ds-line`) `1px` borders on empty slots (dashed), depleted items, dividers, and non-primary tags.
  - **Dark mode:** uniform dark (`oklch(0.14 0 0)`) backgrounds everywhere; white (`--ds-line-strong`) `1px` borders on outer panels, items, primary stat badges, buttons, and inputs; grey (`--ds-line`) `1px` borders on empty slots (dashed), depleted items, dividers, and non-primary tags.
  - Hover states use a subtle neutral shift (`--ds-control-hover`) and primary actions use inverted solid fills (`--ds-accent` / `--ds-accent-ink`). Red (`--ds-danger-*`) is reserved exclusively for delete/destructive buttons (`.btn-danger` and `.btn-danger-soft`).

---

## 3. Monochrome Tokens & Light/Dark Theming

The app defaults to the OS `prefers-color-scheme` via `<meta name="color-scheme" content="light dark">` in [application.html.erb](../../app/views/layouts/application.html.erb) and `:root { color-scheme: light dark; }` in [tokens.css](../../app/assets/tailwind/tokens.css). Users can override it (`System`, `Light`, `Dark`) in Account Settings (`edit_profile_path`), which persists `User#theme` in the database and renders the saved scheme directly in `<meta name="color-scheme">` across devices, with live preview via [theme_controller.js](../../app/javascript/controllers/theme_controller.js). Explicit `light` and `dark` choices are also mirrored into a first-party `HttpOnly` `theme` cookie (cleared for `system` and skipped for the shared demo account) via [theme_preference.rb](../../app/controllers/concerns/theme_preference.rb) so unauthenticated pages such as sign-in retain the most recently signed-in account's theme without FOUC.

| Semantic Token | Light Mode | Dark Mode | Usage |
| :--- | :--- | :--- | :--- |
| `bg-canvas` / `bg-surface` | `oklch(1 0 0)` | `oklch(0.14 0 0)` | Uniform page, panel, item, and input backgrounds |
| `bg-control-hover` | `oklch(0.94 0 0)` | `oklch(0.22 0 0)` | Subtle hover feedback on items and buttons |
| `bg-accent` / `text-accent-ink` | `oklch(0.10 0 0)` / `1` | `oklch(0.95 0 0)` / `0.12` | Primary CTA buttons, active toggles |
| `text-ink` / `-muted` / `-subtle` | `0.10` / `0.46` / `0.55` | `0.96` / `0.76` / `0.66` | Primary ink (black/white) vs muted/grey text |
| `border-line-strong` | `oklch(0.12 0 0)` | `oklch(0.90 0 0)` | Panels, items, primary badges, buttons, inputs |
| `border-line` | `oklch(0.70 0 0)` | `oklch(0.54 0 0)` | Empty slots, depleted items, non-primary tags, dividers |

---

## 4. Primary Stats vs Non-Primary Tags

All symbols and badges are monochrome (black on white in light mode, white on dark in dark mode):

- **Primary stats** (`.badge-primary`, `.badge-armor`, `.badge-buffer`, `.badge-wound`, `.badge-strain`, `.badge-hack`, `.badge-weapon`, `.badge-trigger`, `.badge-cyberware`): `border-line-strong` + `text-ink`.
- **Non-primary tags & depleted states** (`.badge-tag`, `.badge-neutral`): `border-line` + `text-ink-muted` (matching empty slot grey).

---

## 5. Component Primitives & Rules

Defined in [components.css](../../app/assets/tailwind/components.css):

- **Typography:** `.site-title`, `.page-title`, `.section-title`, `.card-title`, `.kicker`
- **Containers:** `.panel`, `.panel-dashed`, `.panel-header`, `.panel-footer`, `.stat-tile`, `.dialog-shell`, `.popover-panel`, `.move-banner`
- **Buttons:** `.btn` + size (`.btn-md`, `.btn-sm`, `.btn-xs`, `.btn-icon`, `.btn-icon-lg`, `.btn-stepper`, `.btn-stepper-lg`) + variant (`.btn-primary`, `.btn-secondary`, `.btn-elevated`, `.btn-ghost`, `.btn-danger`, `.btn-danger-soft`, `.btn-wound`, `.btn-strain`, `.btn-positive`, `.btn-armor`, `.btn-cyberware`)
- **Forms & Alerts:** `.field-label`, `.field-input`, `.field-readonly`, `.alert-danger`, `.alert-positive`, `.toast-danger`
- **Badges:** `.badge` (+ `.badge-md`) + `.badge-primary`, `.badge-neutral`, `.badge-tag`, `.badge-accent`, and domain aliases
- **Inventory Internals:** `.slot-card`, `.slot-card-depleted`, `.slot-card-wound`, `.slot-card-strain`, `.slot-empty`, `.petty-item`, `.petty-item-depleted`, `.petty-empty`, `.trash-item`

### Non-Negotiable View Rules
1. **No raw Tailwind color scales** (`stone-*`, `amber-*`, `rose-*`, etc.) in `app/views/`, `app/helpers/`, or `app/javascript/`. Always use semantic design-system tokens/classes.
2. **Respect the Tailwind v4 `hidden` rule:** never put `hidden` on the same element as `.btn`, `.panel`, `flex`, `inline-flex`, `grid`, or `block`. Wrap hidden regions in a dedicated `<div class="hidden">`.
3. **Icons belong in `IconHelper`** ([icon_helper.rb](../../app/helpers/icon_helper.rb)), not inline `<svg>` tags in ERB templates.
