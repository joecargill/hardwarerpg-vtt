# ADR 0012: CSS-First Design System and Native Light/Dark Theming

**Date:** 2026-11-26  
**Status:** Accepted

## Context
The initial Hardware RPG VTT UI relied on raw Tailwind utility classes (`stone-*`, `amber-*`, `rounded-2xl`, `shadow-2xl`, bordered buttons, and hardcoded `class="dark"` on `<html>`), creating visual inconsistency across ~35 ERB templates and JS controllers without a unified visual identity or light-mode support.

## Decision
1. **CSS-First Tailwind v4 Architecture:** Split `app/assets/tailwind/` into `fonts.css`, `tokens.css`, `base.css`, `components.css`, and `interactions.css`. Register semantic color, typography, and radius tokens via `@theme` and `@theme inline` so Tailwind utilities (`bg-surface`, `text-ink`, `rounded-outer`, `rounded-inner`) and CSS variables (`--ds-*`) share a single source of truth without adding ViewComponent, Phlex, or Node tooling.
2. **Self-Hosted Typography:** Serve Barlow, IBM Plex Mono, and Chakra Petch WOFF2 files directly from `app/assets/fonts/` via Propshaft.
3. **Geometry & Flat Buttons:** Enforce sharp `0px` outer containers, `0.25rem` (`4px`) internal controls/slots, and flat borderless `.btn` variants (with `@media (forced-colors: active)` border fallback).
4. **Native `color-scheme` & `light-dark()` Theming:** Follow the OS preference by default (`<meta name="color-scheme" content="light dark">` + `:root { color-scheme: light dark; }`), provide `@media (prefers-color-scheme: dark)` fallbacks alongside `light-dark()`, and persist the user's 3-state (`system` / `light` / `dark`) choice on `users.theme` via Account Settings (`profiles/edit`), rendered server-side in `<meta name="color-scheme">` for zero-FOUC cross-device persistence.
5. **Living Styleguide:** Expose a dev/test-only `/styleguide` route (`StyleguidesController#show`) to visually verify all tokens, typography, buttons, forms, and inventory states.

## Consequences
- Zero new Ruby gems or JS packages; full compatibility with Turbo 8 morphing and Propshaft.
- Future views and Stimulus controllers must use semantic tokens and `.btn` / `.panel` / `.badge` primitives rather than raw Tailwind color scales.
