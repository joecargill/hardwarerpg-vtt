# Contributing to Hardware RPG VTT

Welcome! Before making code or architecture changes, read [AGENTS.md](AGENTS.md) and the relevant guides under [docs/guides/](docs/guides/) for the project's **37signals Vanilla Rails** conventions and non-negotiable invariants.

---

## Commit Messages

Every commit in this repository **MUST** follow the [Conventional Commits v1.0.0 specification](https://www.conventionalcommits.org/en/v1.0.0/#specification).

### Structure

```text
<type>[optional scope][!]: <description>

[optional body]

[optional footer(s)]
```

- **Header (`<type>[optional scope][!]: <description>`)**:
  - Lowercase `type` from the allowed list below.
  - Optional lowercase `(scope)` identifying the affected area (for example, `(inventory)` or `(auth)`).
  - Optional `!` immediately before `:` to indicate a breaking change.
  - Colon followed by a single space (`: `) and a short, imperative description in lowercase (where appropriate) with **no trailing period**.
- **Body**: Optional detailed explanation of *what* and *why* (separated from the header by **one blank line**).
- **Footers**: Optional git-trailer-style footers after **one blank line** (e.g., `BREAKING CHANGE: <description>`, `Refs: #123`).

### Allowed Types

| Type | When to use |
| :--- | :--- |
| `feat` | A new user-facing or domain feature (correlates with `MINOR` in SemVer) |
| `fix` | A bug fix (correlates with `PATCH` in SemVer) |
| `docs` | Documentation-only changes (`AGENTS.md`, `CONTRIBUTING.md`, guides, ADRs) |
| `style` | Formatting, whitespace, or visual/CSS polish with no functional behavior change |
| `refactor` | Code restructuring that neither fixes a bug nor adds a feature |
| `perf` | A change that improves performance |
| `test` | Adding missing tests or updating existing tests |
| `build` | Changes affecting the build system, Dockerfile, or dependencies (`Gemfile`, `importmap`) |
| `ci` | Changes to CI configuration files and scripts (`.github/workflows/`) |
| `chore` | Maintenance, tooling, devcontainer, deployment config, seeds, or git hooks |
| `revert` | Reverts a previous commit |

### Common Project Scopes

Use concise, lowercase scopes matching the domain or area:

- `inventory` — containers, slots, items, bulky items, petty items, conditions, trash, gold
- `characters` — character sheet, stats, Stamina, traits, assignments
- `ui` — views, design system, CSS tokens, theming, and Stimulus UI controllers
- `demo` — shared demo sandbox and scheduled reset job
- `auth` — sessions, registrations, passwords, party invites, roles
- `users` — user profiles and display names
- `mail` — mailers, Mailpit, SMTP configuration
- `test` — test helpers, fixtures, and system/CI test setup
- `deps` — gem and CI action dependency updates (matches Dependabot)
- `deploy` — Kamal configuration, `bin/kamal-docker`, production config
- `devcontainer` — `.devcontainer/` setup and local Traefik routing
- `agents` — `AGENTS.md` and AI/developer workflow instructions
- `adr` — Architecture Decision Records in `docs/adrs/`
- `seeds` — `db/seeds.rb`
- `git` — `.githooks/` and repository git tooling
- `repo` — repository templates and configuration (`.github/` templates, `dependabot.yml`)
- `contributing` — `CONTRIBUTING.md`

### Breaking Changes

Indicate breaking changes per [Conventional Commits v1.0.0](https://www.conventionalcommits.org/en/v1.0.0/#specification) by appending `!` before `:` and/or adding a `BREAKING CHANGE:` footer:

```text
feat(auth)!: require verified email before joining a party

BREAKING CHANGE: existing unverified invite links must be re-issued after migration.
```

### Examples

**Good:**

```text
feat(inventory): add 2-slot bulky items and automatic slot reorganization
fix(inventory): preserve open inline edit forms across Turbo 8 morphs
docs(adr): record item traits and modal editor architecture
chore(git): add Conventional Commits v1.0.0 commit-msg hook
```

**Bad:**

```text
Add item tags                          # missing type and colon-space prefix
feat:no space after colon              # missing space after colon
feat(): empty scope                    # empty scope is invalid
FEAT(auth): capitalize type            # type must be lowercase
fix(auth): fix login bug.              # trailing period in header description
```

---

## Git Hooks

A zero-dependency POSIX `commit-msg` hook lives in [.githooks/commit-msg](.githooks/commit-msg) and validates every commit message against the Conventional Commits v1.0.0 header and blank-line separator rules.

- `bin/setup` enables it automatically when setting up a local clone.
- To enable it manually in an existing working tree, run:

```sh
git config --local core.hooksPath .githooks
```

---

## Pull Requests

### PR Title Format

Pull request titles **MUST** follow the same Conventional Commits v1.0.0 header format as commit messages:

```text
<type>[optional scope][!]: <description>
```

- Use a lowercase `type` from [Allowed Types](#allowed-types) and an optional lowercase `(scope)` from [Common Project Scopes](#common-project-scopes).
- Write a short, imperative description with **no trailing period**.
- Examples:
  - `feat(characters): add editable traits and bonds`
  - `fix(inventory): fix bulky cyberware swap and in-memory slot rollback`
  - `refactor(ui): split item dialog into focused Stimulus controllers`
  - `docs(adr): establish ADR lifecycle and rebuild baseline ADRs`
  - `test: add basic Capybara CI smoke tests`

### Workflow

- Branch off `main` (direct pushes to `main` are blocked by branch protection rules).
- **Optional — Issue status:** When starting work on a tracked GitHub issue, move its native issue status to `"In progress"` if it isn't already:
  ```sh
  # Check current status
  gh api repos/<owner>/<repo>/issues/<number> --jq '.status.name'

  # Move to "In progress"
  gh api -X PATCH repos/<owner>/<repo>/issues/<number> -F status="In progress"
  ```
  This uses GitHub's native Issue Statuses API (`repo` scope / Issues write access — no `project` scope required). Not every contributor or agent has permissions configured to manage statuses, so this step is optional: if an agent finds the issue isn't `"In progress"` and cannot update it (or hasn't been granted permission), it should inform the user and note that it can update the status if given access.
- Fill out [.github/pull_request_template.md](.github/pull_request_template.md) and link resolved issues with `Closes #N` when applicable.
- Ensure all CI checks (`scan_ruby`, `lint`, `test`, `system-test`) pass before merging.

---

## Quality Bar Before Committing

Before committing code changes, run the full verification suite inside the `rails-app` container (see [AGENTS.md](AGENTS.md)):

- `bin/rails test` passes with `0` failures and `0` errors.
- `bin/rubocop` reports `0` offenses.
- `bin/brakeman --no-pager -q` reports `0` security warnings.
- Significant architectural changes include a new numbered ADR in `docs/adrs/NNNN-short-title.md` (see [docs/adrs/README.md](docs/adrs/README.md) and [docs/adrs/0000-template.md](docs/adrs/0000-template.md)).
- Commit logical, self-contained chunks rather than letting large multi-feature diffs accumulate.
