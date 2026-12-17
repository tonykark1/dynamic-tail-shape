"""Presentation exhibits for docs/presentation.md, modelled on 2025-26 professional forecast-evaluation reports.

  presentation/scorecard.png        GAS minus fixed-t by market group and loss (expansion/v8/contrasts.csv)
  presentation/forest.png           the same contrast per market, with 95% intervals (presentation/by-market-ci.csv)
  presentation/rolling.png          one-year rolling advantage of GAS, crisis periods shaded (presentation/daily-diff.csv)
  presentation/decomposition.png    Phase 1: where the oracle gain is lost (expansion/phase1-v1/decomposition.csv)
  presentation/levers.png           what moves 99% loss: shape choices against volatility information
  presentation/consistency.md       loss-difference consistency table (presentation/consistency.csv)

Reads tracked aggregates only. Run scripts/presentation_data.R first. Usage: python scripts/presentation_figures.py
"""
from __future__ import annotations

from pathlib import Path

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt  # noqa: E402
import numpy as np  # noqa: E402
import pandas as pd  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "presentation"
SURF, INK, INK2, GRID = "#ffffff", "#191919", "#666666", "#e6e6e6"
BETTER, WORSE, NEUTRAL = "#257de0", "#f47230", "#efefef"      # diverging poles + neutral midpoint
CAT = ["#257de0", "#f47230", "#00b894"]                          # categorical slots 1-3
SHADE = "#f2f2f2"
plt.rcParams.update({"font.family": "DejaVu Sans", "font.size": 9, "axes.edgecolor": INK2, "axes.labelcolor": INK,
                     "xtick.color": INK2, "ytick.color": INK, "axes.facecolor": SURF, "figure.facecolor": SURF,
                     "svg.hashsalt": "dts", "path.simplify": False})
MEASURES = [("log_density", "Log score"), ("fz975", "97.5% VaR/ES loss"), ("fz99", "99% VaR/ES loss")]
MARKET = {"us": "US", "uk": "UK", "de": "Germany", "fr": "France", "ch": "Switzerland", "nl": "Netherlands", "es": "Spain",
          "it": "Italy", "se": "Sweden", "jp": "Japan", "au": "Australia", "hk": "Hong Kong", "gr": "Greece", "ca": "Canada",
          "in": "India", "kr": "Korea", "br": "Brazil", "pooled": "All 17 (stock-weighted)"}


def clean(ax, grid_axis="x"):
    for s in ("top", "right"):
        ax.spines[s].set_visible(False)
    ax.grid(axis=grid_axis, color=GRID, lw=.6)
    ax.set_axisbelow(True)


def verdict(measure, est, lo, hi):
    """+1 dynamic better, -1 dynamic worse, 0 interval includes 0. Log score: higher is better. FZ0: lower is better."""
    if lo <= 0 <= hi:
        return 0
    good = est > 0 if measure == "log_density" else est < 0
    return 1 if good else -1


def fmt(x):
    return f"{x * 1e3:+.2f}"


