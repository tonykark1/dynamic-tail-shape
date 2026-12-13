"""Freeze a price-vintage cohort and run the existing marginal models."""
import csv
import hashlib
import json
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from run_dynamic_t_benchmark import ENV, R, ROOT, write

OUT = ROOT/"outputs/dynamic-t-empirical-v1"
PANEL = ROOT/"outputs/equity100-pilot"
EVIDENCE = ROOT/"outputs/dynamic-t-expansion-v1/tracker-evidence"
DISCOVERY = set("AAPL MSFT JPM XOM WMT JNJ AMAT HD KO ABBV".split())
FILTERS = ("gjrGARCH","sGARCH","EWMA")


def read(path):
    with path.open(newline="",encoding="utf-8-sig") as f:
        return list(csv.DictReader(f))


def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f,"sha256").hexdigest()


def immutable(path,payload):
    if path.exists():
        assert path.read_text(encoding="utf-8")==payload,path
    else:
        temp = path.with_suffix(".partial")
        temp.write_text(payload,encoding="utf-8")
        temp.replace(path)


def main(stage):
    start = time.perf_counter()
    OUT.mkdir(exist_ok=True)
    prices = PANEL/"candidate-adjusted-prices.csv"
    quality = EVIDENCE/"exploratory-universe-audit.csv"
    events = EVIDENCE/"price-event-quarantine.csv"
    identity = PANEL/"source-identity.csv"
    flags = {r["symbol"] for r in read(events)}
    checked = {r["symbol"]:r for r in read(quality)}
    census = read(identity)
    assert len(census)==len(checked)==100
    assert len({r["cik"] for r in census})==100
    roster = []
    for row in sorted(census,key=lambda r:r["symbol"]):
        name = row["symbol"]
        if name in DISCOVERY:
            status = "discovery_only"
        elif name in flags:
            status = "quarantine_unresolved_large_move"
        else:
            checks = checked[name]
            assert checks["source_sha256"]==row["source_sha256"]
            assert all(int(checks[k])==0 for k in ["missing","invalid","raw_price_mismatches",
                                                   "panel_dates_absent_from_raw"])
            status = "eligible_exploratory_issuer_matched"
        roster.append(dict(symbol=name,cik=row["cik"],provider_name=row["provider_name"],
            sec_title=row["sec_title"],status=status,source_sha256=row["source_sha256"]))
    # Hash-ranked pilot uses price eligibility only, prior to forecasting.
    eligible = sorted((r for r in roster if r["status"].startswith("eligible")),
                      key=lambda r:hashlib.sha256(("empirical-v1|"+r["symbol"]).encode()).hexdigest())
    if not (OUT/"frozen-roster.csv").exists():
        write(OUT/"frozen-roster.csv",roster)
    assert read(OUT/"frozen-roster.csv")==roster
    if stage=="eligible" and not (OUT/"pilot"/"run-status.json").exists():
        raise RuntimeError("Finish the verified pilot first")
    dest = OUT/stage
    shard_dir = dest/"shards"
    shard_dir.mkdir(parents=True,exist_ok=True)
    selected = eligible[:12] if stage=="pilot" else eligible
    src = [prices,quality,events,identity,OUT/"frozen-roster.csv",Path(__file__),
        ROOT/"work/empirical_expansion.R",*sorted((ROOT/"dynamic-nu-research/R").rglob("*.R"))]
    manifest = json.dumps({"files":{p.relative_to(ROOT).as_posix():digest(p) for p in src},
        "symbols":[r["symbol"] for r in selected],"workers":8,"threads":1},indent=2)
    immutable(dest/"manifest.json",manifest)
    key = hashlib.sha256(manifest.encode()).hexdigest()

    def call(mode,vol,*extra):
        t = time.perf_counter()
        suffix = "-"+extra[0] if mode=="asset" else ""
        log = dest/f"{mode}-{vol}{suffix}.log"
        with log.open("w") as f:
            status = subprocess.run([str(R),"--vanilla","work/empirical_expansion.R",mode,vol,str(dest),key,*extra],
                     cwd=ROOT, env=ENV, stdout=f,stderr=subprocess.STDOUT,timeout=245).returncode
        return dict(mode=mode,filter=vol,status=status,seconds=time.perf_counter()-t)

    def shard(job):
        vol,symbol = job
        path = shard_dir/f"{vol}-{symbol}.rds"
        tag = path.with_suffix(".sha256")
        if path.exists() and tag.exists() and tag.read_text()==f"{key}:{digest(path)}":
            return dict(mode="asset_cached",filter=vol,status=0,seconds=0,symbol=symbol)
        tmp = path.with_suffix(".partial")
        status = call("asset",vol,symbol,str(tmp))
        if status["status"]:
            raise RuntimeError((symbol,status))
        tmp.replace(path)
        tag.write_text(f"{key}:{digest(path)}")
        return dict(**status,symbol=symbol)

    with ThreadPoolExecutor(max_workers=8) as pool:
        stages = list(pool.map(shard,[(vol,r["symbol"]) for r in selected for vol in FILTERS]))
        # Preserve every failed fit and select common successful names by availability only.
        gate = subprocess.run([str(R),"--vanilla","work/empirical_roster_gate.R",str(dest),key],
                              cwd=ROOT,env=ENV,timeout=120)
        gate.check_returncode()
        model_jobs = [(mode,vol) for mode in ("core","neural","evt") for vol in FILTERS]
        stages.extend(pool.map(lambda job:call(*job),model_jobs))
        assert all(r["status"]==0 for r in stages), stages
        stages.extend(pool.map(lambda vol:call("validate",vol), FILTERS))
        assert all(r["status"]==0 for r in stages), stages
    payload = dict(stage=stage,eligible_total=len(eligible),run_names=len(read(dest/"run-roster.csv")),
                   elapsed=time.perf_counter()-start,stages=stages,key=key)
    (dest/"run-status.json").write_text(json.dumps(payload,indent=2))
    print({k:v for k,v in payload.items() if k!="stages"})


if __name__=="__main__":
    main(sys.argv[1])
