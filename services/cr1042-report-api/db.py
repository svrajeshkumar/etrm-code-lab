"""All SQL for the report service. Credentials come from env / a Key Vault-mounted file, never from code."""
import os
import datetime as dt

import pymssql


def _password() -> str:
    path = os.getenv("SQL_PASSWORD_FILE")          # mounted by the Key Vault CSI driver on AKS
    if path and os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            return f.read().strip()
    return os.environ["SQL_PASSWORD"]              # local docker / dev only


def connect():
    return pymssql.connect(
        server=os.environ["SQL_SERVER"],
        database=os.getenv("SQL_DATABASE", "ETRM_LAB"),
        user=os.environ["SQL_USER"],
        password=_password(),
        login_timeout=5,
        timeout=60,
        as_dict=True,
    )


def ping() -> bool:
    with connect() as con:
        cur = con.cursor()
        cur.execute("SELECT 1 AS ok")
        return cur.fetchone()["ok"] == 1


def daily_exceptions(asof: dt.date) -> list[dict]:
    """Same stored procedure the Endur task and the testers use: one source of truth."""
    with connect() as con:
        cur = con.cursor()
        cur.execute("EXEC dbo.usp_cr1042_daily_exceptions @asof = %s", (asof.isoformat(),))
        return list(cur.fetchall())
