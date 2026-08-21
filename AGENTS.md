# AGENTS.md

## What this project does

This repo is an execution-oriented blueprint to install and operate a local self-hosted
Infisical stack on Ubuntu 26 using Docker Compose.\
It documents both the target runtime topology and a step-by-step evidence log so each
operation can be replayed safely.\
Scope is phase-1 local deployment only (localhost exposure), plus CLI setup and health
validation.

## Commands

Use `Makefile` commands as the canonical workflow:

```bash
make help
make start
make stop
make status
make logs
make health
```

Initial setup flow is documented in `README.md` (Context, Initial setup, Execution
journal).

## Architecture

- Runtime definition: `docker-compose.yml`
  - Services: `infisical`, `db` (PostgreSQL), `redis`
  - Infisical bound to `127.0.0.1:8080` for local-only access
  - Persistence through named volumes
- Environment contract: `.env.example`
- Operational runbook and evidence log: `README.md`

## Code conventions

- Keep all automation shell commands deterministic and copy-pastable.
- Prefer Make targets over ad-hoc command variants in docs.
- Do not commit `.env` or real secrets.
- Keep architecture changes reflected in both `docker-compose.yml` and README sections.

## Tests

- Infrastructure validation is operational:
  - `make start` completes without container crash loops.
  - `make status` shows healthy or running containers.
  - `make health` returns a successful `/api/status` response.

## Known pitfalls

- Regenerating `ENCRYPTION_KEY` on an existing database can make stored secrets
  unreadable.
- Exposing Infisical publicly before local validation expands risk and troubleshooting
  scope.
- Opening DB/Redis ports is unnecessary for this phase and should remain disabled.

## Configuration

- Copy `.env.example` to `.env` and generate strong values for:
  - `ENCRYPTION_KEY`
  - `AUTH_SECRET`
- Keep `SITE_URL` aligned with bind target (`http://localhost:8080` by default).

## Session metrics tracking

- `README.md` has an "AI agent session metrics" section (Input tokens, Output tokens,
  Total AI cost/AIC, Cache hits, Tool calls, Delegated sub-agents invoked).
- These metrics are cumulative across the whole project history, not just the current
  session: at the end of every execution pass, add the current session's numbers to the
  existing totals in that table instead of overwriting them.
- This matters because sessions get cleared regularly; the README table is the only
  durable record of total cost and usage. Never reset or drop prior values.
