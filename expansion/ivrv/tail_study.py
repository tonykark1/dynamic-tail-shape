"""Do option-implied tails predict future tail events beyond what past returns show?

Hypotheses fixed before looking at any result:
  H1  Higher smile curvature (bf25_rel = 25-delta butterfly / ATM IV) predicts
      MORE future tail days, controlling for trailing realised excess kurtosis.
  H2  A more negative skew (rr25_rel = 25-delta risk reversal / ATM IV)
      predicts MORE future left-tail days, controlling for trailing realised skew.
Tail day: |r_t| / sigma_hist > 3, where sigma_hist is the trailing 63-day sd
at the forecast date, so the count measures tail SHAPE, not the vol level.
Left-tail day: r_t / sigma_hist < -3. Window: next 63 trading days.

Design: monthly (last options date of each month), cross-section of stocks in
both datasets. Fama-MacBeth: each month regress the tail count on cross-
sectionally standardised ranks of the predictors; average the slopes; Newey-West
t-stats with 3 lags (windows overlap by 2 months). Everything at the forecast
date uses data up to and including that date only.
"""
from pathlib import Path

import numpy as np
import pandas as pd

HERE = Path(__file__).resolve().parent
RET = HERE.parent / "long-v1" / "returns-wide.csv"
H, PAST_V, PAST_M = 63, 63, 252

ret = pd.read_csv(RET, index_col=0, parse_dates=True).sort_index() / 100.0
panel = pd.read_csv(HERE / "out" / "implied_moments_30d.csv.gz", parse_dates=["date"])
panel["symbol"] = panel["symbol"].str.replace("/", ".", regex=False)
panel = panel[panel["symbol"].isin(ret.columns)]

odates = np.sort(panel["date"].unique())
month_end = pd.Series(odates).groupby(pd.Series(odates).dt.to_period("M")).max().values
tdates = ret.index.values

rows = []
for od in month_end:
    i = np.searchsorted(tdates, od, side="right") - 1      # last trading day <= od
    if i < PAST_M or i + H >= len(tdates):
        continue
    past = ret.iloc[i - PAST_M + 1:i + 1]
    fut = ret.iloc[i + 1:i + 1 + H]
    sig = ret.iloc[i - PAST_V + 1:i + 1].std()
    z = fut / sig
    cs = panel[panel["date"] == od].set_index("symbol")
    syms = cs.index.intersection(ret.columns)
    good = (past[syms].notna().sum() >= 200) & (fut[syms].notna().sum() >= 50) & (sig[syms] > 0)
    syms = good[good].index
    if len(syms) < 50:
        continue
    d = pd.DataFrame({
        "date": pd.Timestamp(od),
        "tail": (z[syms].abs() > 3).sum(),
        "left": (z[syms] < -3).sum(),
        "rvol": sig[syms],
        "hkurt": past[syms].kurt(),
        "hskew": past[syms].skew(),
        "atm": cs.loc[syms, "atm"],
        "bf": cs.loc[syms, "bf25_rel"],
        "rr": cs.loc[syms, "rr25_rel"],
    })
    rows.append(d)

data = pd.concat(rows).rename_axis("symbol").reset_index()
data.to_csv(HERE / "out" / "tail_study_data.csv.gz", index=False)


def zrank(s):
    r = s.rank()
    return (r - r.mean()) / r.std()


def nw_t(x, lags=3):
    x = np.asarray(x) - np.mean(x)
    n = len(x)
    v = x @ x / n
    for l in range(1, lags + 1):
        v += 2 * (1 - l / (lags + 1)) * (x[l:] @ x[:-l]) / n
    return np.mean(np.asarray(x) + 0) / np.sqrt(v / n)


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
        m = c[:, j].mean()
        x = c[:, j]
        xc = x - m
        n = len(x)
        v = xc @ xc / n
        for l in range(1, 4):
            v += 2 * (1 - l / 4) * (xc[l:] @ xc[:-l]) / n
        out.append((target, "+".join(preds), p, m, m / np.sqrt(v / n), n))
    return out


def spearman(target, pred):
    rs = data.groupby("date").apply(lambda g: g[target].corr(g[pred], method="spearman"))
    x = rs.values
    xc = x - x.mean(); n = len(x); v = xc @ xc / n
    for l in range(1, 4):
        v += 2 * (1 - l / 4) * (xc[l:] @ xc[:-l]) / n
    return target, pred, x.mean(), x.mean() / np.sqrt(v / n), (x > 0).mean(), n


res = []
for spec in [("tail", ["bf"]), ("tail", ["hkurt"]), ("tail", ["bf", "hkurt"]),
             ("tail", ["bf", "hkurt", "atm", "rvol"]),
             ("left", ["rr"]), ("left", ["hskew"]), ("left", ["rr", "hskew"]),
             ("left", ["rr", "hskew", "atm", "rvol"])]:
    res += fm(*spec)
fmres = pd.DataFrame(res, columns=["target", "model", "predictor", "slope_per_1sd_rank",
                                   "nw_t", "months"])
sp = pd.DataFrame([spearman(t, p) for t, p in
                   [("tail", "bf"), ("tail", "hkurt"), ("left", "rr"), ("left", "hskew"),
                    ("tail", "atm"), ("tail", "rvol")]],
                  columns=["target", "predictor", "mean_spearman", "nw_t", "share_months_pos", "months"])
fmres.to_csv(HERE / "out" / "fama_macbeth.csv", index=False)
sp.to_csv(HERE / "out" / "spearman.csv", index=False)
pd.set_option("display.width", 200)
print("stocks", data["symbol"].nunique(), "stock-months", len(data), "months", data["date"].nunique(),
      data["date"].min().date(), "->", data["date"].max().date())
print("mean tail days per 63d:", round(data["tail"].mean(), 3), " left:", round(data["left"].mean(), 3))
print(sp.round(3).to_string(index=False))
print(fmres.round(3).to_string(index=False))
