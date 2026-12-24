# Hosting & Deployment Guide

Production runs at **https://terminal.hardwarerpg.com**, deployed with **Kamal 2** to a single DigitalOcean Droplet via GitHub Actions and GHCR. See [ADR 0005](../adrs/0005-digitalocean-kamal-cloudflare-hosting.md) and [ADR 0011](../adrs/0011-ghcr-and-github-actions-automated-deploys.md) for the rationale.

> **No secrets live in this repo or this doc.** API tokens are supplied via environment variables / a git-ignored file. Never commit them.

## Infrastructure Inventory

| Component | Value |
| :--- | :--- |
| Provider | DigitalOcean (team "My Team", account `dev@joecargill.net`) |
| Droplet | name `hardwarerpg-vtt`, id `621681897`, slug `s-1vcpu-1gb` (1 vCPU / 1 GB / 25 GB), region `lon1`, Ubuntu 24.04, tag `hardwarerpg` |
| Public IP | `157.245.44.76` (plain Droplet IP — not a Reserved IP) |
| Cost | **$6/mo** target. Backups, IPv6, load balancers, managed DBs are intentionally **off**. Do not exceed ~$10/mo. |
| Swap | 2 GB `/swapfile` (swappiness 10), created via cloud-init at provisioning |
| Registry | GitHub Container Registry (`ghcr.io`), **Public package ($0)** — unlimited storage & bandwidth; pulls into DO Droplet are unmetered inbound traffic |
| Image | `ghcr.io/joecargill/hardwarerpg-vtt` (`retain_containers: 3` on Droplet) |
| DNS / CDN | Cloudflare (free plan), zone `hardwarerpg.com` (id `6d3caddf75fb0d55214fd541a9b93151`), `A terminal -> 157.245.44.76`, **proxied (orange cloud)**, SSL mode **Full** |
| TLS | Let's Encrypt via `kamal-proxy` (`proxy.ssl: true`) + Cloudflare edge cert |
| DO SSH key | name `kamal-hardwarerpg`, fingerprint `4a:ef:49:b3:e8:cd:8f:36:25:12:9e:2d:01:b8:75:4a` |
| Local SSH key | `~/.ssh/hardwarerpg_deploy` (+ `.pub`) on the owner's Mac. Server login is `root`. |

## Where Configuration Lives

