from pathlib import Path
import csv, hashlib, json, math
from datetime import datetime, timezone
ROOT=Path("outputs/tailrisk-decade-v1")
OUT=Path("dynamic-nu-research/results")
SYMBOLS="AAPL MSFT JPM XOM WMT JNJ AMAT HD KO ABBV".split()
rows=list(csv.DictReader((ROOT/"candidate-adjusted-prices.csv").open()))
dates=[r["date"] for r in rows]
assert dates==sorted(set(dates)) and all(datetime.fromisoformat(d).weekday()<5 for d in dates)
def sha(path):
    with path.open("rb") as f:return hashlib.file_digest(f,"sha256").hexdigest()
results=[]
for symbol in SYMBOLS:
    path=ROOT/"raw"/(symbol+".json")
    meta=json.loads(path.with_suffix(".metadata.json").read_text(encoding="utf-8-sig"))
    signature=sha(path)
    assert signature==meta["sha256"].lower()
    chart=json.loads(path.read_bytes())["chart"]["result"][0]
    adj=chart["indicators"]["adjclose"][0]["adjclose"]
    source={datetime.fromtimestamp(ts,timezone.utc).date().isoformat():p for ts,p in zip(chart["timestamp"],adj,strict=True)}
    changes=[abs(float(r[symbol])-source[r["date"]]) for r in rows]
    assert max(changes)<1e-10 and all(float(r[symbol])>0 for r in rows)
    a=[float(r[symbol]) for r in rows]
    results.append(dict(symbol=symbol,sha256=signature,download=meta["downloaded_utc"],
        first=dates[0],last=dates[-1],prices=len(rows),missing=0,max_adjusted_difference=max(changes),
        zero_returns=sum(x==y for x,y in zip(a,a[1:])),dividends=len(chart.get("events",{}).get("dividends",{})),
        splits=len(chart.get("events",{}).get("splits",{}))))
assert len(list(csv.DictReader((ROOT/"adjustment-review.csv").open())))==0
with (OUT/"data-audit.csv").open("w",newline="",encoding="utf8") as f:
    writer=csv.DictWriter(f,fieldnames=results[0].keys());writer.writeheader();writer.writerows(results)
print("Prices",len(rows),"daily returns",len(rows)-1,"asset count",len(results),"SHA256",sha(ROOT/"candidate-adjusted-prices.csv"))
print({k:sum(1 for d in dates[1:] if p(d)) for k,p in {
    "train":lambda d:d<"2017-01-01","validation":lambda d:"2017-01-01"<=d<"2020-01-01",
    "test":lambda d:d>="2020-01-01"}.items()})