def scorecard():
    c = pd.read_csv(ROOT / "expansion/v8/contrasts.csv")
    c = c[c.contrast == "M3_L - M1_L"]
    groups = [("US", "US, 505 names"), ("Europe", "Europe, 7 markets"), ("Asia-Pacific", "Asia-Pacific + Sweden"),
              ("New (v7)", "Canada, India, Korea, Brazil"), ("Greece", "Greece"), ("All equities", "All equities (17 markets)"),
              ("ETF and crypto", "ETFs and crypto")]
    fig, ax = plt.subplots(figsize=(9.2, 4.1))
    ax.set_xlim(0, 3.9); ax.set_ylim(len(groups) + .2, -1.1); ax.axis("off")
    for j, (_, lab) in enumerate(MEASURES):
        ax.text(1.0 + j * .97 + .45, -.55, lab, ha="center", va="center", weight="bold", color=INK)
    ax.text(.02, -.55, "GAS ν minus fixed ν (ML)", ha="left", va="center", weight="bold", color=INK)
    for i, (g, lab) in enumerate(groups):
        y = i + .1 + (.3 if g == "ETF and crypto" else 0)
        ax.text(.02, y, lab, ha="left", va="center", color=INK, weight="bold" if g == "All equities" else "normal")
        for j, (m, _) in enumerate(MEASURES):
            r = c[(c.group == g) & (c.measure == m)].iloc[0]
            v = verdict(m, r.estimate, r.lower, r.upper)
            fc = {1: BETTER, -1: WORSE, 0: NEUTRAL}[v]
            x0 = 1.0 + j * .97
            ax.add_patch(plt.Rectangle((x0, y - .4), .9, .8, fc=fc, ec=SURF, lw=2))
            tc = SURF if v else INK
            word = {1: "GAS better", -1: "GAS worse", 0: "inconclusive"}[v]
            ax.text(x0 + .45, y - .13, f"{fmt(r.estimate)}  [{fmt(r.lower)}, {fmt(r.upper)}]", ha="center", va="center", color=tc, fontsize=8.2)
            ax.text(x0 + .45, y + .17, word, ha="center", va="center", color=tc, fontsize=7.5, style="italic")
    ax.axhline(len(groups) - 1.25 + .1, xmin=.005, xmax=.995, color=INK2, lw=.6)
    fig.text(.012, .955, "Scorecard: dynamic tail shape against a fixed Student-t, one-day forecasts", weight="bold", fontsize=11, color=INK)
    fig.text(.012, .905, "Differences ×10⁻³ with 95% circular-block bootstrap intervals (20 sessions, equal weight per date). Log score: higher is better. "
             "VaR/ES (FZ0) loss: lower is better.", fontsize=7.8, color=INK2)
    fig.text(.012, .02, "Source: expansion/v8/contrasts.csv (untuned M3_L − M1_L, GJR volatility, rolling 1,000-day windows). Retrospective.", fontsize=7, color=INK2)
    fig.subplots_adjust(left=.01, right=.99, top=.86, bottom=.07)
    fig.savefig(OUT / "scorecard.png", dpi=200)
    plt.close(fig)


def forest():
    b = pd.read_csv(OUT / "by-market-ci.csv")
    b = b[b.contrast.str.endswith("M3_L - M1_L")]
    order = (b[(b.measure if "measure" in b else b.contrast.str.split(":").str[0]) == "fz99"] if False else
             b[b.contrast.str.startswith("fz99")]).query("market != 'pooled'").sort_values("stocks", ascending=False).market.tolist()
    order = order + ["pooled"]
    fig, axes = plt.subplots(1, 2, figsize=(10, 5.6), sharey=True, gridspec_kw={"wspace": .08})
    for ax, (m, lab) in zip(axes, [MEASURES[0], MEASURES[2]]):
        d = b[b.contrast.str.startswith(m + ":")].set_index("market").loc[order].reset_index()
        y = np.arange(len(d)); y[-1] += 1
        for k, r in d.iterrows():
            v = verdict(m, r.estimate, r.lower, r.upper)
            col = {1: BETTER, -1: WORSE, 0: INK2}[v]
            ax.plot([r.lower, r.upper], [y[k], y[k]], color=col, lw=1.6, solid_capstyle="round")
            ax.plot(r.estimate, y[k], marker="D" if r.market == "pooled" else "o", ms=8 if r.market == "pooled" else 6,
                    color=col, mec=SURF, mew=1.5, zorder=3)
        ax.axvline(0, color=INK2, lw=.8, ls="--")
        if m == "fz99":
            ax.set_xlim(-.016, .026)
            for k, r in d.iterrows():
                if r.upper > .026:
                    ax.annotate("", xy=(.026, y[k]), xytext=(.0235, y[k]), arrowprops=dict(arrowstyle="->", color=INK2, lw=1.4))
                    ax.text(.0255, y[k] - .45, f"to {fmt(r.upper)}", ha="right", va="bottom", fontsize=7, color=INK2)
        clean(ax)
        ax.set_title(f"{lab}\n" + ("higher = GAS better" if m == "log_density" else "lower = GAS better"), fontsize=9, color=INK, loc="left")
        ax.xaxis.set_major_formatter(matplotlib.ticker.FuncFormatter(lambda x, _: f"{x * 1e3:+.0f}" if x else "0"))
        ax.set_xlabel("GAS minus fixed ν, ×10⁻³")
    labels = [f"{MARKET[k]}  ({int(s)})" if k != "pooled" else MARKET[k] for k, s in
              zip(order, b[b.contrast.str.startswith("fz99")].set_index("market").loc[order].stocks)]
    yy = np.arange(len(order)); yy[-1] += 1
    axes[0].set_yticks(yy, labels); axes[0].invert_yaxis()
    axes[0].tick_params(axis="y", length=0)
    fig.text(.01, .965, "Per market: dynamic ν improves the density forecast everywhere, and worsens the 99% tail in most markets",
             weight="bold", fontsize=10.5, color=INK)
    fig.text(.01, .925, "Blue: interval favours GAS. Orange: interval favours fixed. Grey: interval includes 0. "
             "Number of stocks in brackets, ordered by size.", fontsize=7.8, color=INK2)
    fig.text(.01, .012, "95% circular-block bootstrap, 20 sessions, 2,000 reps, seed 20261201. Source: presentation/by-market-ci.csv "
             "(v8 stage D, untuned M3_L − M1_L).", fontsize=7, color=INK2)
    fig.subplots_adjust(left=.2, right=.98, top=.83, bottom=.12)
    fig.savefig(OUT / "forest.png", dpi=200)
    plt.close(fig)


