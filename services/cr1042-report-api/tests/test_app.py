import datetime as dt
from decimal import Decimal

from fastapi.testclient import TestClient

import app as appmod

client = TestClient(appmod.app)
ROWS = [{"section": "CREDIT", "exception_type": "ABOVE WARNING", "counterparty": "KRISHNA RIVER TRADING",
         "deal_tracking_num": None, "exposure_usd": Decimal("33466444.00"), "limit_usd": Decimal("34000000.00"),
         "utilisation_pct": Decimal("98.4")}]


def test_healthz():
    assert client.get("/healthz").json() == {"status": "ok"}


def test_readyz_db_down(monkeypatch):
    def boom(): raise ConnectionError("down")
    monkeypatch.setattr(appmod.db, "ping", boom)
    assert client.get("/readyz").status_code == 503


def test_exceptions_json(monkeypatch):
    seen = {}
    def fake(asof): seen["asof"] = asof; return ROWS
    monkeypatch.setattr(appmod.db, "daily_exceptions", fake)
    r = client.get("/exceptions", params={"asof": "2026-12-11"})
    assert r.status_code == 200
    body = r.json()
    assert body["count"] == 1 and body["rows"][0]["utilisation_pct"] == 98.4
    assert seen["asof"] == dt.date(2026, 12, 11)


def test_exceptions_csv(monkeypatch):
    monkeypatch.setattr(appmod.db, "daily_exceptions", lambda asof: ROWS)
    r = client.get("/exceptions.csv", params={"asof": "2026-12-11"})
    assert r.status_code == 200
    assert r.text.splitlines()[0].startswith("section,exception_type")
    assert "CR1042_exceptions_20261211.csv" in r.headers["content-disposition"]


def test_db_failure_is_503(monkeypatch):
    def boom(asof): raise TimeoutError()
    monkeypatch.setattr(appmod.db, "daily_exceptions", boom)
    assert client.get("/exceptions").status_code == 503
