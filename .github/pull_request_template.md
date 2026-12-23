## Summary

<!-- Briefly describe what this PR changes and why. -->

### Related Issues

<!-- Link any related or resolved issue(s), e.g., "Closes #13" (repeat the keyword for multiple issues, e.g., "Closes #13, Closes #14"). Remove this section if not applicable. -->

## Changes

- 

## Verification

Run inside the `rails-app` devcontainer (`docker compose -f .devcontainer/compose.yaml exec rails-app bash -c "cd /workspaces/hardwarerpg-vtt && ..."`):

- [ ] `bin/rails test` — 0 failures, 0 errors
- [ ] `bin/rubocop` — 0 offenses
- [ ] `bin/brakeman --no-pager -q` — 0 security warnings
- [ ] `bin/rails test:system` — passes (if UI, views, or Stimulus controllers changed)

## Checklist

- [ ] Follows Vanilla Rails invariants in `AGENTS.md` (no `app/services/`, RESTful CRUD controllers, minimal gems/importmap dependencies, Turbo 8 morphing)
- [ ] Follows Design System & Tailwind v4 rules (`docs/guides/design-system.md`: semantic tokens only, no raw Tailwind color scales, no `hidden` + display utility collisions, icons in `IconHelper`)
- [ ] Commit messages follow Conventional Commits v1.0.0 (`CONTRIBUTING.md`) using `dev@joecargill.net`
- [ ] Relevant guides (`docs/guides/`) and/or ADRs (`docs/adrs/`) updated if architecture or behavior changed
- [ ] Linked related GitHub Issue(s) (e.g., `Closes #N`) if applicable
