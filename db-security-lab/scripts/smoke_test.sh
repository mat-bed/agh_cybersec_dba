#!/usr/bin/env bash
set -euo pipefail

echo "=== [1/5] Sprawdzanie statusu kontenerów (healthcheck) ==="
for svc in lab-postgres lab-openldap lab-mongo lab-app-demo lab-jupyter; do
    status=$(docker inspect -f '{{.State.Health.Status}}' "$svc" 2>/dev/null || echo "missing")
    echo "  - $svc: $status"
    if [ "$status" != "healthy" ]; then
        echo "BŁĄD: Kontener $svc nie jest w stanie healthy (aktualnie: $status)"
        exit 1
    fi
done

echo "=== [2/5] Weryfikacja PostgreSQL 18 (~100k logów + 3 anomalie) ==="
PG_PW="${POSTGRES_PASSWORD:-PostgresSuperSecret123!}"

# Schemat i dane powstają w notebooku 00, nie w initdb.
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

echo "=== [3/5] Weryfikacja OpenLDAP (ldapsearch z kontenera jupyter) ==="
docker exec lab-jupyter ldapsearch -x -H ldap://openldap:389 -b "dc=secacademy,dc=local" "(uid=j.nowak)" dn | grep -q "uid=j.nowak,ou=users,dc=secacademy,dc=local"
docker exec lab-jupyter ldapwhoami -x -H ldap://openldap:389 -D "uid=j.nowak,ou=users,dc=secacademy,dc=local" -w "LabPass123!" | grep -q "uid=j.nowak"
echo "  - OpenLDAP odpowiada poprawnie i uwierzytelnia j.nowak."

echo "=== [4/5] Weryfikacja app-demo (/health, SQLi /vuln/, /safe/, NoSQLi /vuln/, /safe/) ==="
docker exec lab-jupyter curl -sf http://app-demo:8000/health | grep -q '"status":"ok"'
sqli_resp=$(docker exec lab-jupyter curl -sfG "http://app-demo:8000/api/v1/vuln/employees" --data-urlencode "name=' OR '1'='1")
echo "$sqli_resp" | grep -q '"count":20'
safe_status=$(docker exec lab-jupyter curl -s -o /dev/null -w "%{http_code}" -G "http://app-demo:8000/api/v1/safe/employees" --data-urlencode "name=' OR '1'='1")
[ "$safe_status" -eq 422 ] || { echo "BŁĄD: /safe/employees nie odrzucił SQLi kodem 422 (kod: $safe_status)"; exit 1; }

nosqli_resp=$(docker exec lab-jupyter curl -sf -X POST http://app-demo:8000/api/v1/vuln/nosql-login \
    -H "Content-Type: application/json" \
    -d '{"username":"admin","password":{"$ne":null}}')
echo "$nosqli_resp" | grep -q '"authenticated":true'
nosql_safe_status=$(docker exec lab-jupyter curl -s -o /dev/null -w "%{http_code}" -X POST http://app-demo:8000/api/v1/safe/nosql-login \
    -H "Content-Type: application/json" \
    -d '{"username":"admin","password":{"$ne":null}}')
[ "$nosql_safe_status" -eq 422 ] || { echo "BŁĄD: /safe/nosql-login nie odrzucił NoSQLi kodem 422 (kod: $nosql_safe_status)"; exit 1; }
echo "  - app-demo działa poprawnie (podatności /vuln/ oraz walidacja /safe/ potwierdzone)."

echo "=== [5/5] Weryfikacja JupyterLab + JupySQL + MongoDB ==="
docker exec lab-jupyter python3 -c "
import os, sqlalchemy, pymongo
engine = sqlalchemy.create_engine(os.environ['DATABASE_URL'])
with engine.connect() as conn:
    assert conn.execute(sqlalchemy.text('SELECT 1')).scalar() == 1
client = pymongo.MongoClient(os.environ['MONGO_URI'])
assert client['secacademy_nosql']['users'].count_documents({}) >= 4
print('  - Połączenia Python -> PostgreSQL & MongoDB OK.')
"

echo "=== SUKCES: Wszystkie testy smoke_test.sh zakończone pomyślnie! ==="