- [`config/deploy.yml`](../../config/deploy.yml) — Kamal config (server IP, `ghcr.io` registry, `retain_containers: 3`, proxy host, ssh key, volume).
- [`.github/workflows/deploy.yml`](../../.github/workflows/deploy.yml) — Automated Kamal deploy workflow on `push` to `main` (ignoring docs/templates) and `workflow_dispatch`.
- [`.kamal/secrets`](../../.kamal/secrets) — safe-for-git; reads `RAILS_MASTER_KEY` from ENV (CI) or `config/master.key` (local), and `KAMAL_REGISTRY_PASSWORD` from ENV.
- [`config/environments/production.rb`](../../config/environments/production.rb) — `assume_ssl`, `force_ssl` (health check `/up` excluded), `config.hosts = ["terminal.hardwarerpg.com"]`, mailer host.
- [`bin/kamal-docker`](../../bin/kamal-docker) — runs Kamal from its Docker image locally (host Ruby isn't configured for this project; `bin/kamal` may fail with "No version is set for command ruby").

## Credentials (what an agent needs, and where it comes from)

| Secret | Purpose | How supplied |
| :--- | :--- | :--- |
| `GITHUB_TOKEN` (CI) / GitHub PAT (`write:packages`, local) | `ghcr.io` registry push/pull | Automatic `secrets.GITHUB_TOKEN` in GitHub Actions; `KAMAL_REGISTRY_PASSWORD` env var or `.env.deploy` locally |
| `RAILS_MASTER_KEY` | Rails credentials | GitHub Actions secret `RAILS_MASTER_KEY`; local git-ignored `config/master.key` |
| `SSH_PRIVATE_KEY` | Kamal -> Droplet | GitHub Actions secret `SSH_PRIVATE_KEY`; local `~/.ssh/hardwarerpg_deploy` |
| Cloudflare API token (Edit zone DNS for `hardwarerpg.com`) | DNS changes via REST API | Ask the owner; only needed to change DNS |
| DigitalOcean API token (optional) | Droplet management via REST API / `doctl` | Ask the owner; not needed for deploys |

If a token is missing, **ask the owner** to provide/regenerate it.

## Deploying

**Automated (default):** Merging a PR into `main` automatically runs [`.github/workflows/deploy.yml`](../../.github/workflows/deploy.yml) (doc-only changes are skipped via `paths-ignore`), builds `linux/amd64` natively on `ubuntu-latest`, pushes to `ghcr.io/joecargill/hardwarerpg-vtt`, runs `bin/kamal deploy`, and verifies `/up`. You can also trigger it manually via **Actions → Deploy → Run workflow** (`workflow_dispatch`).

**Manual / local:** Kamal builds from the **committed** git state (uncommitted changes are NOT deployed). Commit first, then:

```sh
export KAMAL_REGISTRY_PASSWORD=<GitHub PAT with write:packages>   # or put it in .env.deploy
bin/kamal-docker deploy        # build (linux/amd64), push to ghcr.io, zero-downtime switch
bin/kamal-docker app logs -f
bin/kamal-docker app exec --interactive --reuse "bin/rails console"
bin/kamal-docker details
```

Quality bar before deploying: `bin/rails test`, `bin/rubocop`, `bin/brakeman --no-pager -q` (see `AGENTS.md`).

Health check: `curl -s -o /dev/null -w '%{http_code}' https://terminal.hardwarerpg.com/up` should return `200`.

## Data & Persistence

- SQLite DBs (`production`, `cache`, `queue`, `cable`) live in Docker volume `hardwarerpg_vtt_storage` mounted at `/rails/storage` on the Droplet.
- Solid Queue runs inside Puma (`SOLID_QUEUE_IN_PUMA=true`) and executes `ResetDemoSandboxJob` daily at `00:00 UTC` via [`config/recurring.yml`](../../config/recurring.yml) when `DEMO_MODE` is `"true"` in [`config/deploy.yml`](../../config/deploy.yml).
- **Single node only.** SQLite means never add a second web server; scale vertically by resizing the Droplet.
- **No backups are configured yet** (known gap). Planned: Litestream to Cloudflare R2, or scheduled `sqlite3 .backup`. Avoid DO paid backups unless the owner approves the cost.

## Transactional Email (Mailpit in Dev, Cloudflare Email Sending in Production)

- **Local Development:** `.devcontainer/compose.yaml` runs `axllent/mailpit` routed via Traefik at **http://hardwarerpg-mail.localhost**. Rails delivers dev SMTP mail directly to `hardwarerpg-mailpit:1025`.
- **Production (`config/environments/production.rb`):** Pre-configured for Cloudflare Email Sending (`smtp.mx.cloudflare.net:465`, implicit TLS, username `api_token`). Outbound deliveries remain safely off (`perform_deliveries = false`) until `SMTP_PASSWORD` (or `Rails.application.credentials.dig(:smtp, :password)`) is provided.
- **Activating Cloudflare Email Sending later:**
  1. Enable **Email Sending** for `hardwarerpg.com` in Cloudflare Dashboard (`Compute > Email Service > Email Sending`).
  2. Create a Cloudflare API token with **Email Sending: Edit** permission.
  3. Supply `SMTP_PASSWORD` via Kamal secrets / env (and optionally `MAILER_FROM_ADDRESS`, defaulting to `noreply@hardwarerpg.com`) and redeploy.

## Production Data Status (Test Data Only)

**All production data is disposable test data** (owner confirmed 2026-11-21). Do not spend effort on backups or data-preserving migrations until the owner says real data exists; update this section when that changes.

**Status:** the auth/party-roles release (commit `9ef3299`) was deployed on 2026-11-21 and production was rebuilt this way with fresh seed data. If `db:schema:load` fails with a foreign-key error against old rows, stop the app and recreate the databases instead:

```sh
bin/kamal-docker app stop
bin/kamal-docker app exec "bash -c 'rm -f storage/production*.sqlite3* && bin/rails db:prepare db:seed'"
bin/kamal-docker app boot
```

The initial plan (for reference):

```sh
bin/kamal-docker deploy
# Wipe all four SQLite DBs, reload the schema, then seed fresh test accounts:
bin/kamal-docker app exec --reuse "env DISABLE_DATABASE_ENVIRONMENT_CHECK=1 bin/rails db:schema:load db:seed"
```

`db/seeds.rb` is idempotent and creates test users `gm@hardwarerpg.test`, `alice@hardwarerpg.test`, `bob@hardwarerpg.test` (all password `Password123!`), two parties ("The Iron Lanterns", "The Rust Syndicate"), characters, containers, items and a trashed item.

> These accounts have a publicly known password on an internet-facing site. Remove them (or change passwords) before inviting real players or storing real data.

## Common Operations

- **DNS change:** Cloudflare REST API `https://api.cloudflare.com/client/v4/zones/<zone>/dns_records` with the Cloudflare token.
- **GHCR package visibility:** Ensure `ghcr.io/joecargill/hardwarerpg-vtt` is set to **Public** in GitHub Packages settings (one-time after first push) so storage and bandwidth remain $0/unlimited.
- **Legacy DOCR cleanup:** Once live on `ghcr.io`, the legacy `hardwarerpg` DigitalOcean Container Registry is no longer used and can be deleted in DigitalOcean.
- **Resize Droplet:** via DO API/dashboard; keep within budget and ask the owner first.
- **Server shell:** `ssh -i ~/.ssh/hardwarerpg_deploy root@157.245.44.76`.

## Gotchas

- Docker Desktop must be running locally; Mac builds target `linux/amd64` via emulation (first build ~5 min).
- `config.hosts` is locked to `terminal.hardwarerpg.com`; `/up` is exempt. Update it if the domain changes.
- Cloudflare SSL mode must stay **Full** (Flexible causes redirect loops with `force_ssl`).
- The Docker CLI sandbox/network may require elevated permission in agent environments.
