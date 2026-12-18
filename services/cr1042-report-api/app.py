"""CR-1042 report API: the 07:00 exception list as an HTTP service (runs on AKS).

GET /healthz            liveness: the process is up
GET /readyz             readiness: the database answers
GET /exceptions?asof=   JSON rows from dbo.usp_cr1042_daily_exceptions
GET /exceptions.csv     same rows as CSV (what Middle Office opens in Excel)
"""
import csv
import datetime as dt
import io
import json
import logging
import os
import time

from fastapi import FastAPI, HTTPException, Query
from fastapi.responses import PlainTextResponse

import db

logging.basicConfig(level=logging.INFO, format="%(message)s")
log = logging.getLogger("cr1042")
app = FastAPI(title="CR-1042 report API", version=os.getenv("APP_VERSION", "dev"))


def _jsonable(rows):
    out = []
    for r in rows:
        out.append({k: (v.isoformat() if hasattr(v, "isoformat") else (float(v) if v is not None and type(v).__name__ == "Decimal" else v))
                    for k, v in r.items()})
    return out


def _fetch(asof: dt.date):
    t0 = time.perf_counter()
    try:
        rows = _jsonable(db.daily_exceptions(asof))
    except Exception as e:  # noqa: BLE001 - we log and map to 503
        log.error(json.dumps({"event": "exceptions_failed", "asof": asof.isoformat(), "error": type(e).__name__}))
        raise HTTPException(status_code=503, detail="database unavailable") from e
    log.info(json.dumps({"event": "exceptions", "asof": asof.isoformat(), "rows": len(rows),
                         "ms": round((time.perf_counter() - t0) * 1000)}))
    return rows


@app.get("/healthz")
def healthz():
    return {"status": "ok"}


@app.get("/readyz")
def readyz():
    try:
        db.ping()
    except Exception as e:  # noqa: BLE001
        raise HTTPException(status_code=503, detail="database not reachable") from e
    return {"status": "ready"}


@app.get("/exceptions")
def exceptions(asof: dt.date = Query(default_factory=dt.date.today)):
    rows = _fetch(asof)
    return {"asof": asof.isoformat(), "count": len(rows), "rows": rows}


@app.get("/exceptions.csv", response_class=PlainTextResponse)
def exceptions_csv(asof: dt.date = Query(default_factory=dt.date.today)):
    rows = _fetch(asof)
    buf = io.StringIO()
    if rows:
        w = csv.DictWriter(buf, fieldnames=list(rows[0].keys()))
        w.writeheader(); w.writerows(rows)
    return PlainTextResponse(buf.getvalue(), media_type="text/csv",
                             headers={"Content-Disposition": f'attachment; filename="CR1042_exceptions_{asof:%Y%m%d}.csv"'})
