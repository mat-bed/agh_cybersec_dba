.PHONY: up down build logs ps smoke-test reset-db generate-data clean prune

COMPOSE = docker-compose

up:
	@test -f .env || cp .env.example .env
	$(COMPOSE) up -d

build:
	@test -f .env || cp .env.example .env
	$(COMPOSE) build

down:
	$(COMPOSE) down

logs:
	$(COMPOSE) logs -f --tail=100

ps:
	$(COMPOSE) ps

smoke-test:
	./scripts/smoke_test.sh

generate-data:
	@echo "Generowanie schematu i danych przez notebooks/00_generowanie_danych.ipynb..."
	$(COMPOSE) exec -T jupyter sh -c 'cd /workspace/notebooks && jupyter nbconvert --to notebook --execute --output /tmp/00_generate.ipynb 00_generowanie_danych.ipynb'
	@echo "Dane wygenerowane."

reset-db:
	@echo "Przywracanie czystego stanu bazy PostgreSQL i MongoDB..."
	$(COMPOSE) down -v
	@test -f .env || cp .env.example .env
	$(COMPOSE) up -d
	$(MAKE) generate-data
	@echo "Środowisko przywrócone do stanu początkowego (role z initdb + dane z notebooka 00)."

clean:
	$(COMPOSE) down -v --rmi local --remove-orphans

prune:
	@echo "Usuwanie nieużywanych obrazów, kontenerów, sieci i cache (zwalnia miejsce na dysku)..."
	docker system prune -af
	docker builder prune -af
	@echo "Gotowe."
