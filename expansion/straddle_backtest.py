"""Delta-hedged weekly straddle backtest (expansion/PROTOCOL-straddle.md).

python -I expansion/straddle_backtest.py [--smoke N]
Reads expansion/straddle/data/{chain.pkl, gjr_sigma.csv} and expansion/long-v1/returns-wide.csv.
Writes expansion/straddle/positions.pkl (gitignored) and, unless --smoke, the aggregates
expansion/straddle/{weekly.csv, summary.csv, RESULTS-straddle.md}.
"""
import sys
from pathlib import Path
import numpy as np
import pandas as pd

REPO = Path(__file__).resolve().parent.parent
D = REPO / "expansion" / "straddle"
SMOKE = int(sys.argv[sys.argv.index("--smoke") + 1]) if "--smoke" in sys.argv else 0
LAST = pd.Timestamp("2026-08-20")

ch = pd.read_pickle(D / "data" / "chain.pkl")
ret = pd.read_csv(REPO / "expansion" / "long-v1" / "returns-wide.csv", index_col=0, parse_dates=True).sort_index()
sig = pd.read_csv(D / "data" / "gjr_sigma.csv", parse_dates=["date"])
syms = sorted(set(ch["symbol"].astype(str).unique()) & set(ret.columns))
if SMOKE:
    syms = syms[:SMOKE]
ch = ch[ch["symbol"].astype(str).isin(syms)].copy()
ch["symbol"] = ch["symbol"].astype(str)
ch["mid"] = (ch["bid"] + ch["ask"]) / 2

