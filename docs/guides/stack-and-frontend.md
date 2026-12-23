# Vanilla Rails Stack & Frontend Guide

This guide distills 37signals' [A vanilla Rails stack is plenty](https://dev.37signals.com/a-vanilla-rails-stack-is-plenty/) philosophy and documents frontend conventions for **Hardware RPG VTT**.

---

## 1. Dependency Discipline

- **Fight hard before adding Ruby gems.** Keep `Gemfile` as close to the default Rails 8 generated file as possible. Every new gem adds long-term upgrade friction.
- **Fight even harder before adding JavaScript dependencies.** `config/importmap.rb` should contain Turbo, Stimulus, our own app controllers, and little else.
- **No React / Vue / SPA frameworks** and no Node.js/Webpack/esbuild build pipeline (`#nobuild`).
- **No Redis.** Use the Rails 8 Solid trio (`solid_cache`, `solid_queue`, `solid_cable`) backed by SQLite3.
- **Deploy with Kamal 2 + Thruster.** Keep `Dockerfile` and `config/deploy.yml` clean and standard.

---

## 2. Server-Rendered HTML & Hotwire

- **Celebrate server-rendered ERB templates and view helpers.** Keep HTML as the source of truth.
- **Real-time sync via Turbo 8 Morphing + Solid Cable:**
  - `app/views/layouts/application.html.erb` enables `turbo_refreshes_with method: :morph, scroll: :preserve`.
  - `Party` declares `broadcasts_refreshes`; child models declare `belongs_to :party, touch: true`.
  - Prefer page refreshes with morphing over brittle manual Turbo Stream DOM replacements.
- **Stimulus for targeted client-side polish:**
  - Use native browser APIs (`<details>`, `<dialog>`, click/keyboard interactions).
  - For item movement across both desktop and mobile touch screens, we use two-tier **Tap-to-Move** on each item's move handle (`app/javascript/controllers/inventory_move_controller.js`) with **Optimistic UI updates** and automatic `rollback()` + error toast on failure.

---

## 3. Stimulus Controller Conventions

Stimulus controllers run natively via Importmap (`#nobuild`), so use standard ES2022 without transpilation or JSDoc ceremony:

- **Public API vs. `#private` helpers:** Keep **only** Stimulus framework entry points public — lifecycle hooks (`connect`, `disconnect`), `data-action` handlers, Stimulus target/value/outlet callbacks (`*TargetConnected`, `*ValueChanged`), and methods called via Stimulus Outlets. Prefix all internal helpers with native `#private` syntax (`#render`, `#clamp`, `#togglePanel`), ordered below public methods. When binding `#private` methods as DOM event listeners in `connect()`, use arrow wrappers (`this.boundHandleKeydown = (e) => this.#handleKeydown(e)`).
- **Concise top-of-file contract comments (when cross-boundary):** Add a 1–3 line comment at the top of a controller when it has context that `static targets`/`static values` alone don't convey — such as reuse across multiple templates, custom events dispatched (`event:name ({ detail })`), or custom/window events listened to. Skip boilerplate headers on trivial single-action controllers (`clipboard_controller.js`). Do **not** maintain an exhaustive controller inventory table in `docs/` (just as `vanilla-rails-architecture.md` gives illustrative examples rather than duplicating `config/routes.rb`).
- **Inline "why" comments:** Matching [Section 6 of the architecture guide](vanilla-rails-architecture.md#6-code-comments), default to zero narration comments and no divider banners or JSDoc `@param`/`@returns` blocks. Reserve inline comments for load-bearing browser, DOM, or Turbo invariants (e.g., `Escape` stopping propagation inside `<dialog>`, `sync()` not dispatching `stepper:change` to avoid loops, `data-turbo-permanent` during swipe reveal).

```js
// Reusable -/+ stepper for discrete lists or bounded integers.
// Dispatches: stepper:change ({ value }) on decrement/increment (not sync).
export default class extends Controller {
  static targets = ["input", "display", "decrement", "increment"]

  decrement(event) { /* ... */ }

  // Intentionally does not dispatch stepper:change to avoid feedback loops.
  sync() {
    this.#render()
  }

  #render() { /* ... */ }
}
```

---

## 4. Tailwind CSS v4 Rules & Gotchas

We use `tailwindcss-rails` (standalone CLI binary — zero Node.js dependency).

- **Never combine `hidden` with `flex`, `inline-flex`, `grid`, or `block` on the same HTML element.**
  In Tailwind CSS v4, `.inline-flex` is emitted *after* `.hidden` in the cascade and overrides `display: none`. Always put `class="hidden"` on a dedicated wrapper `<div>` with no competing display utility, and put `flex` / `inline-flex` on the inner element.
- **Rebuild check:** In development, `bin/dev` runs `tailwindcss:watch`. If new utility classes don't appear, run `bin/rails tailwindcss:build` inside the devcontainer.

---

## 5. Testing with Minitest & Fixtures

- Use **Minitest** (Rails default) — do not add RSpec or FactoryBot.
- Write focused unit tests on rich domain models (`test/models/`) and integration tests on RESTful controllers (`test/controllers/`).
- Build and maintain realistic fixtures in `test/fixtures/` as the domain grows.
- **Test current behavior and enduring invariants, not the diff.** Do not add negative assertions (`assert_no_match` / `count: 0`) merely to confirm that an old brand name, previous copy, or removed UI element is gone. Reserve negative assertions for ongoing invariants where something reappearing would be a real bug (authorization boundaries, cross-view exclusions, private/hidden fields, or unintended side effects like cookies/emails).
