# ADR 0005: Single-Node DigitalOcean Hosting with Kamal 2 and Cloudflare

- **Status:** Accepted
- **Date:** 2026-12-22

## Context

The app is a SQLite-backed Rails 8 VTT using the Solid trio, so it needs no Redis or Postgres. The owner wants low, predictable cost (target ~$6/mo, never > ~$10/mo), hosting at `terminal.hardwarerpg.com` (domain managed at Cloudflare), and infrastructure that coding agents can manage end-to-end through CLIs and APIs.

## Decision

We chose **single-node DigitalOcean hosting deployed with Kamal 2 behind Cloudflare**:

1. **Kamal 2** deploys a single Docker container plus `kamal-proxy` to one **DigitalOcean Droplet** (`s-1vcpu-1gb`, `lon1`, $6/mo) with a 2 GB swapfile.
2. **DigitalOcean Container Registry, Starter tier ($0, 500 MB, overage disabled)** holds images so spending cannot silently grow.
3. **Cloudflare (free)** serves proxied DNS with SSL mode Full; `kamal-proxy` obtains Let's Encrypt certs, and Rails runs with `assume_ssl`, `force_ssl`, and a locked `config.hosts`.
4. **Single-node, vertical scaling only**, because SQLite lives on a local Docker volume.
5. Kamal runs via its Docker image (`bin/kamal-docker`) so deploys do not depend on host Ruby, and secrets stay out of git (`.kamal/secrets` reads env vars / git-ignored `.env.deploy`).

Operational details live in [hosting-and-deployment.md](../guides/hosting-and-deployment.md).

## Alternatives Considered

- **Managed PaaS (Fly.io, Render, Heroku):** Rejected to keep costs predictable at ~$6/mo without managed DB add-ons or sleeping-instance tradeoffs.
- **Multi-node setup with managed Postgres + Redis:** Rejected as unnecessary complexity and cost given SQLite + Solid trio handles the app's scale on a single node.
- **Paid DOCR tier ($5/mo) or GHCR upfront:** Rejected to stay at $0 registry cost while keeping a 3-line migration path to GHCR open.

## Consequences

- Predictable ~$6/mo bill with no paid add-ons enabled.
- Brief rolling deploys with zero downtime via `kamal-proxy`.
- Single point of failure with no horizontal scaling; **off-server SQLite backups are not yet implemented**.
- The 500 MB registry cap requires periodic garbage collection or a future move to GHCR.

## Revisit Triggers

- Storing real campaign data that requires automated off-server SQLite backups (e.g., Litestream to Cloudflare R2).
- Exceeding single-node CPU or RAM capacity.
- Hitting the 500 MB DOCR cap frequently enough to warrant switching to GHCR.
- Budget changes allowing multi-node or managed services.
