# ADR 0011: GHCR and GitHub Actions Automated Deploys

- **Status:** Accepted
- **Date:** 2026-12-24

## Context

In [ADR 0005](0005-digitalocean-kamal-cloudflare-hosting.md), we started on DigitalOcean Container Registry (DOCR) Starter ($0, 500 MB storage cap, 500 MB/month outbound transfer cap, overage disabled) to avoid a $5/month DOCR Basic bill. Because a single compressed Rails image is ~232 MiB, every two deploys pushed usage near 465 MiB and required manual tag deletion plus a ~10–15 minute read-only DOCR garbage-collection pause.

Once `joecargill/hardwarerpg-vtt` became a public GitHub repository, we hit ADR 0005's DOCR revisit trigger and wanted automated deployments on merge to `main` without paying for a larger registry or hitting storage/bandwidth caps.

## Decision

We chose **GitHub Container Registry (`ghcr.io/joecargill/hardwarerpg-vtt`)** paired with **GitHub Actions (`.github/workflows/deploy.yml`)**, extending [ADR 0005](0005-digitalocean-kamal-cloudflare-hosting.md):

1. **GHCR public container package ($0, unlimited):** `config/deploy.yml` pushes to `ghcr.io/joecargill/hardwarerpg-vtt`, and `Dockerfile` labels `org.opencontainers.image.source` to link the package to the repository. Public packages on `ghcr.io` have unlimited storage and bandwidth, and pulling images into the DigitalOcean Droplet is free unmetered inbound traffic.
2. **Automated `main` deploys + manual dispatch:** `.github/workflows/deploy.yml` runs on `push` to `main` (ignoring `docs/**`, `**.md`, and non-deploy `.github/` templates) and on `workflow_dispatch`, serialized via `concurrency: { group: production-deploy, cancel-in-progress: false }`. It never triggers on `pull_request` so external PRs on the public repo cannot access deploy secrets.
3. **Minimal secrets & pinned host key:** CI authenticates to `ghcr.io` with the built-in `GITHUB_TOKEN` (`packages: write`) and only needs two repository secrets (`RAILS_MASTER_KEY`, `SSH_PRIVATE_KEY`), with the Droplet's `ed25519` host key pinned in `known_hosts`.
4. **Droplet disk hygiene:** `retain_containers: 3` in `config/deploy.yml` keeps Kamal's automatic post-deploy pruning lean on the 25 GB Droplet.

Operational details live in [hosting-and-deployment.md](../guides/hosting-and-deployment.md).

## Alternatives Considered

- **Stay on DOCR Starter with automated GC in CI:** Rejected because every deploy would block ~10–15 minutes in a read-only GC wait, still hit the 500 MB monthly transfer cap on frequent deploys, and fail whenever a base-image security rebuild pushes two concurrent images past 500 MB.
- **Upgrade to DOCR Basic ($5/month, 5 GB):** Rejected because it nearly doubles the $6/month hosting budget while `ghcr.io` provides unlimited public storage/bandwidth at $0.
- **Trigger deploy via `workflow_run` after `CI`:** Rejected as unnecessary complexity because branch protection already requires `scan_ruby`, `lint`, `test`, and `system-test` to pass on PRs before merging to `main`.

## Consequences

- **One-time package visibility step:** The `hardwarerpg-vtt` GHCR package must be set to **Public** once after its first push so storage and bandwidth remain free and unlimited (`.dockerignore` ensures no secrets or keys are ever copied into the image).
- **Zero manual pre-deploy registry GC:** Automated deploys no longer require deleting old registry tags or waiting on DOCR GC, and the legacy `hardwarerpg` DOCR registry can be deleted once GHCR is live.
- **Droplet outbound bandwidth (1 TB/month) remains unchanged:** Only player-facing traffic counts toward DigitalOcean's 1 TB/month outbound allowance.

## Revisit Triggers

- Making the repository or container image private (which subjects `ghcr.io` to private package storage/transfer limits).
- Moving to multi-node hosting or adding off-server database backups/restore orchestration to the deploy pipeline.