def rolling():
    d = pd.read_csv(OUT / "daily-diff.csv", parse_dates=["date"])
    fig, axes = plt.subplots(2, 1, figsize=(10, 5.2), sharex=True, gridspec_kw={"hspace": .25})
    for ax, (m, lab) in zip(axes, [MEASURES[0], MEASURES[2]]):
        s = d[d.contrast == f"{m}: M3_L - M1_L"].sort_values("date").set_index("date").x
        adv = s if m == "log_density" else -s
        r = adv.rolling(250, min_periods=200).mean()
        for a, z in [("2008-01-01", "2009-12-31"), ("2020-02-01", "2020-12-31")]:
            ax.axvspan(pd.Timestamp(a), pd.Timestamp(z), color=SHADE, zorder=0)
        ax.axhline(0, color=INK2, lw=.8, ls="--")
        ax.fill_between(r.index, 0, r.values, where=r.values > 0, color=BETTER, alpha=.25, lw=0)
        ax.fill_between(r.index, 0, r.values, where=r.values < 0, color=WORSE, alpha=.25, lw=0)
        ax.plot(r.index, r.values, color=INK, lw=1.2)
        clean(ax, "y")
        ax.yaxis.set_major_formatter(matplotlib.ticker.FuncFormatter(lambda x, _: f"{x * 1e3:+.0f}" if x else "0"))
        ax.text(.005, 1.02, f"{lab}: GAS advantage over fixed ν, 250-session rolling mean (×10⁻³, above 0 = GAS better)",
                transform=ax.transAxes, fontsize=8.6, color=INK, weight="bold")
    axes[0].text(pd.Timestamp("2008-12-31"), axes[0].get_ylim()[1], "2008–09", ha="center", va="top", fontsize=7.5, color=INK2)
    axes[0].text(pd.Timestamp("2020-07-01"), axes[0].get_ylim()[1], "2020", ha="center", va="top", fontsize=7.5, color=INK2)
    fig.text(.01, .965, "Over time: the density gain is positive throughout, while the 99% penalty peaks in 2008 and 2020 but is present in most years",
             weight="bold", fontsize=10.5, color=INK)
    fig.text(.01, .012, "All 17 equity markets pooled by date, equal weight per stock-day. Source: presentation/daily-diff.csv "
             "(v8 stage D, untuned M3_L − M1_L).", fontsize=7, color=INK2)
    fig.subplots_adjust(left=.06, right=.98, top=.88, bottom=.08)
    fig.savefig(OUT / "rolling.png", dpi=200)
    plt.close(fig)


