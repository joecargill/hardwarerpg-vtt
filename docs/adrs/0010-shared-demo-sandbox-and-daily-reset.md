# ADR 0010: Shared Demo Sandbox and Daily 00:00 UTC Reset

- **Status:** Accepted
- **Date:** 2026-12-22

## Context

Visitors arriving at Hardware RPG VTT should be able to explore the app immediately without creating an account or requiring outbound transactional email. Production runs on a single DigitalOcean Droplet with SQLite and Solid Queue embedded inside Puma (`SOLID_QUEUE_IN_PUMA=true`), with UTC as the default Rails time zone.

## Decision

We chose a **single shared Player demo sandbox (`DemoSandbox`) isolated by `demo` flags and reset daily at `00:00 UTC`**:

1. **Single shared Player demo account (`DemoSandbox`):** Clicking **Try Live Demo** posts to `DemoSessionsController#create`, ensuring the sandbox exists and signing the visitor in as a **Player** (not Game Master) with a pre-seeded demo party, characters, shared containers, and a trashed item. Using the Player role prevents visitors from deleting characters, emptying trash, renaming the party, or generating invite links.
2. **Database-level `demo` isolation (`users.demo`, `parties.demo`):** `DemoSandbox.reset!` destroys only `Party.where(demo: true)`, clears sessions for `User.where(demo: true)`, and re-seeds the sandbox inside a transaction—leaving all real user accounts, parties, characters, and sessions untouched.
3. **Daily `00:00 UTC` reset via Solid Queue:** `ResetDemoSandboxJob` runs on a recurring `0 0 * * * UTC` schedule inside Puma via Solid Queue with zero extra infrastructure.
4. **Strict isolation & `DEMO_MODE` kill switch:** Demo users cannot sign in with passwords, reset/update passwords, edit profile/theme, create parties, or join real parties; real users cannot join `demo: true` parties. `DEMO_MODE` toggles both the UI entry point and the scheduled reset job.

See [hosting-and-deployment.md](../guides/hosting-and-deployment.md) for deployment and Solid Queue configuration.

## Alternatives Considered

- **Ephemeral per-visitor demo databases or parties:** Rejected to avoid unbounded SQLite row/DB growth from crawlers or repeat visitors and extra session cleanup complexity.
- **Static read-only preview:** Rejected because visitors need to test Tap-to-Move, equipping armor, installing cyberware, and live Turbo morphing.
- **External cron or separate worker container:** Rejected to stay within the single-container ~$6/mo DigitalOcean budget.

## Consequences

- Simultaneous demo visitors share the same Player account and see live Turbo 8 morphing updates from each other until `00:00 UTC`.
- Clearing demo sessions during `DemoSandbox.reset!` prevents visitors from hitting 404s on deleted party IDs after midnight; clicking **Try Live Demo** again signs them into the freshly seeded party.

## Revisit Triggers

- Demo traffic growing high enough that simultaneous visitors noticeably disrupt each other's exploration.
- Demand for an interactive Game Master demo mode.
