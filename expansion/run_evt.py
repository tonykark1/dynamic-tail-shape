"""Part 3 EVT driver: python expansion/run_evt.py  (stage F, one task per test year).

EXP_OUT picks the market folder and EXP_YEAR_MIN / EXP_YEAR_MAX the test years. Reuses the v2 driver's
BelowNormal worker pool (max 4), retry and status machinery; status goes to STATUS-evt.json.
"""
from __future__ import annotations

import json
import os
import sys
from datetime import datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run_long as base  # noqa: E402

OUT = base.OUT
YEARS = [y for y in sorted(base.YEARS, reverse=True) if y <= int(os.environ.get("EXP_YEAR_MAX", "2026"))]


def write_status_v7() -> None:
    with base.lock:
        base.status["updated"] = datetime.now().isoformat(timespec="seconds")
        tmp = OUT / "STATUS-evt.json.partial"
        tmp.write_text(json.dumps(base.status, indent=2), encoding="utf8")
        tmp.replace(OUT / "STATUS-evt.json")


base.write_status = write_status_v7


def main() -> int:
    base.set_own_priority()
    base.LOGS.mkdir(parents=True, exist_ok=True)
    base.status.update(version="evt", requested=["F"])
    tasks = [(f"evt-{y}", [base.RSCRIPT, "--vanilla", "expansion/worker_evt.R", "evt", str(y)]) for y in YEARS
             if (OUT / "stageE" / f"pzc-{y}.rds").exists() and not (OUT / "stageF" / f"evt-{y}.rds").exists()]
    base.run_stage("F-evt", tasks)
    base.status["stage"] = "finished" if not base.status["failures"] else "finished with failures"
    base.status["finished"] = datetime.now().isoformat(timespec="seconds")
    base.write_status()
    return 0 if not base.status["failures"] else 1


if __name__ == "__main__":
    sys.exit(main())
