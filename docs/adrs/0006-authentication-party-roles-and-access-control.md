# ADR 0006: Rails 8 Built-In Authentication, Per-Party Roles, and Access Control

- **Status:** Accepted
- **Date:** 2026-12-22

## Context

Hardware RPG VTT supports multiple campaigns where a single user can be a Game Master in one party and a Player in another. We need email + password authentication without heavy external gems, per-party role boundaries (`game_master` vs `player`), safe read-only boundaries around other players' characters, and GM-only party administration—alongside local Mailpit development email and optional Cloudflare Email Sending in production.

## Decision

We chose **Rails 8 built-in authentication, per-party `PartyMembership` roles, and model-level access boundaries**:

1. **Rails 8 built-in authentication:** Uses `User` (`has_secure_password`), `Session` (multi-device tracking + Action Cable auth), `Current`, and signed password-reset tokens with zero external auth gems.
2. **Per-party roles (`PartyMembership`) & nullable character ownership:** `PartyMembership` enforces one role (`"game_master"` or `"player"`) per user per party. `Character` has an optional `belongs_to :user` (`ON DELETE SET NULL`), validated so assigned users must be `player` members of that `party`. Game Masters create unassigned characters (`user: nil`), while Players create characters assigned to themselves and can adopt/release unassigned characters.
3. **Party-scoped visibility & cooperative exceptions:** All queries scope strictly to joined parties. Game Masters manage all characters, shared storage, party settings, and Trash emptying. Players manage their own assigned characters and shared party storage; other characters in the party are read-only except that Players may move active items *into* another character's pack (next available slot) and retrieve trashed items into their own character's pack or shared storage.
4. **GM vs. Player party modal:** `Parties::ManagementsController#show` renders **Manage Party** (rename, remove players, delete characters) for Game Masters and a read-only **View Party** view for Players.
5. **Single-active invites & email:** `PartyInvite` uses a SQLite partial unique index (`WHERE revoked_at IS NULL`) for at most one active invite URL per party. Development uses `axllent/mailpit`; production configures Cloudflare Email Sending conditionally when `SMTP_PASSWORD` is present.

See [domain-model.md](../guides/domain-model.md) and [hosting-and-deployment.md](../guides/hosting-and-deployment.md) for current role rules and email configuration.

## Alternatives Considered

- **Devise or other third-party authentication gems:** Rejected because Rails 8's generated authentication covers sessions, password resets, and Action Cable auth cleanly with full ownership and zero gem lock-in.
- **Global user roles instead of per-party roles:** Rejected because the same person routinely GMs one campaign and plays in another.
- **External authorization gems (Pundit, CanCanCan):** Rejected because simple `manageable_by?` and `accessible_*` scopes on `User` and domain models keep permissions transparent and close to the data.
- **Paid transactional email SaaS upfront:** Rejected to keep baseline hosting at ~$6/mo using Mailpit locally and Cloudflare Email Sending when needed.

## Consequences

- Zero external authentication gems or SaaS email dependencies are required to develop or deploy.
- Players cannot accidentally or maliciously alter teammates' stats, Creds, equipment, or cyberware, while still supporting cooperative loot handoffs and shared party storage.

## Revisit Triggers

- Requirements for OAuth/SSO or passkeys.
- Multi-tier permission roles (e.g., co-GM, spectator) outgrowing `manageable_by?`.
- Guaranteed production transactional email volume requiring dedicated deliverability management.
