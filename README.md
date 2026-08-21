# Infisical on Ubuntu 26 - Implementation Log

## Context

This repository tracks a progressive, reproducible setup of a local self-hosted Infisical
instance on Ubuntu 26, with evidence-oriented execution notes.

Scope:

- Run Infisical with Docker Compose (Infisical + PostgreSQL + Redis).
- Keep first deployment local-only (localhost binding).
- Install Infisical CLI and validate end-to-end secret injection.

Out of scope for phase 1:

- Internet exposure (public reverse proxy, funnel, port-forwarding).
- Dynamic secrets and secret rotation plans tied to paid tiers.

## Target architecture

```text
                               localhost only
                                    |
                                    v
                    +-----------------------------------+
                    | Ubuntu 26 host                    |
                    |                                   |
                    |  127.0.0.1:8080 -> infisical      |
                    |                                   |
                    |  +-----------------------------+  |
                    |  | infisical (web + api)       |  |
                    |  +-------------+---------------+  |
                    |                |                  |
                    |      +---------+---------+        |
                    |      |                   |        |
                    |      v                   v        |
                    |  +--------+          +--------+   |
                    |  |postgres|          | redis  |   |
                    |  +--------+          +--------+   |
                    |                                   |
                    +-----------------------------------+
```

## Repository layout

```text
.
├── README.md
├── Makefile
├── docker-compose.yml
└── .env.example
```

## Prerequisites (Ubuntu 26)

```bash
sudo apt update
sudo apt install -y docker.io docker-compose-plugin curl openssl
sudo systemctl enable --now docker
docker --version
docker compose version
```

## Initial setup

1. Copy environment template:
   ```bash
   cp .env.example .env
   chmod 600 .env
   ```
1. Generate secrets and database credentials, then replace placeholders in `.env`:
   ```bash
   openssl rand -hex 16
   openssl rand -base64 32
   openssl rand -base64 32
   ```
   Set `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD`, then build `DB_CONNECTION_URI`
   from those values (format: `postgres://<user>:<password>@db:5432/<db>`).
1. Start stack:
   ```bash
   make start
   ```
1. Validate health:
   ```bash
   make health
   ```
1. Install CLI:
   ```bash
   curl -1sLf 'https://artifacts-cli.infisical.com/setup.deb.sh' | sudo -E bash
   sudo apt-get update && sudo apt-get install -y infisical
   infisical --version
   ```
1. Authenticate against local instance:
   ```bash
   infisical login --domain=http://localhost:8080
   ```

## Operational commands

```bash
make help
make start
make stop
make status
make logs
make health
```

## Execution journal (to keep updating)

> Rule: each row must include goal, exact shell command, and observed result (truncate
> noisy output).

| Step | Goal                          | Command                                                           | Observed result (truncated)                                                                                                                                   | Status |
| ---- | ----------------------------- | ----------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------ |
| 1    | Analyze source PRD            | `cat PRD-01.md`                                                   | Existing plan focuses on Docker Compose + localhost-first deployment.                                                                                         | Done   |
| 2    | Validate official references  | `curl`/doc lookup (Infisical docs + compose sample)               | Confirmed required vars: `ENCRYPTION_KEY`, `AUTH_SECRET`, `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD`, `DB_CONNECTION_URI`, `REDIS_URL`, `SITE_URL`.  | Done   |
| 3    | Create infra files            | `apply_patch` on `docker-compose.yml`, `.env.example`, `Makefile` | Baseline stack and lifecycle commands added.                                                                                                                  | Done   |
| 4    | Bring up stack locally        | `make start`                                                      | Images pulled, containers `infisical`, `infisical-postgres`, `infisical-redis` created and started.                                                           | Done   |
| 5    | Check API health              | `make health`                                                     | `GET /api/status` returned HTTP 200 with `"message":"Ok"`; all three containers report `healthy`.                                                             | Done   |
| 6    | Install CLI                   | `apt install infisical` via official setup script                 | `infisical --version` -> `infisical version 0.43.124`.                                                                                                        | Done   |
| 7    | E2E secret injection test     | `infisical run --env=dev -- env`                                  | Created super admin + org via `/admin/signup`, project `e2e-test`, secret `MY_TEST_SECRET`; `infisical run` injected it correctly into the child process env. | Done   |
| 8    | Validate Make targets         | `make help`                                                       | Printed targets: `help`, `start`, `stop`, `status`, `logs`, `health`...                                                                                       | Done   |
| 9    | Validate Compose syntax       | `docker compose -f docker-compose.yml config`                     | Config renders; warnings expected when `.env` is not present yet.                                                                                             | Done   |
| 10   | Initialize agent context file | `AGENTS.md` + `ln -s AGENTS.md CLAUDE.md`                         | `CLAUDE.md -> AGENTS.md` symlink created.                                                                                                                     | Done   |

## Known good checks

- API health endpoint: `GET http://localhost:8080/api/status`
- Expected success signal: HTTP 200 and payload containing `"message":"Ok"`

## Security baseline for phase 1

- Bind Infisical only to `127.0.0.1`.
- Do not expose PostgreSQL/Redis ports.
- Keep database credentials in `.env` only, never hardcoded in Compose.
- Keep `.env` outside VCS and set restrictive permissions (`chmod 600`).
- Persist database and redis data through named volumes.

## Source references

- Docker Compose self-hosting docs:\
  https://infisical.com/docs/self-hosting/deployment-options/docker-compose
- Environment variables:\
  https://infisical.com/docs/self-hosting/configuration/envars
- CLI install docs:\
  https://infisical.com/docs/documentation/getting-started/cli
- Upstream compose sample:\
  https://raw.githubusercontent.com/Infisical/infisical/main/docker-compose.prod.yml

## AI agent session metrics (final recap)

> This section must be updated at the end of each execution pass, cumulatively.

| Metric                       | Value                                            |
| ---------------------------- | ------------------------------------------------ |
| Input tokens                 | 1,021,069                                        |
| Output tokens                | 11,507                                           |
| Total AI cost/AIC            | 53 AIC (55 XPF)                                  |
| Cache hits                   | 883,712 cache-read tokens / 0 cache-write tokens |
| Tool calls                   | 16                                               |
| Delegated sub-agents invoked | 1 (`research`)                                   |
