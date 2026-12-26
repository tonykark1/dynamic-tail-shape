"""Figures for v9-5 (M4F: LSTM on GAS base trained on FZ0), US panel.
python expansion/v9_figures_fz.py   (run from the repository root, after report_v9.R and report_v9_fz.R)
Writes expansion/v9-lstm/gas-fz/figures/*.png."""
import os

import matplotlib.dates as mdates
import matplotlib.pyplot as plt
import pandas as pd

OUT = "expansion/v9-lstm/gas-fz/figures"
os.makedirs(OUT, exist_ok=True)
NEW, GL, FZ = "#257de0", "#00b894", "#f47230"   # validated slots: blue, aqua, orange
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


cache = f"{OUT}/daily-fz99.csv"
if not os.path.exists(cache):
    cols = ["date", "symbol", "fz99_M3", "fz99_M4E"]
    f = pd.read_csv("expansion/v9-lstm/gas-fz/scores/matched.csv.gz", usecols=cols).rename(columns={"fz99_M4E": "fz"})
    g = pd.read_csv("expansion/v9-lstm/gas/scores/matched.csv.gz", usecols=cols[:2] + ["fz99_M4E"]).rename(columns={"fz99_M4E": "gas_lstm"})
    e = pd.read_csv("expansion/v9-lstm/scores/matched.csv.gz", usecols=cols[:2] + ["fz99_M4E"]).rename(columns={"fz99_M4E": "new"})
    w = f.merge(g, on=["date", "symbol"]).merge(e, on=["date", "symbol"])
    for c in ("fz", "gas_lstm", "new"):
        w[c] = w["fz99_M3"] - w[c]   # gain vs GAS: positive = lower FZ0 than GAS
    w.groupby("date")[["fz", "gas_lstm", "new"]].mean().reset_index().to_csv(cache, index=False)
d = pd.read_csv(cache, parse_dates=["date"]).sort_values("date")

# ---------- 1. cumulative 99% FZ0 gain vs GAS ----------
fig, ax = plt.subplots(figsize=(10, 4.6))
x = mdates.date2num(d.date)
for col, c, lab in [("fz", FZ, "LSTM on GAS, tail-trained"), ("gas_lstm", GL, "LSTM on GAS, likelihood-trained"), ("new", NEW, "Retrained LSTM")]:
    y = d[col].cumsum().to_numpy()
    ax.plot(x, y, color=c, lw=2)
    ax.scatter(x[-1], y[-1], s=36, color=c, edgecolor="white", lw=1.5, zorder=3)
    ax.text(x[-1] + 120, y[-1], f"{lab}  {y[-1]:+.0f}", color=INK, fontsize=9, va="center")
ax.axhline(0, color=INK2, lw=1)
ax.text(x[0], 2, "GAS = 0", color=INK2, fontsize=8.5)
for yy, lab in [(2008.7, "2008"), (2020.2, "Covid")]:
    xx = mdates.date2num(pd.Timestamp(f"{int(yy)}-{int((yy % 1) * 12) + 1:02d}-01"))
    ax.axvline(xx, color=GRID, lw=6, zorder=0)
    ax.text(xx + 60, 48, lab, color=INK2, fontsize=8.5, ha="left", va="center")
ax.set_xticks([mdates.date2num(pd.Timestamp(f"{yy}-01-01")) for yy in range(1995, 2030, 5)])
ax.xaxis.set_major_formatter(mdates.DateFormatter("%Y")); ax.spines["bottom"].set_bounds(x[0], x[-1])
ax.set_xlim(x[0] - 100, x[-1] + 3600)
ax.set_ylabel("Cumulative 99% tail-loss gain vs GAS")
title(ax, "Training on the tail loss makes the LSTM beat GAS at the 99% tail",
      "Running sum of daily mean 99% FZ0 gain vs GAS shape (GAS minus model; above 0 = better), US panel 1995-2026")
fig.savefig(f"{OUT}/1-cumulative-fz99.png")
plt.close(fig)

# ---------- 2. scorecard: trade-off across scoring rules ----------
c = pd.read_csv("expansion/v9-lstm/gas-fz/fz-contrasts.csv")
names = {"log_density": "Log score\n(whole density)", "fz975": "97.5% tail loss\n(FZ0)", "fz99": "99% tail loss\n(FZ0)"}
fig, ax = plt.subplots(figsize=(10, 4.2))
for i, m in enumerate(names):
    sign = 1 if m == "log_density" else -1
    for off, k, col in [(-0.15, "G1_M4G_minus_M3", GL), (0.15, "F2_M4F_minus_M3", FZ)]:
        r = c[(c.measure == m) & (c.contrast == k)].iloc[0]
        lo, hi = sorted([sign * r.lower * 1000, sign * r.upper * 1000]); est = sign * r.estimate * 1000
        ax.hlines(i + off, lo, hi, color=col, lw=2.5)
        ax.scatter(est, i + off, s=60, color=col, edgecolor="white", lw=1.5, zorder=3)
        ax.text(hi + 0.2, i + off, f"{est:+.2f}{'' if lo < 0 < hi else '*'}", va="center", fontsize=8.5, color=INK)
ax.axvline(0, color=INK2, lw=1)
ax.set_yticks(range(3)); ax.set_yticklabels(names.values()); ax.invert_yaxis()
ax.set_xlabel("Gain vs GAS (x1000; right = better, FZ0 sign flipped). * = 95% interval excludes 0")
ax.legend(handles=[plt.Line2D([], [], marker="o", color=GL, label="Likelihood-trained"),
                   plt.Line2D([], [], marker="o", color=FZ, label="Tail-trained")],
          frameon=False, loc="upper left", bbox_to_anchor=(0, -0.14), ncol=2, fontsize=9)
ax.grid(axis="y", visible=False)
title(ax, "Each training loss wins on what it was trained for",
      "LSTM on GAS base, full-sample difference vs GAS with 95% block-bootstrap interval, US panel 1995-2026")
fig.savefig(f"{OUT}/2-scorecard.png")
plt.close(fig)

# ---------- 3. yearly 99% FZ0 gain vs GAS ----------
yr = d.assign(year=d.date.dt.year).groupby("year")[["fz", "gas_lstm"]].mean() * 1000
fig, ax = plt.subplots(figsize=(10, 4.2))
ax.bar(yr.index - 0.2, yr.gas_lstm, width=0.38, color=GL, label="Likelihood-trained")
ax.bar(yr.index + 0.2, yr.fz, width=0.38, color=FZ, label="Tail-trained")
ax.axhline(0, color=INK2, lw=1)
ax.set_ylabel("Mean 99% tail-loss gain vs GAS (x1000)")
ax.legend(frameon=False, loc="upper left", fontsize=9)
title(ax, f"The tail-trained LSTM beats GAS at the 99% tail in {(yr.fz > 0).sum()} of 32 years",
      "Yearly mean of daily 99% FZ0 gain vs GAS shape (above 0 = better than GAS), US panel")
fig.savefig(f"{OUT}/3-yearly-fz99.png")
plt.close(fig)
print("ok")
