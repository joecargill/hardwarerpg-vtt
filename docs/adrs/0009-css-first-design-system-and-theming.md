# ADR 0009: CSS-First Design System and Native Light/Dark Theming

- **Status:** Accepted
- **Date:** 2026-12-22

## Context

The initial Hardware RPG VTT UI relied on raw Tailwind utility classes (`stone-*`, `amber-*`, `rounded-2xl`, `shadow-2xl`, and hardcoded `class="dark"` on `<html>`), creating visual inconsistency across templates and JS controllers without a unified monochrome identity or light-mode support.

## Decision

We chose a **CSS-first Tailwind v4 design system with self-hosted fonts and native `color-scheme` / `light-dark()` theming**:

1. **CSS-first Tailwind v4 architecture:** Organize `app/assets/tailwind/` into `fonts.css`, `tokens.css`, `base.css`, `components.css`, and `interactions.css`, registering semantic tokens via `@theme` and `@theme inline` without adding ViewComponent, Phlex, or Node tooling.
2. **Self-hosted typography:** Serve Barlow, IBM Plex Mono, and Chakra Petch (restricted to `.site-title`) WOFF2 files from `app/assets/fonts/` via Propshaft.
3. **Sharp geometry & monochrome hierarchy:** Enforce `0px` corners everywhere and a pure monochrome palette, reserving red (`--ds-danger-*`) strictly for destructive actions.
4. **Native `color-scheme` & `light-dark()` theming + `ThemePreference`:** Default to OS preference via `<meta name="color-scheme" content="light dark">` and `:root { color-scheme: light dark; }`. Users can persist a 3-state (`system` / `light` / `dark`) choice on `users.theme` rendered server-side for zero-FOUC cross-device persistence. `ThemePreference` mirrors explicit `light`/`dark` choices into a first-party `HttpOnly` `theme` cookie (cleared for `system`, skipped for the shared demo account) so unauthenticated pages such as sign-in retain the most recently signed-in account's theme without FOUC.
5. **Living styleguide:** Expose a dev/test-only `/styleguide` route to visually verify tokens, typography, and inventory states.

See [design-system.md](../guides/design-system.md) for the full token and component reference.

## Alternatives Considered

- **Ruby component libraries (ViewComponent / Phlex):** Rejected to stay Vanilla Rails with standard ERB partials and zero extra gem overhead.
- **JS-driven `.dark` class toggling with `localStorage`:** Rejected because client-side storage causes a flash of unstyled/wrong-theme content (FOUC) on initial render and does not sync across devices.
- **External font CDNs (Google Fonts):** Rejected to keep assets self-contained, fast, and offline-friendly in devcontainer/test environments.

## Consequences

- Zero new Ruby gems or JS packages; full compatibility with Turbo 8 morphing and Propshaft.
- Views and Stimulus controllers must use semantic tokens/primitives rather than raw Tailwind color scales, and must respect the Tailwind v4 `hidden` rule (never placing `hidden` on the same element as `flex`/`grid`/`block`/`.btn`/`.panel`).

## Revisit Triggers

- Supporting custom user-defined accent palettes beyond monochrome light/dark.
- Significant UI surface growth making ERB partials hard to maintain without component objects.
