# ADR 0010: Shared Demo Sandbox and Daily 00:00 UTC Reset

## Status

Accepted

## Context

Visitors arriving at Hardware RPG VTT should be able to explore the app immediately without creating an account or requiring outbound transactional email. The production environment runs on a single DigitalOcean Droplet with SQLite and Solid Queue embedded inside Puma (`SOLID_QUEUE_IN_PUMA=true`), with UTC as the default Rails time zone.

## Decision

1. **Single shared Player demo account (`DemoSandbox`):**
   - `DemoSandbox` (`app/models/demo_sandbox.rb`) manages a dedicated demo sandbox consisting of three `demo: true` users (`demo@hardwarerpg.test`, `demo-gm@hardwarerpg.test`, `demo-teammate@hardwarerpg.test`) and one `demo: true` party (`The Neon Jackals`).
   - Clicking **Try Live Demo** on `/session/new` posts to `DemoSessionsController#create` (`POST /demo_session`), which ensures the sandbox is ready and signs the visitor in as `demo@hardwarerpg.test` — a **Player** (not Game Master) with an owned character (`Tomasz Kowalski`, equipped armor and petty consumables), a read-only teammate (`Naomi Sato`), an adoptable unassigned character (`Elena Vance`, with a sample Wound), shared party containers, and a sample trashed item.
   - Making the shared demo user a Player rather than a Game Master prevents visitors from deleting characters, emptying trash, renaming the party, or generating invite links.

2. **Database-level `demo` isolation (`users.demo`, `parties.demo`):**
   - Both `users` and `parties` carry a `demo` boolean (`default: false, null: false`).
   - `DemoSandbox.reset!` destroys only `Party.where(demo: true)`, clears sessions for `User.where(demo: true)`, and re-seeds the demo sandbox in a transaction, leaving all real user accounts, parties, characters, and sessions untouched.

3. **Daily `00:00 UTC` reset via Solid Queue:**
   - `ResetDemoSandboxJob` (`app/jobs/reset_demo_sandbox_job.rb`) is scheduled in `config/recurring.yml` (`schedule: "0 0 * * * UTC"`) and runs inside Puma via Solid Queue with zero extra infrastructure.

4. **Strict isolation & `DEMO_MODE` kill switch:**
   - Demo users cannot sign in with a password (`SessionsController#create`), trigger password resets or update passwords (`PasswordsController`), edit profile/theme (`ProfilesController#update`), create new parties (`PartiesController#create`), or join real parties via invites (`PartyInvite#accept!`, `PartyInvites::AcceptancesController#create`). Real users likewise cannot join `demo: true` parties.
   - `DEMO_MODE` env var (set to `"true"` in `config/deploy.yml`, defaulting to `true` in development/test) toggles both the UI button/endpoint and the scheduled reset job.

## Consequences

- Simultaneous demo visitors share the same Player account and see live Turbo 8 morphing updates from each other until `00:00 UTC`.
- Clearing demo sessions during `DemoSandbox.reset!` ensures visitors don't hit 404s on deleted party IDs after midnight; clicking **Try Live Demo** again signs them into the freshly seeded party.
