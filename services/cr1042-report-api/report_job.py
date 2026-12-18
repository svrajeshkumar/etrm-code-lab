"""06:45 CronJob entry point: writes the CR-1042 exceptions CSV to REPORT_DIR (an Azure Files share on AKS).
Exit code 1 on failure so the Kubernetes Job is marked failed and the alert fires."""
import csv
import datetime as dt
import json
import os
import sys
import time

import db


def main() -> int:
    asof = dt.date.fromisoformat(os.getenv("ASOF")) if os.getenv("ASOF") else dt.date.today()   # TZ comes from the pod
    out_dir = os.getenv("REPORT_DIR", "/reports")
    t0 = time.perf_counter()
    try:
        rows = db.daily_exceptions(asof)
        os.makedirs(out_dir, exist_ok=True)
        path = os.path.join(out_dir, f"CR1042_exceptions_{asof:%Y%m%d}.csv")
        with open(path, "w", newline="", encoding="utf-8") as f:
            if rows:
                w = csv.DictWriter(f, fieldnames=list(rows[0].keys()))
                w.writeheader(); w.writerows(rows)
        print(json.dumps({"event": "report_written", "asof": asof.isoformat(), "rows": len(rows), "path": path,
                          "ms": round((time.perf_counter() - t0) * 1000)}))
        return 0
    except Exception as e:  # noqa: BLE001
        print(json.dumps({"event": "report_failed", "asof": asof.isoformat(), "error": f"{type(e).__name__}: {e}"}), file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
