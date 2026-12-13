"""Mechanism simulation driver (PROTOCOL-sim.md): 2 DGPs x 20 replications, then the report.

Reuses the v2 driver's BelowNormal pool (max 4 workers). Run with EXP_OUT=expansion/sim-mechanism-v1.
"""
from __future__ import annotations

import os
import sys
from datetime import datetime
from pathlib import Path

os.environ.setdefault("EXP_OUT", "expansion/sim-mechanism-v1")
sys.path.insert(0, str(Path(__file__).resolve().parent))
import run_long as base  # noqa: E402


def main() -> int:
    base.set_own_priority()
    base.LOGS.mkdir(parents=True, exist_ok=True)
    tasks = [(f"{d}-{r:02d}", [base.RSCRIPT, "--vanilla", "expansion/sim_mechanism.R", d, str(r)])
             for r in range(1, 21) for d in ("const", "dyn")
             if not (base.OUT / "tasks" / f"{d}-{r:02d}.rds").exists()]
    base.run_stage("S-simulate", tasks)
    base.run_stage("S-report", [("report", [base.RSCRIPT, "--vanilla", "expansion/sim_report.R"])])
    base.status["stage"] = "finished" if not base.status["failures"] else "finished with failures"
    base.status["finished"] = datetime.now().isoformat(timespec="seconds")
    base.write_status()
    return 0 if not base.status["failures"] else 1


if __name__ == "__main__":
    sys.exit(main())
