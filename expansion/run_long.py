"""Expansion v2 driver: run stages 0, A, A2, B and C with at most 4 BelowNormal workers.

Resumable: every task writes an atomic checkpoint, and completed tasks are skipped on rerun.
Progress, failures and the ETA are written to expansion/long-v1/STATUS.json after every task.

    python expansion/run_long.py            (from the repository root)
"""
from __future__ import annotations

import concurrent.futures as cf
import ctypes
import json
import os
import subprocess
import sys
import threading
import time
from datetime import datetime, timedelta
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ["EXP_OUT"]).resolve() if os.environ.get("EXP_OUT") else ROOT / "expansion" / "long-v1"
LOGS = OUT / "logs"
RSCRIPT = os.environ.get("RSCRIPT", r"C:\Program Files\R\R-4.6.1\bin\x64\Rscript.exe")
WORKERS = 4
BELOW_NORMAL = 0x00004000
DEADLINE_HOURS = 18
YEARS = range(int(os.environ.get("EXP_YEAR_MIN", "1995")), 2027)   # v4 sets EXP_YEAR_MIN

lock = threading.Lock()
status: dict = {"started": datetime.now().isoformat(timespec="seconds"), "driver_pid": os.getpid(),
                "priority": "BelowNormal", "max_workers": WORKERS, "stage": "init", "stages": {},
                "failures": [], "running": {}}


def set_own_priority() -> None:
    kernel32 = ctypes.windll.kernel32
    kernel32.SetPriorityClass(kernel32.GetCurrentProcess(), BELOW_NORMAL)


def write_status() -> None:
    with lock:
        status["updated"] = datetime.now().isoformat(timespec="seconds")
        tmp = OUT / "STATUS.json.partial"
        tmp.write_text(json.dumps(status, indent=2), encoding="utf8")
        tmp.replace(OUT / "STATUS.json")


def deadline_passed() -> bool:
    started = datetime.fromisoformat(status["started"])
    return datetime.now() > started + timedelta(hours=DEADLINE_HOURS)


def run_task(stage: str, name: str, args: list[str]) -> bool:
    env = dict(os.environ, OMP_NUM_THREADS="1", OPENBLAS_NUM_THREADS="1", MKL_NUM_THREADS="1")
    for attempt in (1, 2):
        t0 = time.time()
        with (LOGS / f"{stage}-{name}.log").open("a", encoding="utf8") as log:
            proc = subprocess.Popen(args, cwd=ROOT, stdout=log, stderr=subprocess.STDOUT, env=env,
                                    creationflags=BELOW_NORMAL)
            with lock:
                status["running"][str(proc.pid)] = f"{stage}:{name}"
            write_status()
            code = proc.wait()
            with lock:
                status["running"].pop(str(proc.pid), None)
        seconds = time.time() - t0
        with lock:
            s = status["stages"][stage]
            if code == 0:
                s["done"] += 1
                s["seconds"] += seconds
                mean = s["seconds"] / s["done"]
                remaining = s["total"] - s["done"] - s["failed"]
                s["eta_stage"] = (datetime.now() + timedelta(seconds=mean * remaining / WORKERS)).isoformat(timespec="minutes")
        write_status()
        if code == 0:
            return True
    with lock:
        status["stages"][stage]["failed"] += 1
        status["failures"].append({"stage": stage, "task": name, "exit": code})
    write_status()
    return False


def run_stage(stage: str, tasks: list[tuple[str, list[str]]]) -> None:
    status["stage"] = stage
    status["stages"][stage] = {"total": len(tasks), "done": 0, "failed": 0, "seconds": 0.0,
                               "started": datetime.now().isoformat(timespec="seconds")}
    write_status()
    with cf.ThreadPoolExecutor(max_workers=WORKERS) as pool:
        futures = [pool.submit(run_task, stage, name, args) for name, args in tasks if not deadline_passed()]
        for future in cf.as_completed(futures):
            future.result()
    status["stages"][stage]["finished"] = datetime.now().isoformat(timespec="seconds")
    write_status()


def r(*args: str) -> list[str]:
    return [RSCRIPT, "--vanilla", "expansion/worker.R", *args]


def main() -> int:
    set_own_priority()
    LOGS.mkdir(parents=True, exist_ok=True)
    if not (OUT / "returns-wide.csv.gz").exists():
        run_stage("0-download", [("fetch", [sys.executable, "expansion/fetch_long.py"])])
    import csv
    with (OUT / "intake-audit.csv").open(encoding="utf8") as f:
        ok = [row["symbol"] for row in csv.DictReader(f) if row["status"] == "ok" and row["in_universe"] == "True"]
    status["universe_ok"] = len(ok)
    pending = [s for s in ok if not (OUT / "stageA" / f"{s}.rds").exists()]
    batches = [pending[i:i + 6] for i in range(0, len(pending), 6)]
    run_stage("A-volatility", [(b[0], r("vol", *b)) for b in batches])
    if not (OUT / "stageA2" / f"origin-{max(YEARS)}-ewma.rds").exists():
        run_stage("A2-collect", [("collect", r("collect"))])
    if os.environ.get("EXP_SCREEN") == "1" and not (OUT / "excluded-stock-origins.csv").exists():   # v4: screen before scoring
        run_stage("A3-screen", [("screen", [RSCRIPT, "--vanilla", "expansion/screen.R"])])
    score = [(f"{y}-{f}", r("score", str(y), f)) for y in YEARS for f in ("gjr", "ewma")
             if not (OUT / "stageB" / f"score-{y}-{f}.rds").exists()]
    score.sort(key=lambda t: -int(t[0][:4]))   # larger recent cross-sections first
    run_stage("B-score", score)
    if os.environ.get("EXP_NO_REPORT") != "1":
        run_stage("C-report", [("report", [RSCRIPT, "--vanilla", "expansion/report.R"])])
    status["stage"] = "finished" if not status["failures"] else "finished with failures"
    status["finished"] = datetime.now().isoformat(timespec="seconds")
    write_status()
    return 0 if not status["failures"] else 1


if __name__ == "__main__":
    sys.exit(main())
