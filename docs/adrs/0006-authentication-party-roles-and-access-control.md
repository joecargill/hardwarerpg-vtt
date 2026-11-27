# ADR 0006: Rails 8 Built-In Authentication, Per-Party Roles, Invites, and Access Control

## Status

Accepted

## Context

Hardware RPG VTT supports multiple campaigns where a single user can be a Game Master in one party and a Player in another. We need email + password authentication without heavy external gems, per-party role boundaries (`game_master` vs `player`), safe read-only boundaries around other players' characters, and GM-only party administration—alongside local Mailpit development email and optional Cloudflare Email Sending in production.

## Decision

1. **Rails 8 Built-In Authentication & Profile Settings:**
   - Uses `User` (`has_secure_password`, `name`, `theme`, `demo`), `Session` (multi-device tracking + Action Cable auth), `Current`, `Authentication`, `RegistrationsController`, `PasswordsController`, and `PasswordsMailer` (`generates_token_for :password_reset`) with zero external auth gems.
   - `ProfilesController` (`edit`/`update`) lets users update their display name and `theme`, redirecting back to the previous screen (`session[:profile_return_to]`, validated as a safe local path) on save.

2. **Per-Party Roles (`PartyMembership`) & Nullable Character Ownership:**
   - `PartyMembership` (`party_id`, `user_id`, `role` in `"game_master"` / `"player"`) enforces one role per user per party. `Party.create_with_game_master` assigns the creator as `game_master`.
   - `Character` has an optional `belongs_to :user` (`ON DELETE SET NULL`), validated so assigned users must be `player` members of that `party`.
   - `Party#build_character_for` assigns new characters to `Current.user` for Players and leaves `user: nil` for Game Masters. Players can claim unassigned characters (`Character#adopt_by!`, right-aligned **Adopt Character** on the Character view) and release their own (`Character#unassign!`).

3. **Party-Scoped Visibility & Role-Based Modification Rules (`manageable_by?`):**
   - All queries scope strictly to joined parties (`Current.user.parties`, `accessible_characters`, `accessible_containers`, `accessible_items`).
   - **Game Masters** have full management access across all characters, shared containers, party settings, and Trash emptying in their party.
   - **Players** can manage their own assigned characters and shared party storage containers (`Container#party_storage?`). Other characters in the party (owned by another player or unassigned) are **read-only** (preserving identical layout heights/spacing when buttons are hidden), with two intentional exceptions:
     1. Players can move active items **into** another character's pack into the next available slot (`Items::MovesController#update`).
     2. Players can take trashed items out of Party Trash into their own assigned character's pack or shared party storage (`Item#restore!(for_user:)`, `Item#move_destinations(for_user:)`).

4. **GM Party Management (`Manage Party`) vs. Player Read-Only (`View Party`):**
   - `Parties::ManagementsController#show` (`GET /parties/:party_id/management`) renders inside the modal dialog for both roles: Game Masters see **Manage Party** (rename party via `PartiesController#update`, remove players via `Parties::MembershipsController#destroy` -> `Party#remove_player!` which unassigns their characters, and delete characters via `CharactersController#destroy` with `require_game_master`), while Players see a read-only **View Party** modal.

5. **Single-Active Invites & Email:**
   - `PartyInvite` (`has_secure_token :token`) uses a SQLite partial unique index (`WHERE revoked_at IS NULL`) for at most one active invite URL per party and preserves `session[:return_to_after_authenticating]` for signed-out visitors.
   - Development runs `axllent/mailpit` in `.devcontainer/compose.yaml`; production configures `smtp.mx.cloudflare.net` conditionally when `SMTP_PASSWORD` is present.

## Consequences

- Zero external authentication gems or SaaS email dependencies are required to develop or deploy.
- Players cannot accidentally or maliciously alter teammates' stats, Creds, equipment, or cyberware, while still supporting cooperative loot handoffs and shared party storage.
