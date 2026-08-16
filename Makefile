SHELL := /bin/bash

COMPOSE ?= docker compose
ENV_FILE ?= .env
PROJECT ?= infisical

.DEFAULT_GOAL := help

.PHONY: help check-env start stop restart status logs health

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
