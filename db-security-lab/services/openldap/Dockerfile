FROM debian:bookworm-slim

ENV DEBIAN_FRONTEND=noninteractive

RUN echo "slapd slapd/internal/generated_adminpw password LdapAdminSecret123!" | debconf-set-selections && \
    echo "slapd slapd/internal/adminpw password LdapAdminSecret123!" | debconf-set-selections && \
    echo "slapd slapd/password2 password LdapAdminSecret123!" | debconf-set-selections && \
    echo "slapd slapd/password1 password LdapAdminSecret123!" | debconf-set-selections && \
    echo "slapd slapd/domain string secacademy.local" | debconf-set-selections && \
    echo "slapd shared/organization string SecAcademy" | debconf-set-selections && \
    echo "slapd slapd/backend string MDB" | debconf-set-selections && \
    echo "slapd slapd/purge_database boolean true" | debconf-set-selections && \
    echo "slapd slapd/move_old_database boolean true" | debconf-set-selections && \
    echo "slapd slapd/no_configuration boolean false" | debconf-set-selections && \
    apt-get update && \
    apt-get install -y --no-install-recommends slapd ldap-utils && \
    rm -rf /var/lib/apt/lists/*

COPY bootstrap.ldif /etc/ldap/bootstrap.ldif
COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh

EXPOSE 389

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