def decomposition():
    d = pd.read_csv(ROOT / "expansion/phase1-v1/decomposition.csv")
    d = d[(d.measure == "fz99") & (d.N == 50)]
    keep = ["C: constant nu = 6", "G: GAS A = 0.7", "L: phi = 0.970, s = 0.25", "L: phi = 0.970, s = 1.00",
            "L: phi = 0.998, s = 0.25", "L: phi = 0.998, s = 1.00", "R: p = 0.995", "R: p = 0.999"]
    pretty = {"C: constant nu = 6": "Constant ν = 6", "G: GAS A = 0.7": "True GAS ν, A = 0.7",
              "L: phi = 0.970, s = 0.25": "Latent AR, φ = 0.97, weak", "L: phi = 0.970, s = 1.00": "Latent AR, φ = 0.97, strong",
              "L: phi = 0.998, s = 0.25": "Latent AR, φ = 0.998, weak", "L: phi = 0.998, s = 1.00": "Latent AR, φ = 0.998, strong",
              "R: p = 0.995": "Regimes ν ∈ {4, 12}, p = 0.995", "R: p = 0.999": "Regimes ν ∈ {4, 12}, p = 0.999"}
    comps = [("Fstar - DT", "Captured by estimated GAS", CAT[0]), ("DT - Dstar", "Estimation loss", CAT[1]),
             ("Dstar - Ohist", "Specification loss (GAS class)", CAT[2])]
    fig, axes = plt.subplots(1, 2, figsize=(10.5, 4.8), sharey=True, gridspec_kw={"wspace": .06})
    for ax, T in zip(axes, [250, 2500]):
        sub = d[d["T"] == T].set_index("label").loc[keep]
        y = np.arange(len(keep))
        for k, lab in enumerate(keep):
            r = sub.loc[lab]; pos = neg = 0.
            for col, name, c in comps:
                v = r[col]
                left = pos if v >= 0 else neg + v
                ax.barh(y[k], abs(v), left=left, height=.62, color=c, ec=SURF, lw=1, label=name if k == 0 else None)
                if v >= 0:
                    pos += v
                else:
                    neg += v
            ax.plot(r["Fstar - Ohist"], y[k], marker="|", ms=14, mew=2, color=INK, label="Available gain (oracle over fixed)" if k == 0 else None)
        ax.axvline(0, color=INK2, lw=.8)
        clean(ax)
        ax.set_title(f"T = {T:,} training days, N = 50 assets", fontsize=9, loc="left", color=INK)
        ax.xaxis.set_major_formatter(matplotlib.ticker.FuncFormatter(lambda x, _: f"{x * 1e3:+.0f}" if x else "0"))
        ax.set_xlabel("99% FZ0, ×10⁻³ (right = gain over fixed ν)")
    axes[0].set_yticks(np.arange(len(keep)), [pretty[k] for k in keep]); axes[0].invert_yaxis(); axes[0].tick_params(axis="y", length=0)
    h, l = axes[0].get_legend_handles_labels()
    fig.legend(h, l, loc="upper left", bbox_to_anchor=(.2, .9), ncol=4, frameon=False, fontsize=7.8)
    fig.text(.01, .965, "Known-truth simulation: the oracle's gain over fixed ν, split into what GAS captures and what it loses",
             weight="bold", fontsize=10.5, color=INK)
    fig.text(.01, .012, "Bars sum to the black tick: Fstar − Ohist = (Fstar − DT) + (DT − Dstar) + (Dstar − Ohist). Ohist sees past returns only. "
             "Mean over 100 replications. Source: expansion/phase1-v1/decomposition.csv.", fontsize=7, color=INK2)
    fig.subplots_adjust(left=.2, right=.98, top=.8, bottom=.13)
    fig.savefig(OUT / "decomposition.png", dpi=200)
    plt.close(fig)


