"""IV/RV step 1 (expansion/PROTOCOL-ivrv.md, E1): does the ATM-IV-vs-realised-vol tail-day effect survive an event control?

Same design as the hub's exploratory expansion/ivrv/tail_study.py: monthly forecast dates, tail day |r|/sigma_hist > 3 over the
next 63 trading days, Fama-MacBeth on cross-sectional ranks, Newey-West t with 3 lags. Adds an IV-crush event flag:
ATM IV falls to <= 80% of the previous quote on the same or a nearer expiry, with consecutive quotes at most 5 trading
days apart; the trading days in (previous quote, crush quote] are event days. Run: python -I expansion/ivrv_tailstudy.py
Writes expansion/ivrv/E1-fama-macbeth.csv (aggregates only).
"""
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parent
RET = ROOT / "long-v1" / "returns-wide.csv"
PANEL = ROOT / "ivrv" / "data" / "implied_moments_30d.csv.gz"
H, PAST_V, PAST_M, CRUSH, CARRY = 63, 63, 252, 0.80, 5

ret = pd.read_csv(RET, index_col=0, parse_dates=True).sort_index() / 100.0
tdates = ret.index.values
panel = pd.read_csv(PANEL, parse_dates=["date"], usecols=["symbol", "date", "dte", "atm"])
panel["symbol"] = panel["symbol"].str.replace("/", ".", regex=False)
panel = panel[panel["symbol"].isin(ret.columns) & (panel["atm"] > 0) & (panel["atm"] < 5)]
panel = panel.drop_duplicates(["symbol", "date"]).sort_values(["symbol", "date"])
panel["k"] = np.searchsorted(tdates, panel["date"].values, side="right") - 1

ev = np.zeros(ret.shape, dtype=bool)
col = {s: j for j, s in enumerate(ret.columns)}
for s, g in panel.groupby("symbol"):
    k, a, d = g["k"].values, g["atm"].values, g["dte"].values
    for m in range(1, len(k)):
        if k[m - 1] >= 0 and a[m] / a[m - 1] <= CRUSH and d[m] <= d[m - 1] and 0 < k[m] - k[m - 1] <= CARRY:
            ev[k[m - 1] + 1:k[m] + 1, col[s]] = True
event = pd.DataFrame(ev, index=ret.index, columns=ret.columns)

odates = np.sort(panel["date"].unique())
month_end = pd.Series(odates).groupby(pd.Series(odates).dt.to_period("M")).max().values
rows = []
for od in month_end:
    i = np.searchsorted(tdates, od, side="right") - 1
    if i < PAST_M or i + H >= len(tdates):
        continue
    past = ret.iloc[i - PAST_M + 1:i + 1]
    fut = ret.iloc[i + 1:i + 1 + H]
    fev = event.iloc[i + 1:i + 1 + H]
    sig = ret.iloc[i - PAST_V + 1:i + 1].std()
    z = fut / sig
    cs = panel[panel["date"] == od].set_index("symbol")
    syms = cs.index.intersection(ret.columns)
    good = (past[syms].notna().sum() >= 200) & (fut[syms].notna().sum() >= 50) & (sig[syms] > 0)
    syms = good[good].index
    if len(syms) < 50:
        continue
    tl = z[syms].abs() > 3
    rows.append(pd.DataFrame({"date": pd.Timestamp(od), "tail": tl.sum(), "tail_noev": (tl & ~fev[syms]).sum(),
                              "nev": fev[syms].sum(), "rvol": sig[syms], "hkurt": past[syms].kurt(),
                              "atm": cs.loc[syms, "atm"]}))
data = pd.concat(rows).rename_axis("symbol").reset_index()


def zrank(s):
    r = s.rank()
    return (r - r.mean()) / r.std()


def fm(target, preds):
    coefs = []
    for _, g in data.groupby("date"):
        g = g.dropna(subset=[target] + preds)
        X = np.column_stack([np.ones(len(g))] + [zrank(g[p]) for p in preds])
        b, *_ = np.linalg.lstsq(X, g[target].values.astype(float), rcond=None)
        coefs.append(b[1:])
    c = np.array(coefs)
    out = []
    for j, p in enumerate(preds):
        x = c[:, j]; m = x.mean(); xc = x - m; n = len(x); v = xc @ xc / n
        for l in range(1, 4):
            v += 2 * (1 - l / 4) * (xc[l:] @ xc[:-l]) / n
        out.append((target, "+".join(preds), p, m, m / np.sqrt(v / n), n))
    return out


res = []
for spec in [("tail", ["atm", "rvol"]), ("tail_noev", ["atm", "rvol"]), ("tail", ["atm", "rvol", "nev"]),
             ("tail", ["hkurt", "atm", "rvol"]), ("tail_noev", ["hkurt", "atm", "rvol"])]:
    res += fm(*spec)
out = pd.DataFrame(res, columns=["target", "model", "predictor", "slope_per_1sd_rank", "nw_t", "months"])
out.to_csv(ROOT / "ivrv" / "E1-fama-macbeth.csv", index=False)
summ = pd.DataFrame({"stock_months": [len(data)], "months": [data["date"].nunique()], "stocks": [data["symbol"].nunique()],
                     "mean_tail": [data["tail"].mean()], "mean_tail_noev": [data["tail_noev"].mean()],
                     "mean_event_days": [data["nev"].mean()],
                     "share_tail_days_in_events": [1 - data["tail_noev"].sum() / data["tail"].sum()]})
summ.to_csv(ROOT / "ivrv" / "E1-summary.csv", index=False)
pd.set_option("display.width", 200)
print(summ.round(4).to_string(index=False))
print(out.round(3).to_string(index=False))
