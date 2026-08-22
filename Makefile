SHELL := /bin/bash

COMPOSE ?= docker compose
ENV_FILE ?= .env
PROJECT ?= infisical
BACKUP_DIR ?= backups
FROM ?= $(BACKUP_DIR)/latest.tar.gz

.DEFAULT_GOAL := help

.PHONY: help check-env start stop restart status logs health backup restore

help: ## Show available commands
	@awk 'BEGIN {FS = ":.*## "}; /^[a-zA-Z0-9_-]+:.*## / {printf "\033[36m%-12s\033[0m %s\n", $$1, $$2}' $(MAKEFILE_LIST)

check-env: ## Ensure .env exists
	@if [ ! -f "$(ENV_FILE)" ]; then \
	  echo "Missing $(ENV_FILE). Copy .env.example first: cp .env.example .env"; \
	  exit 1; \
	fi

start: check-env ## Start Infisical stack
	@$(COMPOSE) --project-name "$(PROJECT)" --env-file "$(ENV_FILE)" up -d

stop: ## Stop and remove Infisical stack
	@$(COMPOSE) --project-name "$(PROJECT)" down

restart: stop start ## Restart Infisical stack

status: ## Show container status
	@$(COMPOSE) --project-name "$(PROJECT)" ps

logs: ## Follow service logs
	@$(COMPOSE) --project-name "$(PROJECT)" logs -f --tail=200

health: ## Query Infisical health endpoint
	@curl -fsS http://localhost:8080/api/status | cat

backup: check-env ## Back up database + .env to backups/ (timestamped, with latest symlink)
	@set -euo pipefail; \
	if ! $(COMPOSE) --project-name "$(PROJECT)" --env-file "$(ENV_FILE)" ps --services --filter status=running | grep -qx db; then \
	  echo "Stack is not running. Start it first: make start"; exit 1; \
	fi; \
	pg_user="$$(sed -n 's/^POSTGRES_USER=//p' "$(ENV_FILE)" | head -1)"; \
	pg_db="$$(sed -n 's/^POSTGRES_DB=//p' "$(ENV_FILE)" | head -1)"; \
	if [ -z "$$pg_user" ] || [ -z "$$pg_db" ]; then \
	  echo "POSTGRES_USER or POSTGRES_DB missing from $(ENV_FILE)"; exit 1; \
	fi; \
	ts="$$(date -u +%Y%m%dT%H%M%SZ)"; \
	work="$$(mktemp -d)"; \
	trap 'rm -rf "$$work"' EXIT; \
	mkdir -p "$(BACKUP_DIR)"; \
	$(COMPOSE) --project-name "$(PROJECT)" --env-file "$(ENV_FILE)" exec -T db \
	  pg_dump -U "$$pg_user" -d "$$pg_db" > "$$work/dump.sql"; \
	cp "$(ENV_FILE)" "$$work/env"; \
	tar -czf "$(BACKUP_DIR)/infisical-$$ts.tar.gz" -C "$$work" dump.sql env; \
	chmod 600 "$(BACKUP_DIR)/infisical-$$ts.tar.gz"; \
	ln -sfn "infisical-$$ts.tar.gz" "$(BACKUP_DIR)/latest.tar.gz"; \
	echo "Backup written: $(BACKUP_DIR)/infisical-$$ts.tar.gz"

restore: check-env ## Restore database + .env from a backup (FROM=<archive>, default latest)
	@set -euo pipefail; \
	if [ ! -f "$(FROM)" ]; then echo "Backup not found: $(FROM)"; exit 1; fi; \
	if [ "$${FORCE:-0}" != "1" ]; then \
	  echo "This ERASES the current Infisical database and overwrites $(ENV_FILE)."; \
	  echo "Source archive: $(FROM)"; \
	  read -r -p "Type 'yes' to continue: " ans; \
	  [ "$$ans" = "yes" ] || { echo "Aborted."; exit 1; }; \
	fi; \
	work="$$(mktemp -d)"; \
	trap 'rm -rf "$$work"' EXIT; \
	tar -xzf "$(FROM)" -C "$$work"; \
	[ -f "$$work/dump.sql" ] && [ -f "$$work/env" ] || { echo "Archive is missing dump.sql or env"; exit 1; }; \
	cp -a "$(ENV_FILE)" "$(ENV_FILE).pre-restore"; \
	install -m 600 "$$work/env" "$(ENV_FILE)"; \
	echo "Previous env kept as $(ENV_FILE).pre-restore"; \
	pg_user="$$(sed -n 's/^POSTGRES_USER=//p' "$(ENV_FILE)" | head -1)"; \
	pg_db="$$(sed -n 's/^POSTGRES_DB=//p' "$(ENV_FILE)" | head -1)"; \
	$(COMPOSE) --project-name "$(PROJECT)" --env-file "$(ENV_FILE)" stop infisical >/dev/null; \
	$(COMPOSE) --project-name "$(PROJECT)" --env-file "$(ENV_FILE)" up -d db >/dev/null; \
	for i in $$(seq 30); do \
	  $(COMPOSE) --project-name "$(PROJECT)" --env-file "$(ENV_FILE)" exec -T db \
	    pg_isready -U "$$pg_user" >/dev/null 2>&1 && break; \
	  sleep 1; \
	done; \
	if ! $(COMPOSE) --project-name "$(PROJECT)" --env-file "$(ENV_FILE)" exec -T db \
	     psql -U "$$pg_user" -d postgres -tAc 'SELECT 1' >/dev/null 2>&1; then \
	  echo "Cannot authenticate as '$$pg_user'. The existing volume was initialized with"; \
	  echo "different credentials. Wipe it first: docker compose --project-name $(PROJECT) down -v"; \
	  exit 1; \
	fi; \
	$(COMPOSE) --project-name "$(PROJECT)" --env-file "$(ENV_FILE)" exec -T db \
	  psql -U "$$pg_user" -d postgres -v ON_ERROR_STOP=1 \
	  -c "DROP DATABASE IF EXISTS \"$$pg_db\" WITH (FORCE);" \
	  -c "CREATE DATABASE \"$$pg_db\" OWNER \"$$pg_user\";" >/dev/null; \
	$(COMPOSE) --project-name "$(PROJECT)" --env-file "$(ENV_FILE)" exec -T db \
	  psql -U "$$pg_user" -d "$$pg_db" -v ON_ERROR_STOP=1 -q < "$$work/dump.sql" >/dev/null; \
	$(COMPOSE) --project-name "$(PROJECT)" --env-file "$(ENV_FILE)" up -d >/dev/null; \
	echo "Restored from $(FROM). Waiting for API..."; \
	for i in $$(seq 60); do \
	  curl -fsS http://localhost:8080/api/status >/dev/null 2>&1 && { echo "API healthy."; exit 0; }; \
	  sleep 2; \
	done; \
	echo "API did not become healthy in time; check: make logs"; exit 1
