# db-security-lab - Projektowanie baz danych i analityka bezpieczeństwa

Środowisko laboratoryjne oparte na kontenerach Docker: projektowanie relacyjnych baz danych (DDL, DML, normalizacja, transakcje) oraz analityka bezpieczeństwa (wykrywanie incydentów w logach, audyt zapytań i podstawy SQL Injection). Pracę wykonujesz w notebookach Jupyter w przeglądarce.

---

## 1. Uruchomienie

Wymagania: Docker (Docker Desktop na Windows/macOS albo Docker Engine z Compose na Linuxie).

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

## 3. Plan zajęć

0. `notebooks/00_generowanie_danych.ipynb` - **generator syntetycznych danych** (Python + `Faker`, stały `SEED`): tworzy schematy, tabele i dane (`app_data`, `sensitive_data`, `legacy`, `audit`, `sec_logs`, `perf` wraz z tabelą wydajnościową `perf.demo_big` do zadań z `EXPLAIN`) oraz scenariusz bezpieczeństwa (brute-force, nocna eksfiltracja, `Marketing -> Payroll`). Bootstrap klastra (`services/postgres/initdb/`) tworzy **tylko role startowe**; schemat i zawartość pochodzą z tego notebooka. Skala jest konfigurowalna na górze, a uruchomienie go ponownie przywraca **wyjściowy, celowo podatny stan** środowiska (*reset*).

1. `notebooks/01_projektowanie_ddl_dml.ipynb` - 52 zadania (0.1-0.22 wprowadzające: `SELECT`, filtrowanie, funkcje, agregacje, `GROUP BY`, `JOIN`, podzapytania, CTE i DML; 1.1-1.30 projektowe: normalizacja `legacy_flat_employees`, DDL tabela po tabeli, `ALTER TABLE`, `NUMERIC` vs `FLOAT`, `IDENTITY`, widoki maskujące, ETL, testy więzów, `TRUNCATE` vs `DELETE`, seria o transakcjach (atomiczność `BEGIN`/`COMMIT`/`ROLLBACK`, poziomy izolacji, blokady wierszy, `ON CONFLICT`), *soft delete* oraz **seria o `EXPLAIN`** na tabeli `perf.demo_big` z notebooka 00: `EXPLAIN` vs `EXPLAIN ANALYZE`, `Seq Scan` vs `Index Scan`, indeks złożony i kolejność kolumn, indeks częściowy, indeks kryjący (`INCLUDE`, `Index Only Scan`) i indeks wyrażeniowy).

2. `notebooks/02_analityka_genai_sqli.ipynb` - 35 zadań (2.1-2.22 analityka SQL, 2.23-2.35 bezpieczeństwo): eksploracja ~100 tys. logów i wykrywanie 3 anomalii (`brute-force`, nocna eksfiltracja, `Marketing -> Payroll`) prostym SQL (`GROUP BY`, `HAVING`, `JOIN`, podzapytania, `generate_series`, `UNION ALL`), wypełnianie brakujących godzin, `EXPLAIN`/`EXPLAIN ANALYZE` i indeksy (b-tree, częściowy, złożony), 6 zadań „błędne zapytanie do poprawy" (m.in. `NOT IN` i `NULL`, priorytet `AND`/`OR`, dzielenie całkowite, brak `DISTINCT`, `LIKE` vs `ILIKE`), symulacja SQL Injection w Pythonie (normalne wejście, tautologia, `UNION SELECT`, eksfiltracja PII, parametryzacja) oraz mitygacja po stronie bazy (`REVOKE`, `statement_timeout`).

---

## 4. Architektura środowiska

| Kontener | Obraz / Technologia | Rola w laboratorium | Port (host) |
|---|---|---|---|
| `lab-postgres` | `postgres:18` (z TLS snakeoil) | Baza relacyjna `secacademy` (~100 tys. logów, 3 anomalie) | `5432` |
| `lab-jupyter` | JupyterLab + JupySQL + PostgreSQL 18 CLI | Środowisko pracy studenta (notebooki `.ipynb`) | `8888` |

- sieć `db-net` (`bridge`): `postgres`, `jupyter`
- wolumeny: `pg_data` (pliki bazy), `pg_backups` (kopie zapasowe, montowany w Jupyterze jako `/backups`)
