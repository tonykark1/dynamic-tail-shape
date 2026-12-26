"""Figures for v9-4 (M4G: LSTM on a GAS base), US panel.
python expansion/v9_figures_gas.py   (run from the repository root, after report_v9_g2.R)
Writes expansion/v9-lstm/gas/figures/*.png."""
import os

import matplotlib.dates as mdates
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd

ROOT = "expansion/v9-lstm/gas"
OUT = f"{ROOT}/figures"
os.makedirs(OUT, exist_ok=True)
NEW, OLD, GL, FIX = "#257de0", "#f47230", "#00b894", "#9c9c9c"   # validated: blue, orange, aqua (+ gray)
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


d = pd.read_csv(f"{ROOT}/daily-diff.csv", parse_dates=["date"]).sort_values("date")

# ---------- 1. cumulative log-score gap vs GAS ----------
fig, ax = plt.subplots(figsize=(10, 4.6))
series = [("gas_lstm", GL, "LSTM on GAS (new)"), ("new", NEW, "Retrained LSTM"),
          ("old", OLD, "Old LSTM"), ("fixed", FIX, "Fixed shape")]
x = mdates.date2num(d.date)
for col, c, lab in series:
    y = d[col].cumsum().to_numpy()
    ax.plot(x, y, color=c, lw=2)
    ax.text(x[-1] + 120, y[-1], f"{lab}  {y[-1]:+.1f}", color=INK, fontsize=9, va="center")
    ax.scatter(x[-1], y[-1], s=36, color=c, edgecolor="white", lw=1.5, zorder=3)
ax.axhline(0, color=INK2, lw=1)
ax.text(x[0], 1.2, "GAS = 0", color=INK2, fontsize=8.5)
ax.set_xticks([mdates.date2num(pd.Timestamp(f"{yy}-01-01")) for yy in range(1995, 2030, 5)]); ax.xaxis.set_major_formatter(mdates.DateFormatter("%Y")); ax.spines["bottom"].set_bounds(x[0], x[-1])
ax.set_xlim(x[0] - 100, x[-1] + 2600)
ax.set_ylabel("Cumulative log-score gap vs GAS")
title(ax, "Putting the LSTM on top of GAS is the first version to beat GAS",
      "Running sum of daily mean log-score difference vs GAS shape, US panel 1995-2026 (above 0 = better than GAS)")
fig.savefig(f"{OUT}/1-cumulative.png")
plt.close(fig)

# ---------- 2. yearly gap: LSTM-on-GAS vs retrained LSTM ----------
y = pd.read_csv(f"{ROOT}/yearly-gap.csv")
fig, ax = plt.subplots(figsize=(10, 4.2))
ax.bar(y.year - 0.2, y.new * 1000, width=0.38, color=NEW, label="Retrained LSTM")
ax.bar(y.year + 0.2, y.gas_lstm * 1000, width=0.38, color=GL, label="LSTM on GAS")
ax.axhline(0, color=INK2, lw=1)
wins = int((y.gas_lstm > 0).sum())
ax.set_ylabel("Mean log-score gap vs GAS (x1000)")
ax.legend(frameon=False, loc="lower left", fontsize=9)
title(ax, f"LSTM on GAS is above GAS in {wins} of 32 years; the retrained LSTM in {int((y.new > 0).sum())}",
      "Yearly mean of daily log-score difference vs GAS shape, US panel (above 0 = better than GAS)")
fig.savefig(f"{OUT}/2-yearly-gap.png")
plt.close(fig)

# ---------- 3. scorecard: all three scoring rules ----------
c = pd.read_csv(f"{ROOT}/g2-contrasts.csv")
c = c[c.period == "all"]
e = pd.read_csv("expansion/v9-lstm/contrasts.csv")
e = e[(e.period == "all") & (e.contrast == "E1_M4E_minus_M3")]
names = {"log_density": "Log score\n(whole density)", "fz975": "97.5% tail loss\n(FZ0)", "fz99": "99% tail loss\n(FZ0)"}
fig, ax = plt.subplots(figsize=(10, 4.2))
for i, m in enumerate(names):
    sign = 1 if m == "log_density" else -1   # flip FZ0 so right = better
    for off, row, col in [(-0.15, e[e.measure == m].iloc[0], NEW), (0.15, c[(c.measure == m) & (c.contrast == "G1_M4G_minus_M3")].iloc[0], GL)]:
        lo, hi = sorted([sign * row.lower * 1000, sign * row.upper * 1000])
        est = sign * row.estimate * 1000
        ax.hlines(i + off, lo, hi, color=col, lw=2.5)
        ax.scatter(est, i + off, s=60, color=col, edgecolor="white", lw=1.5, zorder=3)
        sig = "" if lo < 0 < hi else "*"
        ax.text(hi + 0.08, i + off, f"{est:+.2f}{sig}", va="center", fontsize=8.5, color=INK)
ax.axvline(0, color=INK2, lw=1)
ax.set_yticks(range(3)); ax.set_yticklabels(names.values()); ax.invert_yaxis()
ax.set_xlabel("Gain vs GAS (x1000; right = better, FZ0 sign flipped). * = 95% interval excludes 0")
ax.legend(handles=[plt.Line2D([], [], marker="o", color=NEW, label="Retrained LSTM"),
                   plt.Line2D([], [], marker="o", color=GL, label="LSTM on GAS")],
          frameon=False, loc="upper left", bbox_to_anchor=(0, -0.14), ncol=2, fontsize=9)
ax.grid(axis="y", visible=False)
title(ax, "Better density than GAS, but not better at the far tail",
      "Full-sample difference vs GAS with 95% block-bootstrap interval, US panel 1995-2026")
fig.savefig(f"{OUT}/3-scorecard.png")
plt.close(fig)
print("ok")