def levers():
    v8 = pd.read_csv(ROOT / "expansion/v8/contrasts.csv").query("group == 'All equities' and measure == 'fz99'").set_index("contrast")
    evt = pd.read_csv(ROOT / "expansion/evt/contrasts.csv").query("weighting == 'stock' and measure == 'fz99'")
    evt = evt[evt.group.str.startswith("Part 2")].set_index("contrast")
    pzc = pd.read_csv(ROOT / "expansion/pzc/contrasts.csv").query("weighting == 'stock' and measure == 'fz99'")
    pzc = pzc[pzc.group.str.startswith("Part 2")].set_index("contrast")
    iv = pd.read_csv(ROOT / "expansion/ivrv/contrasts.csv").query("subset == 'all' and measure == 'fz99'").set_index("contrast")
    rows = [("Make ν dynamic (GAS, untuned)", v8.loc["M3_L - M1_L"], "17 markets"),
            ("Make ν dynamic, both sides tuned for 99%", v8.loc["M3S_f99 - M1S_f99"], "17 markets"),
            ("Tune fixed ν on 99% loss, shrink across stocks", v8.loc["M1S_f99 - M1_L"], "17 markets"),
            ("Pooled-ξ EVT tail instead of Student-t", evt.loc["EVTP - M1_L"], "15 markets"),
            ("Filtered historical simulation instead", pzc.loc["FHS - M1_L"], "15 markets"),
            ("Add implied volatility to the scale", iv.loc["V1 - M1"], "US 2021–26")]
    fig, ax = plt.subplots(figsize=(9.6, 3.9))
    y = np.arange(len(rows))
    for k, (lab, r, scope) in enumerate(rows):
        v = verdict("fz99", r.estimate, r.lower, r.upper)
        col = {1: BETTER, -1: WORSE, 0: INK2}[v]
        ax.plot([r.lower, r.upper], [k, k], color=col, lw=1.8, solid_capstyle="round")
        ax.plot(r.estimate, k, "o", ms=7, color=col, mec=SURF, mew=1.5, zorder=3)
        ax.text(max(r.upper, 0) + .0012, k, f"{fmt(r.estimate)}   ({scope})", va="center", fontsize=7.8, color=INK)
    ax.axvline(0, color=INK2, lw=.8, ls="--")
    ax.set_yticks(y, [r[0] for r in rows]); ax.invert_yaxis(); ax.tick_params(axis="y", length=0)
    clean(ax)
    ax.set_xlim(-.058, .032)
    ax.xaxis.set_major_formatter(matplotlib.ticker.FuncFormatter(lambda x, _: f"{x * 1e3:+.0f}" if x else "0"))
    ax.set_xlabel("Change in 99% FZ0 loss, ×10⁻³ (left = better)")
    fig.text(.01, .955, "What moves the 99% forecast: volatility information dwarfs every tail-shape choice", weight="bold", fontsize=10.5, color=INK)
    fig.text(.01, .9, "Each change against its own baseline (ML fixed-t, or tuned fixed-t for the tuned row), 95% block-bootstrap intervals, stock-weighted. "
             "Scopes differ, so read magnitudes, not ranks.", fontsize=7.6, color=INK2)
    fig.text(.01, .015, "Sources: expansion/v8, evt, pzc and ivrv contrasts.csv. PZC dynamic semiparametric models (+0.13 to +0.15) are off the scale.",
             fontsize=7, color=INK2)
    fig.subplots_adjust(left=.34, right=.97, top=.84, bottom=.17)
    fig.savefig(OUT / "levers.png", dpi=200)
    plt.close(fig)


def consistency():
    c = pd.read_csv(OUT / "consistency.csv")
    d = pd.read_csv(OUT / "daily-diff.csv").sort_values("date")
    def underwater(contrast):
        x = d[d.contrast == contrast].x.to_numpy()
        a = x if contrast.startswith("log") else -x
        cum = np.cumsum(a); peak = np.maximum.accumulate(np.r_[0, cum])[1:]
        run = best = 0
        for below in cum < peak:
            run = run + 1 if below else 0; best = max(best, run)
        return best
    c["underwater"] = [underwater(k) for k in c.contrast]
    names = {"log_density: M3_L - M1_L": "Log score, GAS vs fixed", "fz975: M3_L - M1_L": "97.5% FZ0, GAS vs fixed",
             "fz99: M3_L - M1_L": "99% FZ0, GAS vs fixed", "fz99: M3S_f99 - M1S_f99": "99% FZ0, tuned GAS vs tuned fixed"}
    lines = ["| Comparison | Mean advantage ×10⁻³ [95% CI] | Days GAS ahead | Years GAS ahead | Annualised ratio | Longest stretch behind its best (sessions) | ρ(1) |",
             "|---|---|---|---|---|---|---|"]
    for _, r in c.iterrows():
        lines.append(f"| {names[r.contrast]} | {fmt(r.mean_advantage)} [{fmt(r.lower)}, {fmt(r.upper)}] | {r.hit_rate_days:.0%} | "
                     f"{int(r.years_favouring)} of {int(r.years)} | {r.annualised_ratio:+.2f} | {int(r.underwater):,} | {r.rho1:+.2f} |")
    (OUT / "consistency.md").write_text("\n".join(lines) + "\n", encoding="utf-8")


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    scorecard(); levers(); decomposition()
    if (OUT / "by-market-ci.csv").exists():
        forest(); rolling(); consistency()
    print("presentation exhibits written to", OUT)
