# ADR 0005: Single-Node DigitalOcean Hosting with Kamal 2 and Cloudflare

## Status

Accepted

## Context

The app is a SQLite-backed Rails 8 VTT using the Solid trio, so it needs no Redis/Postgres. The owner wants low, predictable cost (target ~$6/mo, never > ~$10/mo), hosting at `terminal.hardwarerpg.com` (domain managed at Cloudflare), and infrastructure that coding agents can manage end-to-end through CLIs/APIs.

## Decision

1. **Kamal 2** deploys a single Docker container plus `kamal-proxy` to one **DigitalOcean Droplet** (`s-1vcpu-1gb`, `lon1`, $6/mo) with a 2 GB swapfile.
2. **DigitalOcean Container Registry, Starter tier ($0, 500 MB, overage disabled)** holds images. Spending cannot silently grow; pushes fail at the cap. Migration to GHCR is a 3-line `deploy.yml` change.
3. **Cloudflare (free)** serves DNS with the proxy enabled, SSL mode Full; `kamal-proxy` obtains Let's Encrypt certs. Rails runs with `assume_ssl`, `force_ssl`, and a locked `config.hosts`.
4. **Single node, vertical scaling only**, because SQLite lives on a local Docker volume.
5. Kamal is run via its Docker image (`bin/kamal-docker`) so deploys don't depend on host Ruby.
6. Secrets stay out of git: env var / git-ignored `.env.deploy`; `.kamal/secrets` only references them.

Operational details are in [docs/guides/hosting-and-deployment.md](../guides/hosting-and-deployment.md).

## Consequences

- Predictable ~$6/mo bill; no paid add-ons enabled.
- Brief rolling deploys with zero downtime via `kamal-proxy`.
- No horizontal scaling and a single point of failure; **off-server SQLite backups are not yet implemented** and should be added (e.g. Litestream to R2).
- 500 MB registry cap may require periodic garbage collection or a move to GHCR.
