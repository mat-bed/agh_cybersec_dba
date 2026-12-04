#!/usr/bin/env bash
set -euo pipefail

ADMIN_PW="${LDAP_ADMIN_PASSWORD:-LdapAdminSecret123!}"

if [ ! -f /var/lib/ldap/.bootstrapped ]; then
    echo "[openldap] Pierwsze uruchomienie - ładowanie bootstrap.ldif..."
    slapd -h "ldap://127.0.0.1:389/ ldapi:///" -u openldap -g openldap
    for i in $(seq 1 20); do
        if ldapwhoami -x -H ldap://127.0.0.1:389 >/dev/null 2>&1; then
            break
        fi
        sleep 0.5
    done

    ldapadd -c -x -H ldap://127.0.0.1:389 \
        -D "cn=admin,dc=secacademy,dc=local" \
        -w "${ADMIN_PW}" \
        -f /etc/ldap/bootstrap.ldif

    kill "$(cat /var/run/slapd/slapd.pid)"
    sleep 1
    touch /var/lib/ldap/.bootstrapped
    echo "[openldap] Inicjalizacja zakończona."
fi

exec slapd -d 256 -h "ldap:/// ldapi:///" -u openldap -g openldap
