# Architecture Decision Records (ADRs)

This directory holds **Architecture Decision Records** for **Hardware RPG VTT**, following a lightweight **Nygard + MADR** format: Michael Nygard's concise prose and append-only supersession lifecycle combined with MADR's structured metadata (`Date`, `Supersedes`), `Alternatives Considered`, and `Revisit Triggers`.

---

## Status Lifecycle

```text
Proposed ──▶ Accepted ──┬──▶ Superseded by [ADR NNNN](NNNN-short-title.md)
                        └──▶ Deprecated
```

- **Proposed:** Under discussion in a PR or design review; not yet in force.
- **Accepted:** Active architectural decision currently governing the codebase.
- **Superseded by ADR NNNN:** Replaced by a newer decision. Historical reasoning remains intact, with a link to the replacement.
- **Deprecated:** Retired without a direct replacement (for example, the underlying feature was removed).

---

## Rules for Creating, Superseding, and Amending ADRs

1. **Start from the template:** Copy [0000-template.md](0000-template.md) to the next sequential zero-padded filename (`NNNN-short-title.md`).
2. **Immutability after acceptance (`0011+` onward):** Once an ADR is `Accepted`, do not silently rewrite or delete its historical reasoning. *(Note: ADRs `0001`–`0010` were rebuilt as a clean baseline on `2026-12-22` to establish this lifecycle.)*
3. **Superseding an ADR:**
   - Create the new ADR with `` - **Supersedes:** [ADR NNNN](NNNN-short-title.md) `` in its metadata header.
   - In the old ADR, update *only* the `Status` line to `` Superseded by [ADR XXXX](XXXX-short-title.md) `` and add a short blockquote callout at the top explaining why.
   - Update the status in the index table below.
4. **Deprecating an ADR:** Update `Status` to `Deprecated`, add a short blockquote callout at the top explaining why it no longer applies, and update the index table below.
5. **Permitted in-place edits:** Fixing typos, broken relative links, or adding a `Superseded by` / `Deprecated` notice does not require a new ADR.

---

## Role Split: `docs/guides/` vs. `docs/adrs/`

| Location | Question Answered | Update Cadence |
| :--- | :--- | :--- |
| [docs/guides/](../guides/) | **"How does the system work today?"** (exact models, controllers, routes, ruleset mechanics, CSS tokens, ops) | Living reference — updated whenever code changes. |
| `docs/adrs/` | **"Why did we choose X over Y, and when should we revisit?"** (tradeoffs, rejected alternatives, revisit triggers) | Durable decision log — avoid volatile method, controller, or seed inventories inside ADRs. |

---

## ADR Index

| ADR | Title | Status | Date |
| :--- | :--- | :--- | :--- |
| [0001](0001-relational-inventory-and-polymorphic-containers.md) | Relational Inventory & Polymorphic Containers | Accepted | 2026-12-22 |
| [0002](0002-rich-models-and-concerns-over-service-objects.md) | Rich Models, Concerns, and CRUD Controllers Over Service Objects | Accepted | 2026-12-22 |
| [0003](0003-soft-delete-trash-and-atomic-slot-swapping.md) | Soft-Delete Trash, Partial Unique Indexes, and Atomic Slot Swapping | Accepted | 2026-12-22 |
| [0004](0004-turbo-morphing-and-touch-first-stimulus-ui.md) | Turbo 8 Page Refreshes with Morphing & Touch-First Stimulus UI | Accepted | 2026-12-22 |
| [0005](0005-digitalocean-kamal-cloudflare-hosting.md) | Single-Node DigitalOcean Hosting with Kamal 2 and Cloudflare | Accepted | 2026-12-22 |
| [0006](0006-authentication-party-roles-and-access-control.md) | Rails 8 Built-In Authentication, Per-Party Roles, and Access Control | Accepted | 2026-12-22 |
| [0007](0007-hardware-rpg-characters-stats-conditions-and-creation.md) | Hardware RPG Characters, Stats, Conditions, and Editable Creation | Accepted | 2026-12-22 |
| [0008](0008-item-categories-cyberware-catalog-and-modal-editor.md) | Item Categories, Multi-Subtype Cyberware, Catalog, and View-First Modal Editor | Accepted | 2026-12-22 |
| [0009](0009-css-first-design-system-and-theming.md) | CSS-First Design System and Native Light/Dark Theming | Accepted | 2026-12-22 |
| [0010](0010-shared-demo-sandbox-and-daily-reset.md) | Shared Demo Sandbox and Daily 00:00 UTC Reset | Accepted | 2026-12-22 |
| [0011](0011-ghcr-and-github-actions-automated-deploys.md) | GHCR and GitHub Actions Automated Deploys | Accepted | 2026-12-24 |
| [0012](0012-item-attribute-modifiers-and-cyberware-ctl-costs.md) | Item Attribute Modifiers and Cyberware Max CTL Costs | Accepted | 2026-12-25 |
