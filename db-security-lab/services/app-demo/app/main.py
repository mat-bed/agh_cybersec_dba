from typing import Any
from fastapi import FastAPI, HTTPException, Query
from pydantic import BaseModel
from app.db import get_pg_connection, get_pg_password_and_source, get_mongo_db

app = FastAPI(
    title="SecAcademy App-Demo",
    description="Aplikacja demonstracyjna z celowymi podatnościami SQLi i NoSQLi oraz bezpiecznymi odpowiednikami.",
    version="1.0.0",
)


class LoginRequest(BaseModel):
    username: str
    password: str


@app.get("/health")
def health():
    _, password_source = get_pg_password_and_source()
    pg_ok = False
    mongo_ok = False
    errors = {}

    try:
        with get_pg_connection() as conn:
            with conn.cursor() as cur:
                cur.execute("SELECT 1")
                pg_ok = cur.fetchone()[0] == 1
    except Exception as exc:
        errors["postgres"] = str(exc)

    try:
        db = get_mongo_db()
        db.command("ping")
        mongo_ok = True
    except Exception as exc:
        errors["mongo"] = str(exc)

    status = "ok" if (pg_ok and mongo_ok) else "degraded"
    return {
        "status": status,
        "postgres": pg_ok,
        "mongo": mongo_ok,
        "password_source": password_source,
        "errors": errors,
    }


@app.get("/api/v1/vuln/employees")
def vuln_search_employees(name: str = Query(..., description="Fragment nazwiska pracownika")):
    """
    CELOWO PODATNY ENDPOINT (SQL Injection):
    Parametr `name` jest konkatenowany bezpośrednio do zapytania SQL.
    """
    query = (
        "SELECT emp_id, username, first_name, last_name, email "
        f"FROM app_data.employees WHERE last_name ILIKE '%{name}%'"
    )
    try:
        with get_pg_connection() as conn:
            with conn.cursor() as cur:
                cur.execute(query)
                rows = cur.fetchall()
                return {
                    "vulnerable": True,
                    "count": len(rows),
                    "results": [
                        {
                            "col1": r[0],
                            "col2": r[1],
                            "col3": r[2],
                            "col4": r[3],
                            "col5": r[4],
                        }
                        for r in rows
                    ],
                }
    except Exception as exc:
        raise HTTPException(status_code=500, detail=f"Błąd SQL: {exc}")


@app.get("/api/v1/safe/employees")
def safe_search_employees(
    name: str = Query(
        ...,
        min_length=1,
        max_length=50,
        pattern=r"^[a-zA-ZąćęłńóśźżĄĆĘŁŃÓŚŹŻ .-]+$",
        description="Dozwolone wyłącznie litery, spacje, kropki i myślniki",
    )
):
    """
    BEZPIECZNY ENDPOINT:
    Walidacja wejścia (Pydantic/FastAPI) + zapytanie parametryzowane.
    """
    query = (
        "SELECT emp_id, username, first_name, last_name, email "
        "FROM app_data.employees WHERE last_name ILIKE %s"
    )
    with get_pg_connection() as conn:
        with conn.cursor() as cur:
            cur.execute(query, (f"%{name}%",))
            rows = cur.fetchall()
            return {
                "vulnerable": False,
                "count": len(rows),
                "results": [
                    {
                        "emp_id": r[0],
                        "username": r[1],
                        "first_name": r[2],
                        "last_name": r[3],
                        "email": r[4],
                    }
                    for r in rows
                ],
            }


@app.post("/api/v1/vuln/nosql-login")
def vuln_nosql_login(payload: dict[str, Any]):
    """
    CELOWO PODATNY ENDPOINT (NoSQL Injection):
    Przekazuje surowe typy (np. słowniki operatorów MongoDB `{"$ne": null}`) do find_one.
    """
    db = get_mongo_db()
    user = db.users.find_one(
        {
            "username": payload.get("username"),
            "password": payload.get("password"),
        },
        {"_id": 0, "password": 0},
    )
    if not user:
        raise HTTPException(status_code=401, detail="Nieprawidłowe dane logowania")
    return {"authenticated": True, "vulnerable": True, "user": user}


@app.post("/api/v1/safe/nosql-login")
def safe_nosql_login(payload: LoginRequest):
    """
    BEZPIECZNY ENDPOINT:
    Pydantic wymusza typy `str` dla username i password, blokując wstrzykiwanie operatorów ($ne, $gt).
    """
    db = get_mongo_db()
    user = db.users.find_one(
        {
            "username": payload.username,
            "password": payload.password,
        },
        {"_id": 0, "password": 0},
    )
    if not user:
        raise HTTPException(status_code=401, detail="Nieprawidłowe dane logowania")
    return {"authenticated": True, "vulnerable": False, "user": user}
