import os
from pathlib import Path
import psycopg
from pymongo import MongoClient


def get_pg_password_and_source() -> tuple[str, str]:
    """Zwraca hasło do PostgreSQL oraz źródło jego pochodzenia (DOCKER_SECRET vs ENV)."""
    use_secret = os.getenv("USE_DOCKER_SECRET", "false").lower() == "true"
    secret_path = Path("/run/secrets/db_app_password")

    if use_secret and secret_path.exists():
        return secret_path.read_text(encoding="utf-8").strip(), "DOCKER_SECRET"

    return os.getenv("DB_PASSWORD", "AppUserSecret123!"), "ENV"


def get_pg_connection():
    password, _ = get_pg_password_and_source()
    return psycopg.connect(
        host=os.getenv("DB_HOST", "postgres"),
        port=int(os.getenv("DB_PORT", "5432")),
        dbname=os.getenv("DB_NAME", "secacademy"),
        user=os.getenv("DB_USER", "app_user"),
        password=password,
        connect_timeout=3,
    )


def get_mongo_db():
    mongo_uri = os.getenv("MONGO_URI", "mongodb://mongo:27017")
    mongo_db = os.getenv("MONGO_DB", "secacademy_nosql")
    client = MongoClient(mongo_uri, serverSelectionTimeoutMS=3000)
    return client[mongo_db]
