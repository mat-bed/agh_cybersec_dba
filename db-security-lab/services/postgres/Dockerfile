FROM postgres:18

RUN apt-get update && \
    apt-get install -y --no-install-recommends openssl && \
    rm -rf /var/lib/apt/lists/*

# Katalogi dla kopii zapasowych, archiwum WAL oraz certyfikatów TLS
RUN mkdir -p /backups \
             /var/lib/postgresql/wal_archive \
             /etc/postgresql/ssl && \
    openssl req -x509 -nodes -days 3650 -newkey rsa:2048 \
        -keyout /etc/postgresql/ssl/server.key \
        -out /etc/postgresql/ssl/server.crt \
        -subj "/C=PL/ST=Mazowieckie/L=Warszawa/O=SecAcademy/CN=postgres" && \
    chmod 600 /etc/postgresql/ssl/server.key && \
    chmod 644 /etc/postgresql/ssl/server.crt && \
    chown -R 999:999 /backups \
                     /var/lib/postgresql/wal_archive \
                     /etc/postgresql/ssl
