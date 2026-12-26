"""Overview figures for the v9 experiment: 3 static plots and 1 animation.
python expansion/v9_figures_overview.py   (run from the repository root, after report_v9.R, report_v9_markets.R
and v9_figures.py, whose daily-diff.csv the animation reuses). Writes expansion/v9-lstm/figures/overview-*."""
import glob
import subprocess

import matplotlib.dates as mdates
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from matplotlib.animation import FuncAnimation, PillowWriter

ROOT = "expansion/v9-lstm"
OUT = f"{ROOT}/figures"
OLD, NEW = "#f47230", "#257de0"
INK, INK2, GRID = "#191919", "#666666", "#e6e6e6"
plt.rcParams.update({
    "font.family": "sans-serif", "font.size": 10, "axes.edgecolor": INK2, "axes.labelcolor": INK2,
    "xtick.color": INK2, "ytick.color": INK2, "axes.spines.top": False, "axes.spines.right": False,
    "axes.grid": True, "grid.color": GRID, "grid.linewidth": 0.8, "axes.axisbelow": True,
    "figure.dpi": 160, "savefig.bbox": "tight", "savefig.facecolor": "white",
})
K = 1000


def title(ax, t, sub):
    ax.set_title(t, loc="left", fontsize=12, color=INK, fontweight="bold", pad=22)
    ax.text(0, 1.02, sub, transform=ax.transAxes, fontsize=9, color=INK2, va="bottom")


# ---------- 1. learning curves, one example year ----------
YEAR = 2008
old_hist = subprocess.run(
    [r"C:\Program Files\R\R-4.6.1\bin\Rscript.exe", "--vanilla", "-e",
     f'cat(readRDS("expansion/long-v1/stageL/lstm-{YEAR}.rds")$history, sep="\\n")'],
    capture_output=True, text=True, check=True).stdout.split()
old_hist = np.array(old_hist, float)
import json
chosen = json.load(open(f"{ROOT}/final/{YEAR}.json"))["chosen"]
runs = sorted(glob.glob(f"{ROOT}/runs/{YEAR}/h{chosen['hidden']}-l{chosen['lookback']}-k1-s*.npz"))
fig, ax = plt.subplots(figsize=(10, 4.4))
for i, p in enumerate(runs):
    h = np.load(p)["history"]
    b = int(np.argmin(h[:, 2]))
    ax.plot(h[:, 0], h[:, 2], color=NEW, lw=1.2, alpha=0.55)
    ax.scatter(h[b, 0], h[b, 2], s=22, color=NEW, edgecolor="white", lw=0.8, zorder=3)
ob = int(np.argmin(old_hist))
ax.plot(np.arange(1, len(old_hist) + 1), old_hist, color=OLD, lw=2.2)
ax.scatter(ob + 1, old_hist[ob], s=40, color=OLD, edgecolor="white", lw=1, zorder=4)
ax.annotate(f"old M4: 1 seed, best at epoch {ob + 1}, then jumps to {old_hist.max():.3f}\n(off the chart) and stops 4 epochs later",
            (ob + 1, old_hist[ob]), xytext=(14, 22), textcoords="offset points", fontsize=9, color=INK, va="bottom")
ax.annotate(f"new M4E: 10 seeds, {chosen['hidden']} units x {chosen['lookback']} lags,\nLR halves on plateaus, patience 15",
            (30, 1.4058), xytext=(0, -30),
            textcoords="offset points", fontsize=9, color=INK, va="center")
ax.set_ylim(min(old_hist.min(), 1.4054) - 0.0003, old_hist[:11].max() + 0.0008)
ax.set_xlabel("Epoch")
ax.set_ylabel("Validation loss (lower = better)")
title(ax, "What changed: the new LSTM trains longer and lands lower",
      f"Validation negative log-likelihood by epoch, {YEAR} test year, US. Dots = best epoch, the weights that are kept")
fig.savefig(f"{OUT}/overview-1-learning-curves.png")
plt.close(fig)

# ---------- market table ----------
NAMES = dict(us="US", uk="UK", de="Germany", fr="France", jp="Japan", ch="Switzerland", se="Sweden", it="Italy",
             nl="Netherlands", es="Spain", gr="Greece", au="Australia", hk="Hong Kong", ca="Canada", **{"in": "India"},
             kr="Korea", br="Brazil")
pm = pd.read_csv(f"{ROOT}/markets/per-market-contrasts.csv", keep_default_na=False)
us = pd.read_csv(f"{ROOT}/contrasts.csv").query("period == 'all'").assign(market="us")
pm = pd.concat([pm, us])
e1 = pm[pm.contrast == "E1_M4E_minus_M3"].pivot(index="market", columns="measure", values=["estimate", "lower", "upper"])
pool = pd.read_csv(f"{ROOT}/markets/pooled-contrasts.csv").query("contrast == 'E1_M4E_minus_M3'").set_index("measure")

# ---------- 2. forest plot, log score ----------
d = e1.sort_values(("estimate", "log_density"))
fig, ax = plt.subplots(figsize=(8, 6.6))
y = np.arange(len(d))[::-1] + 2
for yi, (m, r) in zip(y, d.iterrows()):
    ax.plot([r[("lower", "log_density")] * K, r[("upper", "log_density")] * K], [yi, yi], color=NEW, lw=2.5)
    ax.scatter(r[("estimate", "log_density")] * K, yi, s=34, color=NEW, edgecolor="white", lw=1, zorder=3)