# global quote calendar: dates on which at least 100 symbols (or most in a smoke run) are quoted
cnt = ch.groupby("date")["symbol"].nunique()
cal = cnt[cnt >= min(100, max(5, len(syms) // 2))].index.sort_values()
iso = pd.DataFrame({"date": cal, "wk": [f"{d.isocalendar()[0]}-{d.isocalendar()[1]:02d}" for d in cal]})
entries = iso.groupby("wk")["date"].min().sort_values().reset_index(drop=True)
weeks = pd.DataFrame({"entry": entries.iloc[:-1].values, "exit": entries.iloc[1:].values})
weeks = weeks[weeks["exit"] <= LAST].reset_index(drop=True)
prev_q = pd.Series(cal[:-1], index=cal[1:])                    # previous global quote date

# ---- entry selection -------------------------------------------------------------------------
E = ch[ch["date"].isin(weeks["entry"])].copy()
E["dte"] = (E["expiration"] - E["date"]).dt.days
E = E[(E["dte"] >= 14) & (E["dte"] <= 60)]
E = E[(E["bid"] > 0) & (E["ask"] >= E["bid"]) & ((E["ask"] - E["bid"]) / E["mid"] <= 1.0)]
E["dd"] = (E["dte"] - 30).abs()
k = ["symbol", "date"]
E = E[E["dd"] == E.groupby(k)["dd"].transform("min")]
E = E[E["dte"] == E.groupby(k)["dte"].transform("min")]
c = E[E["is_call"]].set_index(["symbol", "date", "expiration", "strike"])
p = E[~E["is_call"]].set_index(["symbol", "date", "expiration", "strike"])
P = c[["bid", "ask", "mid", "vol", "delta"]].join(p[["bid", "ask", "mid", "vol", "delta"]], how="inner", lsuffix="_c", rsuffix="_p").reset_index()
P["dist"] = (P["delta_c"] - 0.5).abs()
P = P.sort_values(["symbol", "date", "dist", "strike"]).drop_duplicates(["symbol", "date"]).drop(columns="dist")
P = P.rename(columns={"date": "entry"}).merge(weeks, on="entry")
P["pid"] = np.arange(len(P))

# ---- valuation path --------------------------------------------------------------------------
Q = ch.merge(P[["pid", "symbol", "expiration", "strike", "entry", "exit"]], on=["symbol", "expiration", "strike"])
Q = Q[(Q["date"] >= Q["entry"]) & (Q["date"] <= Q["exit"])]
Qc = Q[Q["is_call"]].set_index(["pid", "date"])[["bid", "ask", "mid", "delta", "vol"]]
Qp = Q[~Q["is_call"]].set_index(["pid", "date"])[["bid", "ask", "mid", "delta", "vol"]]
V = Qc.join(Qp, how="outer", lsuffix="_c", rsuffix="_p").reset_index()
# full path on the global calendar
wd = pd.concat([pd.DataFrame({"entry": e, "date": cal[(cal >= e) & (cal <= x)]}) for e, x in zip(weeks["entry"], weeks["exit"])])
path = P[["pid", "symbol", "strike", "entry", "exit"]].merge(wd, on="entry")
path = path.merge(V, on=["pid", "date"], how="left").sort_values(["pid", "date"])
path["S"] = path["mid_c"] - path["mid_p"] + path["strike"]
path["Delta"] = path["delta_c"] + path["delta_p"]
path[["S", "Delta"]] = path.groupby("pid")[["S", "Delta"]].ffill()
# stock log return from date k to the next path date: cumulative sums of daily returns
lr = ret[syms] / 100.0
cum = lr.fillna(0).cumsum()
miss = lr.isna().astype(int).cumsum()
def lookup(frame, dates, symbols):
    ix = frame.index.get_indexer(dates, method="pad")
    cols = frame.columns.get_indexer(symbols)
    out = frame.to_numpy()[ix, cols].astype(float)
    out[(ix < 0) | (cols < 0)] = np.nan
    return out
path["cum"] = lookup(cum, path["date"].values, path["symbol"].values)
path["mis"] = lookup(miss, path["date"].values, path["symbol"].values)
g = path.groupby("pid")
path["R"] = g["cum"].shift(-1) - path["cum"]
path["badR"] = (g["mis"].shift(-1) - path["mis"]) > 0
path["hedge_k"] = -path["Delta"] * path["S"] * np.expm1(path["R"])
H = path.groupby("pid").agg(hedge=("hedge_k", lambda x: x.iloc[:-1].sum(min_count=0)),
                             bad=("badR", lambda x: bool(x.iloc[:-1].any())),
                             nanh=("hedge_k", lambda x: bool(x.iloc[:-1].isna().any())),
                             nq=("mid_c", lambda x: int(x.notna().sum())))
X = path[path["date"] == path["exit"]].set_index("pid")[["bid_c", "ask_c", "mid_c", "bid_p", "ask_p", "mid_p", "vol_c", "vol_p"]]
X.columns = [f"x_{c}" for c in X.columns]
P = P.set_index("pid").join(H).join(X)
P["S0"] = P["mid_c"] - P["mid_p"] + P["strike"]
P["ok"] = P[["x_mid_c", "x_mid_p"]].notna().all(axis=1) & ~P["bad"] & ~P["nanh"] & (P["S0"] > 0)

# ---- P&L per dollar of underlying ----------------------------------------------------------------
P["long_mid"] = (P["x_mid_c"] + P["x_mid_p"] - P["mid_c"] - P["mid_p"] + P["hedge"]) / P["S0"]
P["long_full"] = (P["x_bid_c"] + P["x_bid_p"] - P["ask_c"] - P["ask_p"] + P["hedge"]) / P["S0"]
P["short_full"] = (P["bid_c"] + P["bid_p"] - P["x_ask_c"] - P["x_ask_p"] - P["hedge"]) / P["S0"]
P["short_mid"] = -P["long_mid"]
P["long_half"] = (P["long_mid"] + P["long_full"]) / 2
P["short_half"] = (P["short_mid"] + P["short_full"]) / 2
P["crush"] = ((P["x_vol_c"] + P["x_vol_p"]) / (P["vol_c"] + P["vol_p"])) <= 0.8

# ---- signal ----------------------------------------------------------------------------------
sig = sig[sig["symbol"].isin(syms)].sort_values(["symbol", "date"])
SG = {s: t for s, t in sig.groupby("symbol")}
def sigma_after(df_dates, df_syms, strict):
    out = np.full(len(df_dates), np.nan)
    for s, idx in pd.Series(range(len(df_syms))).groupby(np.asarray(df_syms)):
        t = SG.get(s)
        if t is None:
            continue
        pos = np.searchsorted(t["date"].values, np.asarray(df_dates)[idx.values], side="right" if strict else "left")
        good = pos < len(t)
        vals = np.full(len(idx), np.nan); vals[good] = t["sigma"].values[pos[good]]
        out[idx.values] = vals
    return out
P = P.reset_index()
P["iv"] = (P["vol_c"] + P["vol_p"]) / 2
P["sigma"] = sigma_after(P["entry"].values, P["symbol"].values, strict=True)     # forecast for the day after entry
P["s"] = np.log(np.sqrt(252) * P["sigma"] / 100 / P["iv"])
# lag variant: IV of the same contracts at the previous quote date, sigma forecast for the entry day
pq = prev_q.reindex(P["entry"]).values
Lc = ch[ch["is_call"]].set_index(["symbol", "expiration", "strike", "date"])["vol"]
Lp = ch[~ch["is_call"]].set_index(["symbol", "expiration", "strike", "date"])["vol"]
key = pd.MultiIndex.from_arrays([P["symbol"], P["expiration"], P["strike"], pd.to_datetime(pq)])
ivl = (Lc.reindex(key).values + Lp.reindex(key).values) / 2
P["sigma_lag"] = sigma_after(P["entry"].values, P["symbol"].values, strict=False)  # forecast for the entry day
P["s_lag"] = np.log(np.sqrt(252) * P["sigma_lag"] / 100 / ivl)
keep = ["symbol", "entry", "exit", "expiration", "strike", "ok", "crush", "s", "s_lag", "iv", "sigma", "nq",
        "long_mid", "long_half", "long_full", "short_mid", "short_half", "short_full"]
P[keep].to_pickle(D / ("positions-smoke.pkl" if SMOKE else "positions.pkl"))
print("positions", len(P), "ok", int(P["ok"].sum()), "weeks", P["entry"].nunique(), "symbols", P["symbol"].nunique())
print("drop rate", round(1 - P["ok"].mean(), 4), "signal known", round(P.loc[P["ok"], "s"].notna().mean(), 4))
