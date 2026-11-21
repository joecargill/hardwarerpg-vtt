# ADR 0006: Rails 8 Built-In Authentication, Per-Party Roles, Invites, and Action Mailer Setup

## Status

Accepted

## Context

Hardware RPG VTT initially operated without user accounts, routing directly to a shared default `Party`. To support multiple campaigns and collaborative play:
- Users need email + password accounts with self-serve sign-up and forgotten-password resets.
- Roles (`game_master` vs `player`) must be scoped **per Party**, so a single user can run one campaign as a Game Master while playing a character in another.
- Players own or adopt `Character` records inside a party, whereas Game Masters always create unassigned characters (typically NPCs or pre-generated characters ready for adoption).
- Tabletop groups frequently coordinate openly, so any party member must remain able to inspect and manipulate inventories, gold, and stats across all characters in the party without ownership locks.
- Local development needs a visual SMTP mock server without adding Ruby gem dependencies, while production should stay safe to deploy without outbound email credentials until Cloudflare Email Sending is turned on.

## Decision

1. **Rails 8 Built-In Authentication (`bin/rails generate authentication`):**
   - Uses `User` (`has_secure_password` with `bcrypt`), `Session` (multi-device session tracking + `ApplicationCable::Connection` verification), `Current` attributes, `Authentication` controller concern, and `PasswordsMailer` using signed expiring tokens (`generates_token_for :password_reset`).
   - Added thin RESTful `RegistrationsController` for account sign-up while keeping 100% of authentication code inside `app/` and zero heavy auth gems like Devise.

2. **Per-Party Roles via `PartyMembership` (`party_id`, `user_id`, `role`):**
   - Creating a `Party` atomically creates a `game_master` `PartyMembership` for `Current.user` (`Party.create_with_game_master`).
   - Joining via a `PartyInvite` link creates a `player` `PartyMembership` (or preserves an existing membership without downgrading a GM).

3. **Nullable Character Ownership & Collaborative Party Interaction:**
   - `Character` adds an optional `belongs_to :user` (`ON DELETE SET NULL`), validated so assigned users must be `player` members of that `party`.
   - `Party#build_character_for(user:, ...)` assigns the new character to `user` for players, and always leaves `user: nil` for game masters.
   - `Character#adopt_by!(user)` allows a player in the party to claim an unassigned character; `Character#unassign!` releases it back to unassigned.
   - Authorization scopes HTTP access strictly to the user's joined parties (`Current.user.parties`, `accessible_characters`, `accessible_containers`, `accessible_items`), while leaving all intra-party inventory, stat, gold, and fatigue actions open to every party member.

4. **Shareable Single-Active Party Invite URLs (`PartyInvite`):**
   - Game Masters can generate, copy, regenerate, or revoke an invite token (`has_secure_token :token`).
   - A SQLite partial unique index on `party_id WHERE revoked_at IS NULL` guarantees at most one active invite URL per party.
   - Visiting `/invites/:token` while signed out saves the invite URL in `session[:return_to_after_authenticating]`, returning the user directly to the invite acceptance screen after sign-in or sign-up.

5. **Email & Mailpit:**
   - Development runs `axllent/mailpit` in `.devcontainer/compose.yaml`, routed through Traefik at `http://hardwarerpg-mail.localhost` and targeted unambiguously via the `hardwarerpg-mailpit` Docker alias on port `1025`.
   - Production configures `smtp.mx.cloudflare.net` (port `465`, implicit TLS, username `api_token`) conditionally whenever `SMTP_PASSWORD` (or `credentials.smtp.password`) is present, defaulting cleanly to `perform_deliveries = false` until activated.

## Consequences

- No external auth gems or SaaS email accounts are required to develop or deploy immediately.
- Upgrading from local Mailpit to Cloudflare Email Sending requires only setting `SMTP_PASSWORD` (a Cloudflare API token with `Email Sending: Edit`) in Kamal secrets after onboarding `hardwarerpg.com` in Cloudflare Email Service.
