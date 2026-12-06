# db-security-lab - Projektowanie baz danych i analityka bezpieczeństwa

Środowisko laboratoryjne oparte na kontenerach Docker: projektowanie relacyjnych baz danych (DDL, DML, normalizacja, transakcje), analityka bezpieczeństwa (wykrywanie incydentów w logach, audyt zapytań, SQL Injection) oraz praca z bazą dokumentową MongoDB (CRUD, agregacje, NoSQL Injection). Pracujesz w notebookach Jupyter, a bazę dokumentową możesz przeglądać w MongoDB Compass.

---

## 1. Uruchomienie

Wymagania: Docker (Docker Desktop na Windows/macOS albo Docker Engine z Compose na Linuxie).

### Komputery w salach IT AGH (Linux)

Na komputerach w salach IT AGH przygotuj Dockera jednorazowo:

```bash
# 1. Instalacja docker-compose oraz fuse-overlayfs
sudo apt update
sudo apt install -y docker-compose fuse-overlayfs

# 2. Konfiguracja: sterownik fuse-overlayfs oraz data-root na dysku z zapasem miejsca
#    fuse-overlayfs współdzieli warstwy obrazów (oszczędza miejsce) i działa także tam,
#    gdzie overlay2 nie wstaje (np. katalog domowy na NFS). Sprawdź wolne miejsce:
#    df -h /  /var  /home  i ustaw data-root na największym TRWAŁYM dysku (nie na /tmp,
#    które bywa czyszczone po restarcie). Ścieżkę dostosuj do swojej maszyny.
sudo mkdir -p /etc/docker
sudo tee /etc/docker/daemon.json >/dev/null <<'EOF'
{
  "storage-driver": "fuse-overlayfs",
  "data-root": "/var/lib/docker-cybersec"
}
EOF

# 3. Dodanie bieżącego użytkownika do grupy docker
sudo usermod -aG docker "$USER"

# 4. Restart usług, aby wczytać nową konfigurację
sudo systemctl restart containerd
sudo systemctl restart docker
```

Po dodaniu do grupy `docker` **wyloguj się i zaloguj ponownie** (albo uruchom `newgrp docker`), aby zmiana uprawnień zaczęła obowiązywać.

### Brak miejsca na dysku (`no space left on device`)

Sterownik **`fuse-overlayfs`** współdzieli warstwy obrazów (zużywa znacznie mniej miejsca niż `vfs`),
ale każde `docker-compose build` dodaje **cache**. Gdy `build` lub `up` kończą się błędem o braku miejsca:

```bash
# 1. Sprawdź, gdzie brakuje miejsca i co zajmuje Docker
df -h /  /var  /home  /tmp
docker system df

# 2. Zwolnij miejsce (usuwa nieużywane obrazy, kontenery, sieci i cache)
docker system prune -af
docker builder prune -af
# na Linux/macOS te dwie komendy mają skrót: make prune

# 3. Sprawdź, gdzie Docker trzyma dane (data-root powinien być na dysku z zapasem, nie w czyszczonym /tmp)
docker info | grep -E 'Storage Driver|Docker Root Dir'
```

Aby uniknąć problemu na stałe:
- ustaw `data-root` na **trwałym** dysku z zapasem miejsca (patrz konfiguracja dla sal AGH powyżej),
- nie buduj obrazów ponownie, jeśli już istnieją - `docker-compose up -d` zbuduje tylko brakujące,
- na lokalnym dysku (ext4/xfs) `overlay2` jest jeszcze oszczędniejszy od `fuse-overlayfs`; `fuse-overlayfs` stosujemy, gdy `overlay2` nie wstaje (np. NFS).

Przed uruchomieniem sklonuj repozytorium:

```bash
git clone https://github.com/mat-bed/agh_cybersec_dba.git
cd agh_cybersec_dba
```

Główna procedura uruchomienia:

```bash
# 1. Skopiuj konfigurację
cp .env.example .env

# 2. Zbuduj i uruchom kontenery
docker-compose build
docker-compose up -d

# 3. Wygeneruj schemat i dane (notebook 00)
docker-compose exec jupyter sh -c "cd /workspace/notebooks && jupyter nbconvert --to notebook --execute --output /tmp/00_generate.ipynb 00_generowanie_danych.ipynb"

# 4. Sprawdź środowisko
docker-compose ps
```

Na Windows (PowerShell) zamiast `cp` użyj `Copy-Item .env.example .env`; pozostałe polecenia `docker-compose ...` są identyczne.

Następnie otwórz JupyterLab: **http://localhost:8888**.

<!-- pgAdmin tymczasowo wyłączony (powodował problemy na komputerach w salach IT AGH).
Aby przywrócić, odkomentuj poniższą sekcję i usługę `pgadmin` w docker-compose.yml.

### Panel bazy danych (pgAdmin)

Bazę możesz też przeglądać i uruchamiać w niej SQL w pgAdmin:

1. Otwórz **http://localhost:5050**.
2. Zaloguj się: e-mail `student@example.com`, hasło `AdminPass123!`.
3. Rozwiń **Servers -> Laboratorium** i wybierz serwer **secacademy**.
4. Przy pierwszym połączeniu podaj hasło użytkownika `postgres`: `PostgresSuperSecret123!`.

