"""Figures comparing the v3 LSTM (M4) with the v9 retrained ensemble (M4E), US panel.
python expansion/v9_figures.py   (run from the repository root, after report_v9.R)
Writes expansion/v9-lstm/figures/*.png and per-year/cumulative CSVs behind them."""
import glob
import json
import os

import matplotlib.dates as mdates
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

ROOT = "expansion/v9-lstm"
OUT = f"{ROOT}/figures"
OLD, NEW = "#f47230", "#257de0"   # old M4 = orange, new M4E = blue (validated pair)
INK, INK2, GRID = "#191919", "#666666", "#e6e6e6"
plt.rcParams.update({
    "font.family": "sans-serif", "font.size": 10, "axes.edgecolor": INK2, "axes.labelcolor": INK2,
    "xtick.color": INK2, "ytick.color": INK2, "axes.spines.top": False, "axes.spines.right": False,
    "axes.grid": True, "grid.color": GRID, "grid.linewidth": 0.8, "axes.axisbelow": True,
    "figure.dpi": 160, "savefig.bbox": "tight", "savefig.facecolor": "white",
})


def title(ax, t, sub):
    ax.set_title(t, loc="left", fontsize=12, color=INK, fontweight="bold", pad=22)
    ax.text(0, 1.02, sub, transform=ax.transAxes, fontsize=9, color=INK2, va="bottom")


# ---------- 1. training effort per year ----------
old = pd.read_csv(f"{OUT}/m4-telemetry.csv")
rows = []
for p in sorted(glob.glob(f"{ROOT}/final/*.json")):
    j = json.load(open(p))
    be = np.array(j["final_best_epoch"])
    rows.append(dict(year=j["year"], med=np.median(be), lo=be.min(), hi=be.max(),
                     cfg=f'{j["chosen"]["hidden"]}x{j["chosen"]["lookback"]}'))
new = pd.DataFrame(rows).merge(old, on="year")

fig, ax = plt.subplots(figsize=(10, 4.2))
ax.vlines(new.year + 0.15, new.lo, new.hi, color=NEW, lw=2, alpha=0.45)
ax.scatter(new.year + 0.15, new.med, s=30, color=NEW, zorder=3, edgecolor="white", lw=1)
capped = old.best_epoch >= 18
ax.scatter(old.year - 0.15, old.best_epoch, s=30, color=OLD, zorder=3, edgecolor="white", lw=1)
ax.scatter(old.year[capped] - 0.15, old.best_epoch[capped], s=90, facecolor="none", edgecolor=OLD, lw=1.2, zorder=3)
ax.axhline(18, color=OLD, lw=1, ls=(0, (4, 3)))
ax.text(2024, 18.6, "old cap", color=INK2, fontsize=8.5, ha="center")
ax.set_ylabel("Epoch with best validation loss")
ax.set_xlim(1994, 2027)
ax.legend(handles=[
    plt.Line2D([], [], marker="o", ls="", color=OLD, label=f"Old M4: 1 seed, cap 18. Ringed = hit the cap ({capped.sum()} of 32 yrs); at 1 = barely moved off its start ({(old.best_epoch == 1).sum()} yrs)"),
    plt.Line2D([], [], marker="o", ls="-", color=NEW, alpha=0.8, label="New M4E: median of 10 seeds, bar = min to max (cap 200, never hit)"),
], frameon=False, fontsize=8.5, loc="upper left", bbox_to_anchor=(0, -0.12), ncol=1)
title(ax, "The old LSTM was stopped by its cap or barely trained",
      "Best validation epoch per test year, US panel")
fig.savefig(f"{OUT}/1-training-effort.png")
plt.close(fig)

# ---------- daily differences vs GAS (M3) ----------
cache = f"{OUT}/daily-diff.csv"
if not os.path.exists(cache):
    m = pd.read_csv(f"{ROOT}/scores/matched.csv.gz",
                    usecols=["date", "log_density_M1", "log_density_M3", "log_density_M4", "log_density_M4E"])
    d = m.groupby("date").mean()
    d = pd.DataFrame({"old": d.log_density_M4 - d.log_density_M3,
                      "new": d.log_density_M4E - d.log_density_M3,
                      "fixed": d.log_density_M1 - d.log_density_M3})
    d.to_csv(cache)
d = pd.read_csv(cache, parse_dates=["date"]).set_index("date")

