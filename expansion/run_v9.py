"""Expansion v9 driver (PROTOCOL-v9-lstm.md): python expansion/run_v9.py [primary|m4c] [workers]

Runs expansion/lstm_v9.py for every US test year with up to WORKERS concurrent GPU processes, years in an
interleaved order so that a partial run spans the sample. Logs go to expansion/v9-lstm/logs/.
"""
import os, subprocess, sys, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = Path(os.environ.get("V9_ROOT", HERE / "v9-lstm"))
PY = sys.executable
INPUTS = Path(os.environ.get("V9_INPUTS", ROOT / "inputs"))
YEARS = sorted(int(p.stem) for p in INPUTS.glob("[0-9][0-9][0-9][0-9].json"))
if os.environ.get("V9_ONLY"):   # v9-5 pilot: comma-separated subset of years
    YEARS = sorted(int(y) for y in os.environ["V9_ONLY"].split(","))


def interleaved(years):
    bits = (len(years) - 1).bit_length()
    rev = lambda i: int(format(i, f"0{bits}b")[::-1], 2)
    return [years[i] for i in sorted(range(len(years)), key=rev)]


def task(year, mode):
    tag = {"primary": "final", "m4c": "m4c", "full": "full", "fz": "final"}[mode]
    if (ROOT / tag / f"{year}.json").exists():
        return year, 0
    args = [PY, str(HERE / "lstm_v9.py"), str(year), "--tag", tag]
    if mode == "m4c":
        args += ["--configs", "m4", "--seeds-tune", "10"]
    if mode == "full":
        args += ["--configs", "full"]
    if mode == "fz":   # v9-5: FZ0 loss (set V9_LOSS=fz), sizes fixed to the M4G choice per year
        args += ["--config-from", os.environ["V9_CONFIG_FROM"]]
    log = ROOT / "logs" / f"{tag}-{year}.log"
    log.parent.mkdir(parents=True, exist_ok=True)
    with open(log, "a") as f:
        rc = subprocess.call(args, stdout=f, stderr=subprocess.STDOUT, cwd=HERE.parent)
    print(time.strftime("%H:%M:%S"), mode, year, "exit", rc, flush=True)
    return year, rc


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) > 1 else "primary"
    workers = int(sys.argv[2]) if len(sys.argv) > 2 else 5
    order = interleaved(YEARS)
    print("order", order, flush=True)
    with ThreadPoolExecutor(workers) as ex:
        res = list(ex.map(lambda y: task(y, mode), order))
    bad = [y for y, rc in res if rc]
    print("finished", mode, "failures", bad, flush=True)
    sys.exit(1 if bad else 0)