> Dane logowania do pgAdmin są w `.env` (`PGADMIN_DEFAULT_EMAIL`, `PGADMIN_DEFAULT_PASSWORD`). Przy pustym wolumenie `pgadmin_data` konto i serwer `secacademy` tworzą się automatycznie z `services/pgadmin/servers.json`.
-->

> Przy pierwszym starcie kontener PostgreSQL tworzy **tylko role startowe** (konta). Schemat, tabele i dane powstają w notebooku `notebooks/00_generowanie_danych.ipynb` - uruchom go (krok 3), zanim zaczniesz Bloki 1-4.

### Klient MongoDB (MongoDB Compass)

Bazę dokumentową przeglądasz w darmowym kliencie **MongoDB Compass**, instalowanym na Twoim komputerze.
Instrukcja i komendy dla Twojego systemu: **https://www.mongodb.com/docs/compass/install/?operating-system=linux&package-type=.deb**

Dla Ubuntu (instalacja z pliku `.deb`):

```bash
# 1. Pobierz pakiet (aktualną wersję znajdziesz na stronie powyżej)
wget https://downloads.mongodb.com/compass/mongodb-compass_1.53.4_amd64.deb

# 2. Zainstaluj
sudo apt install ./mongodb-compass_1.53.4_amd64.deb
```

Następnie uruchom Compass i połącz się z bazą:

- **Connection string:** `mongodb://localhost:27017`
- Baza: **secacademy_nosql**, kolekcje: **employees**, **departments**, **projects**, **login_events**.

> MongoDB działa w środowisku labowym **bez uwierzytelniania** (celowo - do zadań o audycie z Bloku 4), więc w Compass wystarczy `mongodb://localhost:27017`. Kolekcje i dane (te same co w PostgreSQL) tworzy notebook `00_generowanie_danych.ipynb` (port `27017` jest wystawiony na hosta w `docker-compose.yml`).

### Przydatne polecenia

| Polecenie | Opis |
|---|---|
| `docker-compose ps` | status kontenerów |
| `docker-compose logs -f --tail=100` | podgląd logów |
| `docker-compose down` | zatrzymanie środowiska |
| `docker-compose down -v` | usunięcie kontenerów i wolumenów (czysty reset; potem ponownie krok 3) |

Na Linux/macOS te same operacje mają skróty w `Makefile` (`make up`, `make down`, `make generate-data`, `make smoke-test`).

---

## 2. Dane logowania (środowisko labowe)

PostgreSQL (`secacademy`):
- Administrator: `postgres` / `PostgresSuperSecret123!` (zmienna `POSTGRES_PASSWORD` w `.env`)
- Konto aplikacji: `app_user` / `AppUserSecret123!`
- Konta audytowe: `svc_reporting` / `ReportingPass123!`, `m.kowalski` / `KowalskiPass123!`, `guest_temp` / `GuestTempPass123!`

<!-- pgAdmin tymczasowo wyłączony (patrz sekcja „Uruchomienie”).
pgAdmin (panel WWW):
- Login: `student@example.com` / `AdminPass123!` (zmienne `PGADMIN_DEFAULT_EMAIL` i `PGADMIN_DEFAULT_PASSWORD` w `.env`)
- Serwer `secacademy` jest dodany automatycznie; hasło do bazy przy pierwszym połączeniu: `PostgresSuperSecret123!`
-->

MongoDB (`secacademy_nosql`):
- Brak uwierzytelniania (środowisko labowe); połączenie: `mongodb://localhost:27017`
- Kolekcja `employees`: 20 pracowników (te same nazwiska co w PostgreSQL); hasło labowe: `LabPass123!`

MongoDB Compass (klient graficzny):
- Połączenie: `mongodb://localhost:27017` (bez uwierzytelniania)
- Instalacja: https://www.mongodb.com/docs/compass/install/

---

## 3. Architektura środowiska

| Kontener | Obraz / Technologia | Rola w laboratorium | Port (host) |
|---|---|---|---|
| `lab-postgres` | `postgres:18` (z TLS snakeoil) | Baza relacyjna `secacademy` (~100 tys. logów, 3 anomalie) | `5432` |
| `lab-mongo` | `mongo:8` | Baza dokumentowa `secacademy_nosql` | `27017` |
| `lab-jupyter` | JupyterLab + JupySQL + pymongo + PostgreSQL 18 CLI | Środowisko pracy studenta (notebooki `.ipynb`) | `8888` |
<!-- (tymczasowo wyłączony) | `lab-pgadmin` | pgAdmin 4 | Panel WWW do przeglądania PostgreSQL i uruchamiania SQL | `5050` | -->

- sieć `db-net` (`bridge`): `postgres`, `mongo`, `jupyter`
- wolumeny: `pg_data` (pliki bazy PostgreSQL), `pg_backups` (kopie zapasowe, montowany w Jupyterze jako `/backups`), `mongo_data` (pliki bazy MongoDB)
