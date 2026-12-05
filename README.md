# db-security-lab - Projektowanie baz danych i analityka bezpieczeństwa

Środowisko laboratoryjne oparte na kontenerach Docker: projektowanie relacyjnych baz danych (DDL, DML, normalizacja, transakcje) oraz analityka bezpieczeństwa (wykrywanie incydentów w logach, audyt zapytań i podstawy SQL Injection). Pracę wykonujesz w notebookach Jupyter w przeglądarce.

---

## 1. Uruchomienie

Wymagania: Docker (Docker Desktop na Windows/macOS albo Docker Engine z Compose na Linuxie).

### Komputery w salach IT AGH (Linux)

Na współdzielonych maszynach laboratoryjnych domyślna konfiguracja Dockera (sterownik `overlay2`, dane w katalogu domowym) bywa niedostępna. W takim wypadku przygotuj Dockera jednorazowo:

```bash
# 1. Konfiguracja: sterownik vfs oraz data-root w /tmp
sudo mkdir -p /etc/docker
sudo tee /etc/docker/daemon.json >/dev/null <<'EOF'
{
  "storage-driver": "vfs",
  "data-root": "/tmp/docker-cybersec"
}
EOF

# 2. Dodanie bieżącego użytkownika do grupy docker
sudo usermod -aG docker "$USER"

# 3. Restart usług, aby wczytać nową konfigurację
sudo systemctl restart containerd
sudo systemctl restart docker
```

Po dodaniu do grupy `docker` **wyloguj się i zaloguj ponownie** (albo uruchom `newgrp docker`), inaczej polecenia `docker` nadal będą wymagały `sudo`.

Sprawdzenie konfiguracji:

```bash
docker info | grep -E "Storage Driver|Docker Root Dir"
```

> `data-root` w `/tmp` jest tymczasowy: po restarcie komputera obrazy i wolumeny znikną. Na maszynach współdzielonych jest to zamierzone, a środowisko odtwarza się od nowa.

Główna procedura uruchomienia:

```bash
# 1. Skopiuj konfigurację
cp .env.example .env

# 2. Zbuduj i uruchom kontenery
docker compose build
docker compose up -d --wait

# 3. Wygeneruj schemat i dane (notebook 00)
docker compose exec jupyter sh -c "cd /workspace/notebooks && jupyter nbconvert --to notebook --execute --output /tmp/00_generate.ipynb 00_generowanie_danych.ipynb"

# 4. Sprawdź środowisko
docker compose ps
```

Na Windows (PowerShell) zamiast `cp` użyj `Copy-Item .env.example .env`; pozostałe polecenia `docker compose ...` są identyczne.

Następnie otwórz JupyterLab: **http://localhost:8888**. Token jest domyślnie wyłączony (`JUPYTER_TOKEN=` w `.env`); można ustawić własny.

> Przy pierwszym starcie kontener PostgreSQL tworzy **tylko role startowe** (konta). Schemat, tabele i dane powstają w notebooku `notebooks/00_generowanie_danych.ipynb` - uruchom go (krok 3), zanim zaczniesz Bloki 1-2.

### Przydatne polecenia

| Polecenie | Opis |
|---|---|
| `docker compose ps` | status kontenerów |
| `docker compose logs -f --tail=100` | podgląd logów |
| `docker compose down` | zatrzymanie środowiska |
| `docker compose down -v` | usunięcie kontenerów i wolumenów (czysty reset; potem ponownie krok 3) |

Na Linux/macOS te same operacje mają skróty w `Makefile` (`make up`, `make down`, `make generate-data`, `make smoke-test`).

---

## 2. Dane logowania (środowisko labowe)

PostgreSQL (`secacademy`):
- Administrator: `postgres` / `PostgresSuperSecret123!` (zmienna `POSTGRES_PASSWORD` w `.env`)
- Konto aplikacji: `app_user` / `AppUserSecret123!`
- Konta audytowe: `svc_reporting` / `ReportingPass123!`, `m.kowalski` / `KowalskiPass123!`, `guest_temp` / `GuestTempPass123!`

---

## 3. Architektura środowiska

| Kontener | Obraz / Technologia | Rola w laboratorium | Port (host) |
|---|---|---|---|
| `lab-postgres` | `postgres:18` (z TLS snakeoil) | Baza relacyjna `secacademy` (~100 tys. logów, 3 anomalie) | `5432` |
| `lab-jupyter` | JupyterLab + JupySQL + PostgreSQL 18 CLI | Środowisko pracy studenta (notebooki `.ipynb`) | `8888` |

- sieć `db-net` (`bridge`): `postgres`, `jupyter`
- wolumeny: `pg_data` (pliki bazy), `pg_backups` (kopie zapasowe, montowany w Jupyterze jako `/backups`)
