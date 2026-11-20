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
  - Use native browser APIs (`draggable`, HTML5 Drag-and-Drop, `<details>`, `<dialog>`).
  - For high-frequency interactions like drag-and-drop, apply **Optimistic UI updates** immediately on drop and capture a `rollback()` function to revert the DOM + show an error toast if the server rejects the mutation (see `app/javascript/controllers/inventory_drag_controller.js`).

---

## 3. Tailwind CSS v4 Rules & Gotchas

We use `tailwindcss-rails` (standalone CLI binary — zero Node.js dependency).

- **Never combine `hidden` with `flex`, `inline-flex`, `grid`, or `block` on the same HTML element.**
  In Tailwind CSS v4, `.inline-flex` is emitted *after* `.hidden` in the cascade and overrides `display: none`. Always put `class="hidden"` on a dedicated wrapper `<div>` with no competing display utility, and put `flex` / `inline-flex` on the inner element.
- **Rebuild check:** In development, `bin/dev` runs `tailwindcss:watch`. If new utility classes don't appear, run `bin/rails tailwindcss:build` inside the devcontainer.

---

## 4. Testing with Minitest & Fixtures

- Use **Minitest** (Rails default) — do not add RSpec or FactoryBot.
- Write focused unit tests on rich domain models (`test/models/`) and integration tests on RESTful controllers (`test/controllers/`).
- Build and maintain realistic fixtures in `test/fixtures/` as the domain grows.
