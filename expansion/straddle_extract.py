"""Straddle backtest extract (PROTOCOL-straddle.md). One streaming pass over the DoltHub option chain.

Keeps rows with 5 <= DTE <= 70 and 0.02 <= |delta| <= 0.98 (deviation 1: 0.2-0.8 lost the entry strike after a move), moves weekend
quote dates to the previous Friday and writes expansion/straddle/data/chain.pkl (gitignored).
"""
import os
from pathlib import Path
import pandas as pd

SRC = Path(os.environ.get("OPTION_CHAIN_CSV", "post-no-preference_options_master_option_chain.csv"))
OUT = Path(__file__).resolve().parent / "straddle" / "data"
OUT.mkdir(parents=True, exist_ok=True)
cols = ["date", "act_symbol", "expiration", "strike", "call_put", "bid", "ask", "vol", "delta"]
dt = {"act_symbol": "category", "call_put": "category", "strike": "float32", "bid": "float32",
      "ask": "float32", "vol": "float32", "delta": "float32"}
parts, n = [], 0
for ch in pd.read_csv(SRC, usecols=cols, dtype=dt, chunksize=5_000_000):
    n += len(ch)
    d = pd.to_datetime(ch["date"]); e = pd.to_datetime(ch["expiration"]); dte = (e - d).dt.days
    ok = (dte >= 5) & (dte <= 70) & ch["delta"].abs().between(0.02, 0.98) & (ch["ask"] >= ch["bid"]) & (ch["bid"] >= 0)
    c = ch.loc[ok, ["act_symbol", "strike", "call_put", "bid", "ask", "vol", "delta"]].copy()
    c["date"] = d[ok].values; c["expiration"] = e[ok].values
    c["act_symbol"] = c["act_symbol"].astype(str); c["call_put"] = (c["call_put"].astype(str) == "Call")
    parts.append(c); print(f"rows {n:,} kept {sum(len(p) for p in parts):,}", flush=True)
df = pd.concat(parts, ignore_index=True); del parts
wd = df["date"].dt.weekday
df.loc[wd == 5, "date"] -= pd.Timedelta(days=1); df.loc[wd == 6, "date"] -= pd.Timedelta(days=2)
df = df.rename(columns={"act_symbol": "symbol", "call_put": "is_call"})
df["symbol"] = df["symbol"].str.replace("/", ".", regex=False).astype("category")
df = df.drop_duplicates(["symbol", "date", "expiration", "strike", "is_call"], keep="last")
df.to_pickle(OUT / "chain.pkl")
print("done", len(df), df["date"].min(), df["date"].max(), df["symbol"].nunique())
