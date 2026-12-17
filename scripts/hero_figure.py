"""Headline figure for the README and paper: paper/figures/hero.png.

Panel A: GAS minus fixed Student-t shape by test year (483 stocks, GJR volatility) for the log score
         and the 99% joint VaR/ES loss, with 95% date-block intervals (expansion/long-v1/by-year.csv).
Panel B: the dynamic-shape log-score gain on 1995-2012 under three designs
         (expansion/long-v1/v3/pooled/contrasts-pooled.csv).
Reads tracked summaries only. Usage: python scripts/hero_figure.py
"""
from __future__ import annotations

from pathlib import Path

import matplotlib
import matplotlib.ticker

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import pandas as pd  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
BG, INK, MUTED, TEAL, RUST, GREEN = "#fafaf7", "#1f2523", "#7a8580", "#1C695F", "#9B502A", "#426582"
plt.rcParams.update({"font.family": "DejaVu Sans", "font.size": 9, "axes.edgecolor": MUTED, "axes.labelcolor": INK,
                     "xtick.color": INK, "ytick.color": INK, "svg.hashsalt": "dts", "path.simplify": False})


def main() -> None:
    by = pd.read_csv(ROOT / "expansion/long-v1/by-year.csv")
    by = by[(by.subset == "all") & (by["filter"] == "gjr") & (by.model == "M3")].copy()
    by["year"] = by.period.astype(int)
    ct = pd.read_csv(ROOT / "expansion/long-v1/v3/pooled/contrasts-pooled.csv")
    ct = ct[(ct.measure == "log_density") & (ct.period == "pre2013")].set_index("contrast")

    fig = plt.figure(figsize=(11, 4.6), facecolor=BG)
    gs = fig.add_gridspec(2, 2, width_ratios=[1.75, 1], hspace=.12, wspace=.32, left=.06, right=.98, top=.83, bottom=.12)
    panels = [("log_score", "Log score: GAS better than fixed (higher = GAS better)", TEAL),
              ("fz99", "99% VaR/ES loss: GAS worse than fixed (higher = GAS worse)", RUST)]
    for row, (measure, title, colour) in enumerate(panels):
        ax = fig.add_subplot(gs[row, 0], facecolor=BG)
        d = by[by.measure == measure].sort_values("year")
        ax.axvspan(1994.5, 2012.5, color="#e9efe9", zorder=0)
        ax.axhline(0, color=MUTED, lw=.8, ls="--")
        ax.errorbar(d.year, d.estimate, yerr=[d.estimate - d.lower, d.upper - d.estimate], fmt="o", ms=3.2,
                    color=colour, ecolor=colour, elinewidth=.9, capsize=0)
        ax.set_xlim(1994.3, 2026.7)
        ax.text(.005, .93, title, transform=ax.transAxes, fontsize=9, weight="bold", color=colour, va="top")
        for s in ("top", "right"):
            ax.spines[s].set_visible(False)
        if row == 0:
            ax.tick_params(labelbottom=False)
        else:
            ax.set_xlabel("Test year (parameters refitted on the previous 1,000 sessions)")
            ax.text(2000.8, .74, "shaded: 1995–2012, never inspected\nbefore the hypotheses were frozen", transform=ax.get_xaxis_transform(),
                    ha="center", va="top", fontsize=7.5, color=MUTED, style="italic")

    ax = fig.add_subplot(gs[:, 1], facecolor=BG)
    rows = [("M3_minus_M1", "Two-stage\n(GJR, then pooled GAS ν)", TEAL),
            ("P1_J3P_minus_J1", "Joint scale + ν,\npooled GAS", GREEN),
            ("J3_minus_J1", "Joint scale + ν,\nper-stock GAS", RUST)]
    for k, (key, label, colour) in enumerate(rows):
        r = ct.loc[key]
        ax.barh(k, r.estimate, color=colour, height=.55)
        ax.errorbar(r.estimate, k, xerr=[[r.estimate - r.lower], [r.upper - r.estimate]], color=INK, lw=1, capsize=3)
        ax.text(r.upper + .00025 if r.estimate >= 0 else r.lower - .00025, k, f"{r.estimate:+.4f}",
                va="center", ha="left" if r.estimate >= 0 else "right", fontsize=8.5, color=INK)
    ax.set_yticks(range(len(rows)), [r[1] for r in rows], fontsize=8.5)
    ax.invert_yaxis(); ax.axvline(0, color=MUTED, lw=.8, ls="--")
    lo = min(ct.loc[[r[0] for r in rows]].lower.min(), 0); hi = max(ct.loc[[r[0] for r in rows]].upper.max(), 0)
    ax.set_xlim(lo - .4 * (hi - lo), hi + .4 * (hi - lo))
    ax.xaxis.set_major_locator(matplotlib.ticker.MaxNLocator(5, symmetric=True))
    ax.xaxis.set_major_formatter(matplotlib.ticker.FuncFormatter(lambda v, _: f"{v * 1000:+.0f}" if v else "0"))
    ax.set_xlabel("Log-score gain from dynamic ν, 1995–2012 (×10⁻³)")
    ax.set_title("Where does the density gain come from?", loc="left", fontsize=10, weight="bold", color=INK)
    for s in ("top", "right"):
        ax.spines[s].set_visible(False)

    fig.suptitle("Better densities, worse tails: time-varying Student-t shape on 483 US stocks, 1995–2026",
                 x=.06, ha="left", fontsize=13, weight="bold", color=INK)
    fig.text(.06, .885, "Difference versus fixed shape on matched stock-days, with 95% circular block-bootstrap intervals over dates. "
             "Survivorship applies: today's constituents.", fontsize=8.5, color=MUTED)
    out = ROOT / "paper/figures"; out.mkdir(parents=True, exist_ok=True)
    fig.savefig(out / "hero.png", dpi=200, facecolor=BG, metadata={"Software": None})
    print("wrote", out / "hero.png")


if __name__ == "__main__":
    main()
