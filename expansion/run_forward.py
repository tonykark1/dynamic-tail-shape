"""Forward test driver (PROTOCOL-forward-2027.md). Every step refuses to overwrite frozen parameters.

    python expansion/run_forward.py download 2027 SNAPSHOT END       SNAPSHOT is a folder name such as fit-2027 or q1-2027, END = YYYY-MM-DD
    python expansion/run_forward.py fit      2027 SNAPSHOT           fits on the last 1,000 sessions up to the end of 2026, writes parameters and their SHA-256
    python expansion/run_forward.py score    2027 SNAPSHOT[,EARLIER...]   checks the hashes, then scores the sessions of 2027
                                                                     stocks missing from SNAPSHOT come from the first EARLIER one that has them
"""
import csv
import hashlib
import os
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BASE = Path(os.environ.get("FW_BASE", ROOT / "expansion" / "forward"))
RSCRIPT = r"C:\Program Files\R\R-4.6.1\bin\x64\Rscript.exe"
MARKETS = {  # reference symbol (session calendar), time zone, currencies: as launch_v5.ps1 and fetch_long.py
    "us": ("KO", "America/New_York", "USD"), "uk": ("HSBA.L", "Europe/London", "GBp,GBP"), "de": ("SIE.DE", "Europe/Berlin", "EUR"),
    "fr": ("TTE.PA", "Europe/Paris", "EUR"), "ch": ("NESN.SW", "Europe/Zurich", "CHF"), "nl": ("ASML.AS", "Europe/Amsterdam", "EUR"),
    "es": ("SAN.MC", "Europe/Madrid", "EUR"), "it": ("ENI.MI", "Europe/Rome", "EUR"), "se": ("VOLV-B.ST", "Europe/Stockholm", "SEK"),
    "jp": ("7203.T", "Asia/Tokyo", "JPY"), "au": ("BHP.AX", "Australia/Sydney", "AUD"), "hk": ("0005.HK", "Asia/Hong_Kong", "HKD"),
    "gr": ("ETE.AT", "Europe/Athens", "EUR"), "ca": ("RY.TO", "America/Toronto", "CAD"), "in": ("RELIANCE.NS", "Asia/Kolkata", "INR"),
    "kr": ("005930.KS", "Asia/Seoul", "KRW"), "br": ("PETR4.SA", "America/Sao_Paulo", "BRL")}


def sha(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def call(args: list[str], env: dict, log: Path) -> int:
    log.parent.mkdir(parents=True, exist_ok=True)
    with log.open("a", encoding="utf8") as f:
        return subprocess.run(args, cwd=ROOT, env=env, stdout=f, stderr=subprocess.STDOUT, creationflags=subprocess.BELOW_NORMAL_PRIORITY_CLASS).returncode


def download(year: str, snap: str, end: str) -> int:
    with (ROOT / "expansion" / "forward" / "universe-forward.csv").open(encoding="utf8") as f:
        rows = list(csv.DictReader(f))
    bad = 0
    for k, (ref, tz, cur) in MARKETS.items():   # one market at a time: one polite connection to the provider
        out = BASE / snap / k
        out.mkdir(parents=True, exist_ok=True)
        (out / "universe.csv").write_text("ticker\n" + "".join(r["symbol"] + "\n" for r in rows if r["panel"] == k), encoding="ascii")
        p2 = int(datetime.fromisoformat(end).replace(tzinfo=timezone.utc).timestamp()) + 2 * 86400
        env = dict(os.environ, EXP_OUT=str(out), EXP_UNIVERSE=str(out / "universe.csv"), EXP_REF=ref, EXP_TZ=tz, EXP_CURRENCY=cur, EXP_END=end, EXP_PERIOD2=str(p2), RG_DATA=str(BASE / snap / "range"))
        if k != "us":
            env["EXP_KEEP_DOTS"] = "1"
        code = call([sys.executable, "expansion/fetch_long.py"], env, BASE / snap / "logs" / f"{k}.log")
        if not code:
            code = call([sys.executable, "-c", "import gzip,sys,pathlib\nfor n in ('returns-wide','adjflag-wide'):\n p=pathlib.Path(sys.argv[1]); (p/(n+'.csv')).write_bytes(gzip.decompress((p/(n+'.csv.gz')).read_bytes()))", str(out)], env, BASE / snap / "logs" / f"{k}.log")
        code = code or call([sys.executable, "expansion/range_export.py", str(out)], env, BASE / snap / "logs" / f"{k}.log")
        print(k, "exit", code, flush=True)
        bad += bool(code)
    return bad


def model(step: str, year: str, snap: str) -> int:
    fits = BASE / f"fits-{year}"
    if step == "score":   # parameters must be the ones published in January
        with (fits / "SHA256.csv").open(encoding="utf8") as f:
            for r in csv.DictReader(f):
                if sha(fits / r["file"]) != r["sha256"]:
                    raise SystemExit(f"{r['file']} differs from its published hash")
    arg = f"{int(year) - 1}-12-31" if step == "fit" else year
    snaps = snap.split(",")

    def one(k: str) -> int:
        code = call([RSCRIPT, "--vanilla", "expansion/forward.R", step, k, arg, str(fits)] + [str(x) for s in snaps for x in (BASE / s / k, BASE / s / "range" / "data" / f"{k}.csv.gz")], dict(os.environ), BASE / "logs" / f"{step}-{year}-{k}.log")
        print(k, "exit", code, flush=True)
        return code
    with ThreadPoolExecutor(4) as pool:
        bad = sum(map(bool, pool.map(one, [k for k in MARKETS if (BASE / snaps[0] / k).exists()])))
    if step == "fit" and not bad:
        with (fits / "SHA256.csv").open("w", newline="", encoding="utf8") as f:
            w = csv.writer(f)
            w.writerow(["file", "sha256"])
            w.writerows([p.name, sha(p)] for p in sorted(fits.glob("*-*.*")) if p.name.startswith(("fit-", "params-", "excluded-")))
    return bad


if __name__ == "__main__":
    step, year, snap = sys.argv[1:4]
    sys.exit(bool(download(year, snap, sys.argv[4]) if step == "download" else model(step, year, snap)))
