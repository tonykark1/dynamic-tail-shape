"""Multi-horizon study driver (PROTOCOL-horizons.md): python expansion/run_horizons.py [--only us_primary,...]

Task order: US primary, US Monte Carlo replicate, Europe primary (7 markets), US overlapping.
At most 4 BelowNormal Rscript workers; finished tasks (existing output files) are skipped, so the run is resumable.
Status goes to expansion/horizons/STATUS.json, per-task logs to expansion/horizons/logs/.
"""
from __future__ import annotations

import json
import os
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
RES = REPO / "expansion" / "horizons"
RSCRIPT = r"C:\Program Files\R\R-4.6.1\bin\x64\Rscript.exe"
WORKERS = 4
BELOW_NORMAL = 0x00004000
EUROPE = ["uk", "de", "fr", "ch", "nl", "es", "it"]
DIRS = {"primary": "stageH", "overlap": "stageH-ov", "mc": "stageH-mc", "m4000": "stageH-m4000"}


def years(panel: str) -> list[int]:
    a2 = REPO / "expansion" / panel / "stageA2"
    return sorted((int(p.name.split("-")[1]) for p in a2.glob("origin-*-gjr.rds")), reverse=True)


def tasks() -> list[tuple[str, str, str, int]]:
    out = [("us_primary", "long-v1", "primary", y) for y in years("long-v1")]
    out += [("us_mc", "long-v1", "mc", y) for y in years("long-v1") if y % 4 == 0]
    for m in EUROPE:
        out += [(f"{m}_primary", f"intl-v1/{m}", "primary", y) for y in years(f"intl-v1/{m}")]
    out += [("us_overlap", "long-v1", "overlap", y) for y in years("long-v1")]
    out += [("us_m4000", "long-v1", "m4000", y) for y in (2024, 2016, 2008, 2000)]   # deviation 1 (post hoc)
    return out


def main() -> None:
    only = set(sys.argv[sys.argv.index("--only") + 1].split(",")) if "--only" in sys.argv else None
    todo = [t for t in tasks() if (only is None or t[0] in only)
            and not (REPO / "expansion" / t[1] / DIRS[t[2]] / f"hz-{t[3]}.rds").exists()]
    (RES / "logs").mkdir(parents=True, exist_ok=True)
    status = {"started": datetime.now().isoformat(timespec="seconds"), "total": len(todo), "done": 0, "failed": []}
    running: list[tuple[subprocess.Popen, tuple, int]] = []
    queue = [(t, 0) for t in todo]

    def write_status() -> None:
        status["updated"] = datetime.now().isoformat(timespec="seconds")
        status["running"] = [f"{t[0]} {t[3]}" for _, t, _ in running]
        tmp = RES / "STATUS.json.partial"
        tmp.write_text(json.dumps(status, indent=2), encoding="utf8")
        tmp.replace(RES / "STATUS.json")

    while queue or running:
        while queue and len(running) < WORKERS:
            t, tries = queue.pop(0)
            env = dict(os.environ, EXP_OUT=f"expansion/{t[1]}")
            log = open(RES / "logs" / f"{t[0]}-{t[3]}.log", "a", encoding="utf8")
            p = subprocess.Popen([RSCRIPT, "--vanilla", "expansion/worker_horizons.R", t[2], str(t[3])], cwd=REPO, env=env,
                                 stdout=log, stderr=subprocess.STDOUT, creationflags=BELOW_NORMAL)
            running.append((p, t, tries))
        time.sleep(5)
        still = []
        for p, t, tries in running:
            if p.poll() is None:
                still.append((p, t, tries))
            elif p.returncode == 0:
                status["done"] += 1
            elif tries < 1:
                queue.append((t, tries + 1))
            else:
                status["failed"].append(f"{t[0]} {t[3]} exit {p.returncode}")
        running[:] = still
        write_status()
    status["finished"] = datetime.now().isoformat(timespec="seconds")
    write_status()


if __name__ == "__main__":
    main()
