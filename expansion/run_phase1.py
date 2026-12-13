"""Part 3 Phase 1 driver: python expansion/run_phase1.py  (PROTOCOL-phase1.md).

Reuses the v2 driver's BelowNormal pool (max 4 workers). Output in EXP_OUT (default expansion/phase1-v1).
"""
from __future__ import annotations

import os
import sys
from pathlib import Path

os.environ.setdefault("EXP_OUT", "expansion/phase1-v1")
sys.path.insert(0, str(Path(__file__).resolve().parent))
import run_long as base  # noqa: E402

REPS_A, BLOCK_A = 100, 10        # stage A replications per cell, replications per job
REPS_B, BLOCK_B = 30, 5          # stage B
STAGE_B_DGPS = (1, 3, 9, 12, 15, 17)


def main() -> int:
    base.set_own_priority()
    base.LOGS.mkdir(parents=True, exist_ok=True)
    base.status.update(version="phase1", requested=["P", "A", "B", "R"])
    r = lambda *a: [base.RSCRIPT, "--vanilla", "expansion/sim_phase1.R", *map(str, a)]  # noqa: E731
    out = base.OUT
    base.run_stage("P-population", [(f"pop{d}", r("pop", d)) for d in range(1, 19)
                                    if not (out / "population" / f"D{d:02d}.rds").exists()])
    jobs = []
    for r1 in range(1, REPS_A + 1, BLOCK_A):   # replication blocks outermost: every cell reaches 50 reps before any reaches 60
        for t in (5, 4, 3, 2, 1):                # largest jobs first within a block
            for n in (2, 1):
                for d in range(1, 19):
                    r2 = r1 + BLOCK_A - 1
                    name = f"D{d:02d}-T{t}-N{n}-r{r1:03d}-{r2:03d}"
                    if not (out / "tasks" / f"{name}.rds").exists():
                        jobs.append((name, r("task", d, t, n, r1, r2)))
    base.run_stage("A-simulate", jobs)
    jobs = []
    for t in (4, 3):
        for d in STAGE_B_DGPS:
            for r1 in range(1, REPS_B + 1, BLOCK_B):
                r2 = r1 + BLOCK_B - 1
                name = f"D{d:02d}-T{t}-N2-r{r1:03d}-{r2:03d}"
                if not (out / "tasksB" / f"{name}.rds").exists():
                    jobs.append((f"B-{name}", r("taskB", d, t, r1, r2)))
    base.run_stage("B-simulate", jobs)
    base.run_stage("R-report", [("report", [base.RSCRIPT, "--vanilla", "expansion/report_phase1.R"])])
    base.status["stage"] = "finished" if not base.status["failures"] else "finished with failures"
    base.write_status()
    return 0 if not base.status["failures"] else 1


if __name__ == "__main__":
    sys.exit(main())
