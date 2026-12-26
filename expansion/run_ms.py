"""Markov-switching study driver (PROTOCOL-msgarch.md): one BelowNormal task per panel-year, resumable, then the report.

    python expansion/run_ms.py [WORKERS]
"""
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RSCRIPT = r"C:\Program Files\R\R-4.6.1\bin\x64\Rscript.exe"
OUT = ROOT / "expansion" / "msgarch"
PANELS = {"us": "long-v1", **{k: f"intl-v1/{k}" for k in "uk de fr ch nl es it se jp au hk gr".split()}, **{k: f"v7-markets/{k}" for k in "ca in kr br".split()}}


def run(task):
    panel, year = task
    if (OUT / "stage" / f"{panel}-{year}.rds").exists():
        return 0
    with (OUT / "logs" / f"{panel}-{year}.log").open("w", encoding="utf8") as log:
        code = subprocess.run([RSCRIPT, "--vanilla", "expansion/worker_ms.R", panel, str(year)], cwd=ROOT, stdout=log, stderr=subprocess.STDOUT,
                              creationflags=subprocess.BELOW_NORMAL_PRIORITY_CLASS).returncode
    print(f"{datetime.now():%H:%M:%S} {panel} {year} exit {code}", flush=True)
    return code


if __name__ == "__main__":
    (OUT / "logs").mkdir(parents=True, exist_ok=True)
    tasks = [(k, int(re.search(r"origin-(\d{4})-gjr", f.name)[1])) for k, d in PANELS.items() for f in (ROOT / "expansion" / d / "stageA2").glob("origin-*-gjr.rds")
             if (ROOT / "expansion" / d / "stageB" / f.name.replace("origin", "score")).exists()]
    tasks.sort(key=lambda t: ({"us": 0, "kr": 1, "jp": 1, "au": 1}.get(t[0], 2), -t[1]))   # large panels first
    with ThreadPoolExecutor(int(sys.argv[1]) if len(sys.argv) > 1 else 4) as pool:
        codes = list(pool.map(run, tasks))
    bad = [t for t, c in zip(tasks, codes) if c]
    print(f"{len(tasks)} panel-years, {len(bad)} failed: {bad}", flush=True)
    sys.exit(bool(bad))
