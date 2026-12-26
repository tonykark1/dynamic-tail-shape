"""v9-6 figure: per-market forest of G1 (log score) and F2 (99% FZ0), with pooled and US reference rows.
python expansion/v9_figures_v9_6.py   (run from the repository root, after report_v9_6.R)"""
import matplotlib.pyplot as plt
import pandas as pd

OUT = "expansion/v9-lstm/markets-v9-6"
GL, FZ = "#00b894", "#f47230"
INK, INK2, GRID = "#191919", "#666666", "#e6e6e6"
plt.rcParams.update({
    "font.family": "sans-serif", "font.size": 10, "axes.edgecolor": INK2, "axes.labelcolor": INK2,
    "xtick.color": INK2, "ytick.color": INK2, "axes.spines.top": False, "axes.spines.right": False,
    "axes.grid": True, "grid.color": GRID, "grid.linewidth": 0.8, "axes.axisbelow": True,
    "figure.dpi": 160, "savefig.bbox": "tight", "savefig.facecolor": "white",
})
NAMES = dict(uk="UK", de="Germany", fr="France", jp="Japan", ch="Switzerland", se="Sweden", it="Italy", nl="Netherlands",
             es="Spain", gr="Greece", au="Australia", hk="Hong Kong", ca="Canada", **{"in": "India"}, kr="Korea", br="Brazil")
per = pd.read_csv(f"{OUT}/per-market-contrasts.csv")
pooled = pd.read_csv(f"{OUT}/pooled-contrasts.csv").assign(market="pooled")
us = pd.read_csv("expansion/v9-lstm/gas-fz/fz-contrasts.csv").assign(market="us")
us["contrast"] = us.contrast.replace({"G1_M4G_minus_M3": "G1_M4G_minus_M3"})
allc = pd.concat([per, pooled, us], ignore_index=True)

panels = [("G1_M4G_minus_M3", "log_density", 1, GL, "Likelihood-trained: log score gain vs GAS"),
          ("F2_M4F_minus_M3", "fz99", -1, FZ, "Tail-trained: 99% tail-loss gain vs GAS")]
order = (per[(per.contrast == "F2_M4F_minus_M3") & (per.measure == "fz99")].sort_values("estimate").market.tolist())
rows = ["us", "pooled"] + order
labels = ["US (reference)", "16 markets pooled"] + [NAMES[k] for k in order]

fig, axes = plt.subplots(1, 2, figsize=(11, 7.2), sharey=True)
for ax, (k, m, sign, col, ttl) in zip(axes, panels):
    for i, mk in enumerate(rows):
        r = allc[(allc.market == mk) & (allc.contrast == k) & (allc.measure == m)].iloc[0]
        lo, hi = sorted([sign * r.lower * 1000, sign * r.upper * 1000]); est = sign * r.estimate * 1000
        s = not (lo < 0 < hi)
        ax.hlines(i, lo, hi, color=col, lw=2.5 if i < 2 else 2, alpha=1 if s else 0.45)
        ax.scatter(est, i, s=70 if i < 2 else 44, color=col if s else "white", edgecolor=col, lw=1.6, zorder=3)
    ax.axvline(0, color=INK2, lw=1)
    ax.axhline(1.5, color=INK2, lw=0.6, ls=(0, (2, 3)))
    ax.set_title(ttl, loc="left", fontsize=10.5, color=INK, fontweight="bold")
    ax.grid(axis="y", visible=False)
    ax.set_xlabel("x1000; right = better than GAS")
axes[0].set_yticks(range(len(rows))); axes[0].set_yticklabels(labels); axes[0].invert_yaxis()
fig.suptitle("Outside the US the density gain holds; the tail gain mostly does not reach significance",
             x=0.01, ha="left", fontsize=12.5, fontweight="bold", color=INK, y=1.0)
fig.text(0.01, 0.955, "LSTM on GAS base, difference vs GAS with 95% block-bootstrap interval. Filled = interval excludes 0; hollow = not significant.",
         fontsize=9, color=INK2, ha="left")
fig.tight_layout(rect=(0, 0, 1, 0.95))
fig.savefig(f"{OUT}/markets-forest.png")
print("ok")
