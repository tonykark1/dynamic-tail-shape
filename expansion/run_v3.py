"""Expansion v3 driver: python expansion/run_v3.py STAGE [STAGE ...] with stages J, L, P and M (v3) and Q, R (v3.1).

Reuses the v2 driver's BelowNormal worker pool (max 4), retry, deadline and STATUS.json machinery.
"""
from __future__ import annotations

import json
import sys
from datetime import datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import run_long as base  # noqa: E402

OUT = base.OUT
YEARS = sorted(base.YEARS, reverse=True)   # largest recent cross-sections first
STAGES = {
    "J": ("J-joint", "stageJ", "joint-{y}.rds", "joint"),
    "L": ("L-lstm", "stageL", "lstm-{y}.rds", "lstm"),
    "P": ("P-portfolio", "stageP", "portfolio-{y}.rds", "portfolio"),
    "Q": ("Q-pooled", "stageJP", "pooled-{y}.rds", "pooled"),   # v3.1
}


def write_status_v3() -> None:
    with base.lock:
        base.status["updated"] = datetime.now().isoformat(timespec="seconds")
        tmp = OUT / "STATUS-v3.json.partial"
        tmp.write_text(json.dumps(base.status, indent=2), encoding="utf8")
        tmp.replace(OUT / "STATUS-v3.json")


base.write_status = write_status_v3   # keep the committed v2 STATUS.json intact


def v3(*args: str) -> list[str]:
    return [base.RSCRIPT, "--vanilla", "expansion/worker_v3.R", *args]


def main(stages: list[str]) -> int:
    base.set_own_priority()
    base.LOGS.mkdir(parents=True, exist_ok=True)
    base.status.update(version="v3", requested=stages)
    for code in stages:
        if code == "M":
            base.run_stage("M-report", [("report_v3", [base.RSCRIPT, "--vanilla", "expansion/report_v3.R"])])
            continue
        if code == "R":   # v3.1 report
            base.run_stage("R-report-pooled", [("report_v3_pooled", [base.RSCRIPT, "--vanilla", "expansion/report_v3_pooled.R"])])
            continue
        name, folder, pattern, mode = STAGES[code]
        tasks = [(f"{mode}-{y}", v3(mode, str(y))) for y in YEARS
                 if not (OUT / folder / pattern.format(y=y)).exists()]
        base.run_stage(name, tasks)
    base.status["stage"] = "finished" if not base.status["failures"] else "finished with failures"
    base.status["finished"] = datetime.now().isoformat(timespec="seconds")
    base.write_status()
    return 0 if not base.status["failures"] else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:] or ["J", "L", "P", "M"]))
