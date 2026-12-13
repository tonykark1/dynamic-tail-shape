"""Build a daily 30-day implied-moments panel from the DoltHub options chain.

One streaming pass over the 10 GB CSV. Per symbol and quote date it keeps the
expiry closest to 30 calendar days (14-60 DTE) and takes the nearest-delta
contracts for ATM (|delta| 0.5), 25-delta put and 25-delta call.

Cleaning: bid > 0, ask >= bid, 0 < IV < 5, quote date before expiry,
relative spread <= 1. Weekend-labelled quote dates are moved to the
previous Friday (they hold Friday's close).
"""
import sys
from pathlib import Path

import numpy as np
import pandas as pd

import os
SRC = Path(os.environ["DTS_OPTION_CHAIN"])
OUT = Path(__file__).resolve().parent / "out"
OUT.mkdir(exist_ok=True)

cols = ["date", "act_symbol", "expiration", "call_put", "bid", "ask", "vol", "delta"]
dtypes = {"act_symbol": "category", "call_put": "category", "bid": "float32",
          "ask": "float32", "vol": "float32", "delta": "float32"}

stats = {"rows": 0, "kept": 0}
parts = []
for ch in pd.read_csv(SRC, usecols=cols, dtype=dtypes, chunksize=5_000_000):
    stats["rows"] += len(ch)
    d = pd.to_datetime(ch["date"])
    e = pd.to_datetime(ch["expiration"])
    dte = (e - d).dt.days
    ok = ((ch["bid"] > 0) & (ch["ask"] >= ch["bid"]) & (ch["vol"] > 0) & (ch["vol"] < 5)
          & (dte >= 14) & (dte <= 60)
          & ((ch["ask"] - ch["bid"]) / ((ch["ask"] + ch["bid"]) / 2) <= 1.0)
          & (ch["delta"].abs().between(0.10, 0.65)))
    ch = ch.loc[ok, ["act_symbol", "call_put", "vol", "delta"]].copy()
    ch["date"] = d[ok].values
    ch["dte"] = dte[ok].astype("int16").values
    ch["act_symbol"] = ch["act_symbol"].astype(str)
    ch["call_put"] = ch["call_put"].astype(str)
    stats["kept"] += len(ch)
    parts.append(ch)
    print(f"rows {stats['rows']:,} kept {stats['kept']:,}", flush=True)

df = pd.concat(parts, ignore_index=True)
del parts

# weekend labels -> previous Friday
wd = df["date"].dt.weekday
df.loc[wd == 5, "date"] -= pd.Timedelta(days=1)
df.loc[wd == 6, "date"] -= pd.Timedelta(days=2)

# expiry closest to 30 DTE per symbol-date
key = ["act_symbol", "date"]
df["dd"] = (df["dte"] - 30).abs()
best = df.groupby(key, sort=False)["dd"].transform("min")
df = df[df["dd"] == best]
# ties (two expiries equally close): keep the shorter one
mindte = df.groupby(key, sort=False)["dte"].transform("min")
df = df[df["dte"] == mindte]


def nearest(sub, target, name):
    sub = sub.assign(dist=(sub["delta"] - target).abs())
    sub = sub.sort_values("dist").drop_duplicates(key)
    sub = sub[sub["dist"] <= 0.10]
    return sub.set_index(key)["vol"].rename(name)


calls = df[df["call_put"] == "Call"]
puts = df[df["call_put"] == "Put"]
atm_c = nearest(calls, 0.50, "atm_c")
atm_p = nearest(puts, -0.50, "atm_p")
c25 = nearest(calls, 0.25, "iv25c")
p25 = nearest(puts, -0.25, "iv25p")
dte = df.groupby(key)["dte"].first()

panel = pd.concat([dte, atm_c, atm_p, c25, p25], axis=1)
panel["atm"] = panel[["atm_c", "atm_p"]].mean(axis=1)
panel = panel.dropna(subset=["atm", "iv25c", "iv25p"])
panel["rr25"] = panel["iv25c"] - panel["iv25p"]            # < 0 means left skew
panel["bf25"] = (panel["iv25c"] + panel["iv25p"]) / 2 - panel["atm"]  # smile curvature
panel["bf25_rel"] = panel["bf25"] / panel["atm"]            # implied tail-thickness proxy
panel["rr25_rel"] = panel["rr25"] / panel["atm"]
panel = panel.reset_index().rename(columns={"act_symbol": "symbol"})
panel.to_csv(OUT / "implied_moments_30d.csv.gz", index=False, float_format="%.5f")
print(stats, "panel rows", len(panel), "symbols", panel["symbol"].nunique(),
      "dates", panel["date"].nunique())
