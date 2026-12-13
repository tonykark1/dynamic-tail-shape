"""Part 3 oracle pilot driver: python expansion/run_oracle.py  (PROTOCOL-oracle-pilot.md).

Reuses the v2 driver's BelowNormal pool (max 4 workers). Output in EXP_OUT (default expansion/oracle-pilot-v1).
"""
from __future__ import annotations

import os
import sys
from pathlib import Path

os.environ.setdefault("EXP_OUT", "expansion/oracle-pilot-v1")
sys.path.insert(0, str(Path(__file__).resolve().parent))
import run_long as base  # noqa: E402


def main() -> int:
    base.set_own_priority()
    base.LOGS.mkdir(parents=True, exist_ok=True)
    base.status.update(version="oracle-pilot", requested=["P", "S", "R"])
    r = lambda *a: [base.RSCRIPT, "--vanilla", "expansion/sim_oracle.R", *map(str, a)]  # noqa: E731
    if not (base.OUT / "population.rds").exists():
        base.run_stage("P-population", [("pop", r("pop"))])
    tasks = [(f"A{a}-T{t}-N{n}-r{k:02d}", r("task", a, t, n, k)) for n in (3, 2, 1) for t in (3, 2, 1) for a in (1, 2, 3, 4)
             for k in range(1, 21) if not (base.OUT / "tasks" / f"A{a}-T{t}-N{n}-r{k:02d}.rds").exists()]
    base.run_stage("S-simulate", tasks)
    base.run_stage("R-report", [("report", [base.RSCRIPT, "--vanilla", "expansion/report_oracle.R"])])
    base.status["stage"] = "finished" if not base.status["failures"] else "finished with failures"
    base.write_status()
    return 0 if not base.status["failures"] else 1


if __name__ == "__main__":
    sys.exit(main())