# ---------- 2. per-year gap to GAS ----------
y = d.groupby(d.index.year).mean() * 1000
fig, ax = plt.subplots(figsize=(10, 4.2))
w = 0.38
ax.bar(y.index - w / 2 - 0.01, y.old, w, color=OLD, label="Old M4 minus GAS")
ax.bar(y.index + w / 2 + 0.01, y.new, w, color=NEW, label="New M4E minus GAS")
ax.axhline(0, color=INK, lw=1)
ax.text(2026.7, 0.15, "GAS", color=INK, fontsize=9, va="bottom", ha="right")
ax.set_ylabel("Log score difference x 1000\n(above 0 = LSTM beats GAS)")
better = int((y.new > y.old).sum())
above = int((y.new > 0).sum())
ax.legend(frameon=False, fontsize=9, loc="lower left")
title(ax, f"Retraining narrows the gap in {better} of 32 years, yet GAS still wins {32 - above} of them",
      "Yearly mean of date-level log score differences vs the GAS shape model (M3), US matched stock-days")
fig.savefig(f"{OUT}/2-yearly-gap.png")
plt.close(fig)
y.to_csv(f"{OUT}/yearly-gap.csv")

# ---------- 3. cumulative log score vs GAS ----------
c = d.cumsum()
fig, ax = plt.subplots(figsize=(10, 4.2))
ax.plot(c.index, c.old, color=OLD, lw=2)
ax.plot(c.index, c.new, color=NEW, lw=2)
ax.plot(c.index, c.fixed, color=INK2, lw=1.5, ls=(0, (4, 3)))
ax.axhline(0, color=INK, lw=1)
end = c.index[-1]
for col, lab, colr in [("old", "Old M4", INK), ("new", "New M4E", INK), ("fixed", "Fixed shape M1", INK2)]:
    ax.annotate(f"{lab}  {c[col].iloc[-1]:.1f}", (end, c[col].iloc[-1]), xytext=(6, 0),
                textcoords="offset points", va="center", fontsize=9, color=colr)
ax.text(c.index[40], 0.4, "GAS (M3) = 0", color=INK, fontsize=9)
ax.set_xlim(c.index[0], end + pd.Timedelta(days=1900))
ax.set_ylabel("Cumulative log score vs GAS")
ax.set_xticks(pd.to_datetime([f"{yr}-01-01" for yr in range(1996, 2027, 4)]))
ax.xaxis.set_major_formatter(mdates.DateFormatter("%Y"))
ax.spines["bottom"].set_bounds(mdates.date2num(c.index[0]), mdates.date2num(end))
title(ax, "Properly trained, the LSTM loses to GAS at half the rate",
      "Running sum of daily cross-sectional mean log score minus GAS (M3); falling line = losing to GAS")
fig.savefig(f"{OUT}/3-cumulative.png")
plt.close(fig)

# ---------- 4. headline intervals ----------
ct = pd.read_csv(f"{ROOT}/contrasts.csv")
ct = ct[ct.period == "all"]
seeds = pd.read_csv(f"{ROOT}/seed-spread.csv")
fig, axes = plt.subplots(1, 3, figsize=(11, 3.4))
panels = [("log_density", "Log score (higher = better)"), ("fz975", "97.5% FZ0 loss (lower = better)"),
          ("fz99", "99% FZ0 loss (lower = better)")]
for ax, (meas, lab) in zip(axes, panels):
    for i, (con, colr, name) in enumerate([("M4_minus_M3", OLD, "Old M4"), ("E1_M4E_minus_M3", NEW, "New M4E")]):
        r = ct[(ct.measure == meas) & (ct.contrast == con)].iloc[0]
        k = 1000
        ax.errorbar(r.estimate * k, 1 - i, xerr=[[(r.estimate - r.lower) * k], [(r.upper - r.estimate) * k]],
                    fmt="o", color=colr, ms=7, capsize=0, lw=2.5)
    if meas == "log_density":
        ax.scatter(seeds.estimate * 1000, np.full(len(seeds), -0.45), s=14, color=NEW, alpha=0.6)
        ax.text(seeds.estimate.max() * 1000 + 0.15, -0.45, "10 single seeds", fontsize=8, color=INK2, va="center")
    ax.axvline(0, color=INK, lw=1)
    ax.set_yticks([1, 0])
    ax.set_yticklabels(["Old M4", "New M4E"] if ax is axes[0] else ["", ""])
    ax.set_ylim(-0.8, 1.5)
    ax.set_xlabel(f"{lab}\nLSTM minus GAS, x 1000", fontsize=8.5)
    ax.grid(axis="y", visible=False)
fig.suptitle("Gap to GAS with 95% block-bootstrap intervals, all 32 years", x=0.01, ha="left",
             fontsize=12, fontweight="bold", color=INK, y=1.04)
fig.savefig(f"{OUT}/4-intervals.png")
plt.close(fig)
print("figures written to", OUT)
