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
- `infisical secrets delete` defaults to `--type=personal`, but `infisical secrets set`
  creates *shared* secrets. Omitting `--type=shared` fails with a misleading
  "check your secret path, workspace and environment name" error.
- The CLI cannot create projects or environments (no `project` command). Use the web UI
  or the REST API for those; the CLI only manages folders and secrets.
- Do not probe database connectivity with `psql -c '\q'`: inside a Makefile the escaped
  backslash reaches psql as an invalid meta-command and always exits 1, which reads as an
  authentication failure. Use `psql -tAc 'SELECT 1'`.

## Configuration

- Copy `.env.example` to `.env` and generate strong values for:
  - `ENCRYPTION_KEY`
  - `AUTH_SECRET`
- Keep `SITE_URL` aligned with bind target (`http://localhost:8080` by default).

## Stored binary assets

Infisical stores text key/value pairs only; binaries go in as base64.

- Handwritten signature lives in project `personal-identity` (id
  `f328db3d-5990-40ca-b1cd-2de5f9aaeb35`), env `prod`, path `/signatures`:
  - `SIGNATURE_IMAGE_B64` - base64 payload
  - `SIGNATURE_IMAGE_FORMAT` - `webp`
  - `SIGNATURE_IMAGE_SHA256` - integrity check of the decoded binary
- Retrieval pattern: `infisical secrets get <NAME> --projectId <id> --env=prod
  --path=/signatures --plain --silent | base64 -d > sig.webp`, then verify the SHA-256
  against `SIGNATURE_IMAGE_SHA256` before use.
- A 17,992-character value was written and read back intact, so the value-size ceiling
  was never reached and remains unmeasured.
- Convention for any new binary asset: same `*_B64` / `*_FORMAT` / `*_SHA256` triplet.

## Image optimisation recipe

Scanned-ink assets compress poorly as JPEG because compression noise fills the
"white" areas. To shrink without visible loss (34.7 KB JPEG -> 13.5 KB lossless WebP):

```bash
magick src.jpg -colorspace Gray -level 20%,85% -negate miff:- | \
  magick -size WxH xc:black miff:- -alpha off -compose CopyOpacity -composite -strip out.png
magick out.png -define webp:lossless=true -strip out.webp
```

The `-level` step erases JPEG noise while keeping stroke antialiasing; the alpha channel
makes the background genuinely transparent (a `-nobg` JPEG is still opaque white).
Note WebP is smaller but less widely supported by PDF-insertion libraries than PNG.
