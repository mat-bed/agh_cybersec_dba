FROM python:3.12-slim

WORKDIR /workspace

# Narzędzia CLI wymagane w laboratoriach + klient PostgreSQL 18 z repozytorium PGDG
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
        curl \
        ca-certificates \
        gnupg \
        ldap-utils \
        openssl \
        iputils-ping \
        netcat-openbsd && \
    install -d /usr/share/postgresql-common/pgdg && \
    curl -o /usr/share/postgresql-common/pgdg/apt.postgresql.org.asc --fail \
        https://www.postgresql.org/media/keys/ACCC4CF8.asc && \
    . /etc/os-release && \
    echo "deb [signed-by=/usr/share/postgresql-common/pgdg/apt.postgresql.org.asc] https://apt.postgresql.org/pub/repos/apt ${VERSION_CODENAME}-pgdg main" \
        > /etc/apt/sources.list.d/pgdg.list && \
    apt-get update && \
    apt-get install -y --no-install-recommends postgresql-client-18 && \
    rm -rf /var/lib/apt/lists/*

# Pakiety Python dla JupyterLab, JupySQL, analizy danych, migracji i testów
RUN pip install --no-cache-dir \
    jupyterlab \
    jupysql \
    "psycopg[binary]" \
    sqlalchemy \
    pandas \
    Faker \
    pymongo \
    requests \
    alembic \
    pytest \
    nbformat

EXPOSE 8888

CMD ["sh", "-c", "jupyter lab --ip=0.0.0.0 --port=8888 --no-browser --allow-root --IdentityProvider.token=\"${JUPYTER_TOKEN-}\" --ServerApp.password=\"\" --ServerApp.root_dir=/workspace"]
