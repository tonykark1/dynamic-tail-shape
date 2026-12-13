"""Simulation v2 driver (PROTOCOL-sim2.md): 12 cells x 300 replications, interleaved by replication, then the report.

Reuses the v2 driver's BelowNormal pool (max 4 workers). No new task starts after 11.5 h; STATUS.json is updated throughout.
"""
from __future__ import annotations

import concurrent.futures as cf
import os
import sys
from datetime import datetime, timedelta
from pathlib import Path

os.environ.setdefault("EXP_OUT", "expansion/sim2-v1")
sys.path.insert(0, str(Path(__file__).resolve().parent))
import run_long as base  # noqa: E402

CELLS = [("E", 0, 1000), ("E", .1, 1000), ("E", .25, 1000), ("E", .5, 1000),
         ("G", 0, 1000), ("G", .25, 1000), ("G", .5, 1000), ("G", 1.0, 1000),
         ("E", 0, 2500), ("E", .25, 2500), ("G", 0, 2500), ("G", .5, 2500)]
REPS = int(os.environ.get("SIM2_REPS", "300"))
STOP_AFTER = timedelta(hours=float(os.environ.get("SIM2_HOURS", "11.5")))


def main() -> int:
    base.set_own_priority()
    base.LOGS.mkdir(parents=True, exist_ok=True)
    stop_at = datetime.now() + STOP_AFTER
    base.status["stop_new_tasks_at"] = stop_at.isoformat(timespec="minutes")
    tasks = [(f"c{c:02d}-r{r:03d}", [base.RSCRIPT, "--vanilla", "expansion/sim2.R", f, str(s), str(n), str(c), str(r)])
             for r in range(1, REPS + 1) for c, (f, s, n) in enumerate(CELLS, start=1)
             if not (base.OUT / "tasks" / f"c{c:02d}-r{r:03d}.rds").exists()]
    stage = "S2-simulate"
    base.status["stage"] = stage
    base.status["stages"][stage] = {"total": len(tasks), "done": 0, "failed": 0, "skipped_deadline": 0, "seconds": 0.0,
                                    "started": datetime.now().isoformat(timespec="seconds")}
    base.write_status()

    def guarded(name: str, args: list[str]) -> None:
        if datetime.now() > stop_at:
            with base.lock:
                base.status["stages"][stage]["skipped_deadline"] += 1
            return
        base.run_task(stage, name, args)

    with cf.ThreadPoolExecutor(max_workers=base.WORKERS) as pool:
        for f in cf.as_completed([pool.submit(guarded, n, a) for n, a in tasks]):
            f.result()
    base.status["stages"][stage]["finished"] = datetime.now().isoformat(timespec="seconds")
    base.write_status()
    base.run_stage("S2-report", [("report", [base.RSCRIPT, "--vanilla", "expansion/sim2_report.R"])])
    base.status["stage"] = "finished" if not base.status["failures"] else "finished with failures"
    base.status["finished"] = datetime.now().isoformat(timespec="seconds")
    base.write_status()
    return 0 if not base.status["failures"] else 1


if __name__ == "__main__":
    sys.exit(main())