pr = pool.loc["log_density"]
ax.plot([pr.lower * K, pr.upper * K], [0, 0], color=INK, lw=3)
ax.scatter(pr.estimate * K, 0, s=60, marker="D", color=INK, zorder=3)
ax.set_yticks(list(y) + [0])
ax.set_yticklabels([NAMES[m] for m in d.index] + ["Pooled, 16 non-US"])
ax.axvline(0, color=INK, lw=1)
ax.text(0.05, len(d) + 2.4, "GAS", fontsize=9, color=INK)
ax.set_xlabel("Log score, retrained LSTM minus GAS, x 1000 (right of 0 = LSTM better)")
ax.grid(axis="y", visible=False)
ax.set_ylim(-1, len(d) + 3)
title(ax, "GAS beats the retrained LSTM in all 17 markets",
      "Point estimate and 95% block-bootstrap interval; every interval sits left of 0")
fig.savefig(f"{OUT}/overview-2-markets-forest.png")
plt.close(fig)

# ---------- 3. density vs 99% tail ----------
fig, ax = plt.subplots(figsize=(8.5, 5.6))
x = e1[("estimate", "log_density")] * K
yv = e1[("estimate", "fz99")] * K
sig = (e1[("lower", "fz99")] > 0) | (e1[("upper", "fz99")] < 0)
ax.scatter(x[~sig], yv[~sig], s=46, facecolor="white", edgecolor=NEW, lw=1.6, zorder=3, label="99% difference not significant")
ax.scatter(x[sig], yv[sig], s=46, color=NEW, edgecolor="white", lw=1, zorder=3, label="99% difference significant")
for m in e1.index:
    off = dict(nl=(6, 6), ch=(-8, -12), it=(-8, 4), uk=(6, 4)).get(m, (6, 3))
    ax.annotate(NAMES[m], (x[m], yv[m]), xytext=off, textcoords="offset points", fontsize=8.5, color=INK,
                ha="right" if off[0] < 0 else "left")
ax.axhline(0, color=INK, lw=1)
ax.axvline(0, color=INK, lw=1)
ax.text(0.98, 0.04, "LSTM better at the 99% tail", transform=ax.transAxes, ha="right", fontsize=9, color=INK2)
ax.text(0.98, 0.95, "GAS better at the 99% tail", transform=ax.transAxes, ha="right", fontsize=9, color=INK2)
ax.set_xlabel("Log score, LSTM minus GAS, x 1000 (all left of 0: GAS fits the whole distribution better)")
ax.set_ylabel("99% FZ0 loss, LSTM minus GAS, x 1000")
ax.legend(frameon=False, fontsize=8.5, loc="lower left")
ax.set_xlim(right=0.4)
title(ax, "GAS wins on overall fit everywhere; the extreme tail splits by market",
      "Each dot is one market. Spain (99% gap -11.7, not significant) sits off the bottom of the chart")
lo, hi = np.percentile(yv.drop("es"), [0, 100])
ax.set_ylim(min(lo, -6.5) - 0.5, hi + 1)
fig.savefig(f"{OUT}/overview-3-density-vs-tail.png")
plt.close(fig)

# ---------- 4. animation: cumulative log score vs GAS ----------
dd = pd.read_csv(f"{OUT}/daily-diff.csv", parse_dates=["date"]).set_index("date").cumsum()
full_end = dd.iloc[[-1]]
dd = dd.iloc[::5]   # weekly-ish frames source
if dd.index[-1] != full_end.index[0]:
    dd = pd.concat([dd, full_end])   # end on the true final total
fig, ax = plt.subplots(figsize=(9, 4.6))
lines = {k: ax.plot([], [], color=c, lw=lw, ls=ls)[0] for k, c, lw, ls in
         [("fixed", INK2, 1.6, (0, (4, 3))), ("old", OLD, 2.2, "-"), ("new", NEW, 2.2, "-")]}
labels = {k: ax.text(0, 0, "", fontsize=9, color=INK, va="center") for k in lines}
LAB = dict(fixed="Fixed shape M1", old="Old LSTM M4", new="Retrained LSTM M4E")
yr = ax.text(0.02, 0.06, "", transform=ax.transAxes, fontsize=22, color=GRID, fontweight="bold")
ax.axhline(0, color=INK, lw=1)
ax.text(dd.index[10], 0.6, "GAS (M3) = 0", fontsize=9, color=INK)
ax.set_xlim(dd.index[0], dd.index[-1] + pd.Timedelta(days=2900))
ax.set_ylim(dd.min().min() * 1.08, 2.5)
ax.spines["bottom"].set_bounds(mdates.date2num(dd.index[0]), mdates.date2num(dd.index[-1]))
ax.set_ylabel("Cumulative log score vs GAS")
ax.set_xticks(pd.to_datetime([f"{y}-01-01" for y in range(1996, 2027, 4)]))
ax.xaxis.set_major_formatter(mdates.DateFormatter("%Y"))
title(ax, "Running score against GAS, US 1995-2026", "Falling line = losing to GAS. The retrained LSTM loses half as fast as the old one")
frames = list(range(2, len(dd), 6)) + [len(dd)] * 25


def draw(n):
    s = dd.iloc[:n]
    for k, ln in lines.items():
        ln.set_data(s.index, s[k])
        labels[k].set_position((s.index[-1] + pd.Timedelta(days=60), s[k].iloc[-1]))
        labels[k].set_text(f"{LAB[k]}  {s[k].iloc[-1]:.1f}")
    yr.set_text(str(s.index[-1].year))
    return list(lines.values()) + list(labels.values()) + [yr]


anim = FuncAnimation(fig, draw, frames=frames, blit=False)
anim.save(f"{OUT}/overview-4-race.gif", writer=PillowWriter(fps=20), dpi=100)
plt.close(fig)
print("written")
