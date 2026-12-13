"""Rebuild the 61-stock exhibit from frozen aggregate tables. Run from any directory."""
from pathlib import Path
import csv
from math import isclose
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

ROOT = Path(__file__).resolve().parents[1]
MONTH = ROOT / "transfer/results/monthly-refit"
DATA = MONTH / "location-scale-factorial"


def read(path):
    with path.open(encoding="utf-8-sig", newline="") as stream:
        return list(csv.DictReader(stream))


def select(rows, **keys):
    row, = [r for r in rows if all(r[k] == v for k, v in keys.items())]
    return row


def require(condition, message):
    if not condition:
        raise ValueError(message)


def main():
    daily = read(DATA / "volatility-daily-sums.csv")
    stocks = sorted((r for r in read(DATA / "paired-by-stock.csv")
                     if r["comparison"] == "volatility_only"), key=lambda r: float(r["fz99"]))
    roster = {r["symbol"] for r in read(MONTH.parent / "run-roster.csv")}
    fit = read(MONTH / "fit-telemetry.csv")
    dates = [r["date"] for r in daily]
    require(dates == sorted(set(dates)) and len(dates) == 1724, "calendar mismatch")
    require(len(stocks) == len(roster) == 61 and {r["asset"] for r in stocks} == roster, "roster mismatch")
    cells = {}
    for attempt in fit:
        key = attempt["asset"], attempt["month"]
        require(attempt["admissible"] in ("TRUE", "FALSE"), "unknown fit status")
        cells[key] = cells.get(key, False) or attempt["admissible"] == "TRUE"
    require(len(cells) == 5063 and sum(cells.values()) == 5038, "fit grid mismatch")
    for row in daily:
        count = sum(cells[asset, row["date"][:7]] for asset in roster)
        require(count == int(row["n"]), "daily eligible count mismatch")
    n = sum(int(r["n"]) for r in daily)
    effect = sum(float(r["fz99"]) for r in daily) / n
    interval = select(read(DATA / "paired-calendar-intervals.csv"), comparison="volatility_only", metric="fz99", block="20")
    require(n == int(interval["stock_days"]) == 104666 and isclose(effect, float(interval["estimate"]), abs_tol=1e-12), "score mismatch")
    values = [float(r["fz99"]) for r in stocks]
    require(sum(v < 0 for v in values) == 42 and all(v != 0 for v in values), "stock signs changed")
    calibration = read(DATA / "calibration-block-intervals.csv")
    rates = [select(calibration, path=p, metric="hit99", block="20") for p in ("frozen", "volatility_only")]
    hits = [float(r["estimate"]) for r in rates]
    require(isclose(hits[1]-hits[0], sum(float(r["hit99"]) for r in daily)/n, abs_tol=1e-12), "breach difference mismatch")
    for row in rates:
        absolute = select(read(DATA / "absolute-calibration.csv"), path=row["path"], metric="hit99")
        require(float(row["target"]) == .01 and isclose(float(absolute["average"]), float(row["estimate"])), "calibration mismatch")

    fig, (left, right) = plt.subplots(1, 2, figsize=(11, 5.5), gridspec_kw={"width_ratios": [1, 1.55]})
    fig.subplots_adjust(left=.09, right=.98, bottom=.22, top=.76, wspace=.36)
    fig.suptitle("Updating volatility brought breaches closer to target", x=.06, ha="left", fontsize=20, fontweight="bold")
    fig.text(.06, .87, "61 equities  /  1,724 trading sessions  /  fixed conditional mean and Student-t shape", fontsize=11)
    for i, row in enumerate(rates):
        value, low, high = [100*float(row[k]) for k in ("estimate","lower","upper")]
        left.errorbar(i, value, yerr=[[value-low],[high-value]], fmt="o", color="#17695c", capsize=6)
        left.text(i+.09, value, f"{value:.2f}%", va="center")
    left.axhline(1, color="#a54e24", linestyle="--")
    left.text(-.32, 1.035, "1% target", color="#91431d")
    left.set(xticks=[0,1], xticklabels=["Original","Monthly refit"], xlim=(-.4,1.53), ylim=(.8,2.5), ylabel="99% VaR breach rate (%)")
    right.axhline(0, color="#707070", lw=1)
    right.scatter(range(1,62), values, color=["#17695c" if v<0 else "#b45c31" for v in values], s=19)
    right.set(xlabel="Stocks ordered by change in loss", ylabel="Change in mean 99% FZ0", xlim=(-1,63))
    left.set_title("Breach frequency", loc="left")
    right.set_title("42 improved   /   19 worsened", loc="left")
    for ax in (left,right):
        ax.spines[["top","right"]].set_visible(False)
    fig.text(.06,.065,"Monthly minus original. Lower FZ0 is better. Bars show 95% intervals from shared 20-session calendar blocks.",fontsize=10)
    fig.savefig(ROOT / "transfer/results/volatility-exhibit.png", dpi=160)
    plt.close(fig)
    print(f"{n:,} matched stock-days; {len(cells):,} asset-months, 25 failures; paired FZ0 {effect:+.8f}; 95% interval [{float(interval['lower']):+.8f}, {float(interval['upper']):+.8f}]")


if __name__ == "__main__":
    main()
