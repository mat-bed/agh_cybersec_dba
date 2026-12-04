# db-security-lab - Projektowanie baz danych i analityka bezpieczeństwa (8h)

Środowisko kontenerowe dla 2 bloków po 4 godziny zajęć (8h): projektowanie relacyjne (DDL, DML, normalizacja, transakcje) oraz analityka bezpieczeństwa (wykrywanie incydentów w logach, audyt kodu i SQL Injection).

---

## 1. Architektura środowiska (5 kontenerów, 2 sieci)

| Kontener | Obraz / Technologia | Rola w laboratorium | Domyślny port (host) |
|---|---|---|---|
| `lab-postgres` | `postgres:18` (z TLS snakeoil) | Główna baza relacyjna `secacademy` (~100 tys. logów, 3 anomalie) | `5432` |
| `lab-openldap` | Własny obraz `debian:bookworm-slim` + `slapd` | Katalog LDAP `dc=secacademy,dc=local` | `389` *(wewnętrzny)* |
| `lab-mongo` | `mongo:8` | Baza dokumentowa `secacademy_nosql` | `27017` |
| `lab-app-demo` | FastAPI + Uvicorn (`python:3.12-slim`) | Aplikacja demonstracyjna z endpointami `/vuln/` i `/safe/` | `8000` *(lub wg `.env`)* |
| `lab-jupyter` | JupyterLab + JupySQL + PG18 CLI + `ldap-utils` | Środowisko pracy studenta (notebooki `.ipynb`) | `8888` |

### Sieci Docker
- `app-net` (`bridge`): `jupyter`, `app-demo`
- `db-net` (`bridge`): `jupyter`, `app-demo`, `postgres`, `openldap`, `mongo`

---

## 2. Szybki start

```bash
# 1. Skopiuj plik konfiguracyjny
cp .env.example .env

# 2. Zbuduj i uruchom wszystkie kontenery
make build
make up

# 3. Wygeneruj schemat i dane (notebook 00: Python + Faker, stały seed)
make generate-data

# 4. Zweryfikuj poprawność środowiska (healthcheck, 100k logów, LDAP, API)
make smoke-test
```

> **Ważne:** przy pierwszym starcie kontener PostgreSQL tworzy **tylko role startowe** (konta).
> Schemat i dane powstają w notebooku `notebooks/00_generowanie_danych.ipynb` - uruchom go (lub
> `make generate-data`) zanim zaczniesz Bloki 1-2.

Następnie otwórz JupyterLab w przeglądarce:
- **URL:** `http://localhost:8888`
- **Token:** wyłączony domyślnie dla wygody lokalnej (`JUPYTER_TOKEN=` w `.env`; można ustawić własny token w `.env`)

Dokumentacja Swagger aplikacji `app-demo`:
- **URL:** `http://localhost:8000/docs` (lub port ustawiony w `APP_PORT` w `.env`)

### Przydatne komendy `Makefile`
- `make ps` - status kontenerów
- `make logs` - podgląd logów
- `make generate-data` - generuje schemat i dane (notebook `00`, Python + Faker, stały seed)
- `make reset-db` - czysty stan baz (`down -v` + start); po starcie automatycznie uruchamia `make generate-data`
- `make down` - zatrzymanie środowiska

---

## 3. Dane logowania (środowisko labowe)

### PostgreSQL (`secacademy`)
- Administrator: `postgres` / `PostgresSuperSecret123!` (zmienna `POSTGRES_PASSWORD`)
- Konto aplikacji: `app_user` / `AppUserSecret123!` (zmienna `DB_APP_PASSWORD` w `.env`)
- Konta audytowe: `svc_reporting` / `ReportingPass123!`, `m.kowalski` / `KowalskiPass123!`, `guest_temp` / `GuestTempPass123!`

### OpenLDAP (`dc=secacademy,dc=local`)
- Admin LDAP: `cn=admin,dc=secacademy,dc=local` / `LdapAdminSecret123!`
- Użytkownicy (`ou=users,dc=secacademy,dc=local`), wszyscy z hasłem labowym `LabPass123!`:
  - `j.nowak` (grupa `analysts`)
  - `a.zielinska` (grupa `app_users`)
  - `m.kowalski` (grupa `dba`)
  - `svc_backup` (grupa `dba`)

### MongoDB (`secacademy_nosql`)
- Użytkownicy w kolekcji `users`: `admin` (`SuperMongoAdminPassword999!`), `j.nowak`, `a.zielinska`, `m.kowalski` (`LabPass123!`).

---

## 4. Plan zajęć (2 bloki × 4h)

0. `notebooks/00_generowanie_danych.ipynb` - **generator syntetycznych danych** (Python + `Faker`, stały `SEED`): tworzy schematy, tabele i dane (`app_data`, `sensitive_data`, `legacy`, `audit`, `sec_logs`, `perf` wraz z tabelą wydajnościową `perf.demo_big` do zadań z `EXPLAIN`) oraz scenariusz bezpieczeństwa (brute-force, nocna eksfiltracja, `Marketing -> Payroll`). Bootstrap klastra (`services/postgres/initdb/`) tworzy **tylko role startowe**; schemat i zawartość pochodzą z tego notebooka. Skala jest konfigurowalna na górze, a uruchomienie go ponownie przywraca **wyjściowy, celowo podatny stan** środowiska (*reset*).

1. `notebooks/01_projektowanie_ddl_dml.ipynb` - 52 zadania (0.1-0.22 wprowadzające: `SELECT`, filtrowanie, funkcje, agregacje, `GROUP BY`, `JOIN`, podzapytania, CTE i DML; 1.1-1.30 projektowe: normalizacja `legacy_flat_employees`, DDL tabela po tabeli, `ALTER TABLE`, `NUMERIC` vs `FLOAT`, `IDENTITY`, widoki maskujące, ETL, testy więzów, `TRUNCATE` vs `DELETE`, seria o transakcjach (atomiczność `BEGIN`/`COMMIT`/`ROLLBACK`, poziomy izolacji, blokady wierszy, `ON CONFLICT`), *soft delete* oraz **seria o `EXPLAIN`** na tabeli `perf.demo_big` z notebooka 00: `EXPLAIN` vs `EXPLAIN ANALYZE`, `Seq Scan` vs `Index Scan`, indeks złożony i kolejność kolumn, indeks częściowy, indeks kryjący (`INCLUDE`, `Index Only Scan`) i indeks wyrażeniowy).
2. `notebooks/02_analityka_genai_sqli.ipynb` - 35 zadań (2.1-2.22 analityka SQL, 2.23-2.35 bezpieczeństwo): eksploracja ~100 tys. logów i wykrywanie 3 anomalii (`brute-force`, nocna eksfiltracja, `Marketing -> Payroll`) prostym SQL (`GROUP BY`, `HAVING`, `JOIN`, podzapytania, `generate_series`, `UNION ALL`), wypełnianie brakujących godzin, `EXPLAIN`/`EXPLAIN ANALYZE` i indeksy (b-tree, częściowy, złożony), 6 zadań „błędne zapytanie do poprawy" (m.in. `NOT IN` i `NULL`, priorytet `AND`/`OR`, dzielenie całkowite, brak `DISTINCT`, `LIKE` vs `ILIKE`), symulacja SQL Injection w Pythonie (normalne wejście, tautologia, `UNION SELECT`, eksfiltracja PII, parametryzacja) oraz mitygacja po stronie bazy (`REVOKE`, `statement_timeout`).
