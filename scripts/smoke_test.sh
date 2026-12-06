#!/usr/bin/env bash
set -euo pipefail

echo "=== [1/4] Sprawdzanie statusu kontenerów (healthcheck) ==="
for svc in lab-postgres lab-mongo lab-jupyter lab-pgadmin; do
    status=$(docker inspect -f '{{.State.Health.Status}}' "$svc" 2>/dev/null || echo "missing")
    echo "  - $svc: $status"
    if [ "$status" != "healthy" ]; then
        echo "BŁĄD: Kontener $svc nie jest w stanie healthy (aktualnie: $status)"
        exit 1
    fi
done

echo "=== [2/4] Weryfikacja PostgreSQL (dane z notebooka 00) ==="
PG_PW="${POSTGRES_PASSWORD:-PostgresSuperSecret123!}"

if ! docker exec -e PGPASSWORD="$PG_PW" lab-postgres psql -U postgres -d secacademy -tAc "SELECT to_regclass('app_data.employees');" | grep -q employees; then
    echo "BŁĄD: brak schematu/danych. Uruchom najpierw: make generate-data (notebooks/00_generowanie_danych.ipynb)."
    exit 1
fi

auth_count=$(docker exec -e PGPASSWORD="$PG_PW" lab-postgres psql -U postgres -d secacademy -tAc "SELECT count(*) FROM sec_logs.auth_events;")
query_count=$(docker exec -e PGPASSWORD="$PG_PW" lab-postgres psql -U postgres -d secacademy -tAc "SELECT count(*) FROM sec_logs.query_audit_logs;")
bf_count=$(docker exec -e PGPASSWORD="$PG_PW" lab-postgres psql -U postgres -d secacademy -tAc "SELECT count(*) FROM sec_logs.auth_events WHERE source_ip = '198.51.100.42';")
exfil_count=$(docker exec -e PGPASSWORD="$PG_PW" lab-postgres psql -U postgres -d secacademy -tAc "SELECT count(*) FROM sec_logs.query_audit_logs WHERE username = 'svc_reporting' AND rows_returned > 5000;")
role_anom=$(docker exec -e PGPASSWORD="$PG_PW" lab-postgres psql -U postgres -d secacademy -tAc "SELECT count(*) FROM app_data.role_assignments WHERE username = 'k.adamski' AND resource_scope = 'Payroll';")

echo "  - sec_logs.auth_events: $auth_count"
echo "  - sec_logs.query_audit_logs: $query_count"
echo "  - Anomalia #1 (brute-force 198.51.100.42): $bf_count zdarzeń"
echo "  - Anomalia #2 (eksfiltracja svc_reporting >5000): $exfil_count zapytań"
echo "  - Anomalia #3 (k.adamski -> Payroll): $role_anom wpis"

[ "$auth_count" -ge 59000 ] || { echo "BŁĄD: Za mało rekordów auth_events"; exit 1; }
[ "$query_count" -ge 39000 ] || { echo "BŁĄD: Za mało rekordów query_audit_logs"; exit 1; }
[ "$bf_count" -eq 46 ] || { echo "BŁĄD: Oczekiwano 46 zdarzeń brute-force"; exit 1; }
[ "$exfil_count" -eq 15 ] || { echo "BŁĄD: Oczekiwano 15 zapytań eksfiltracyjnych"; exit 1; }
[ "$role_anom" -eq 1 ] || { echo "BŁĄD: Brak anomalii #3 (k.adamski -> Payroll)"; exit 1; }

echo "=== [3/4] Weryfikacja MongoDB (dane z notebooka 00) ==="
mongo_emp=$(docker exec lab-mongo mongosh --quiet --eval 'db.getSiblingDB("secacademy_nosql").employees.countDocuments()')
mongo_events=$(docker exec lab-mongo mongosh --quiet --eval 'db.getSiblingDB("secacademy_nosql").login_events.countDocuments()')
echo "  - secacademy_nosql.employees: $mongo_emp"
echo "  - secacademy_nosql.login_events: $mongo_events"

[ "$mongo_emp" -ge 20 ] || { echo "BŁĄD: brak danych MongoDB. Uruchom najpierw: make generate-data (notebook 00)."; exit 1; }
[ "$mongo_events" -ge 60000 ] || { echo "BŁĄD: Oczekiwano ~60000 logowań w login_events"; exit 1; }

echo "=== [4/4] Weryfikacja JupyterLab + JupySQL + połączeń Python ==="
docker exec lab-jupyter python3 -c "
import os, sqlalchemy
from pymongo import MongoClient
engine = sqlalchemy.create_engine(os.environ['DATABASE_URL'])
with engine.connect() as conn:
    assert conn.execute(sqlalchemy.text('SELECT 1')).scalar() == 1
client = MongoClient(os.environ['MONGO_URI'])
assert client['secacademy_nosql']['employees'].count_documents({}) == 20
print('  - Połączenia Python -> PostgreSQL & MongoDB OK.')
"

echo "=== SUKCES: Wszystkie testy smoke_test.sh zakończone pomyślnie! ==="
