"""Daily high/low variance on each panel's return calendar (expansion/PROTOCOL-range.md).

    python expansion/range_export.py PANEL_DIR...   e.g. long-v1 intl-v1/uk
Writes expansion/range/data/<key>.csv.gz (gitignored) and one row per panel to expansion/range/intake/<key>.csv.
"""
import gzip
import json
import os
import sys
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parent
LN = 100 / np.sqrt(4 * np.log(2))   # log range -> percent standard deviation


def usable(q: pd.DataFrame) -> pd.Series:
    ok = np.isfinite(q).all(axis=1) & (q > 0).all(axis=1) & (q.high > q.low)
    return ok & (q.high >= q[["open", "close"]].max(axis=1) * (1 - 1e-4)) & (q.low <= q[["open", "close"]].min(axis=1) * (1 + 1e-4))


def limited(r: pd.Series) -> tuple[pd.Series, pd.Series]:
    """Limit the log range to [0.1, 10] times its median over the previous 250 sessions (min 60 usable)."""
    m = r.rolling(250, min_periods=60).median().shift(1)
    out = r.where(m.isna(), r.clip(lower=0.1 * m, upper=10 * m))
    return out, (out != r) & r.notna()


def panel(rel: str) -> dict:
    folder = ROOT / rel
    stored = pd.read_csv(folder / "returns-wide.csv.gz", index_col="date")
    flags = pd.read_csv(folder / "adjflag-wide.csv.gz", index_col="date")
    cols, stats, dev = {}, {"usable": 0, "days": 0, "limited": 0, "flat": 0}, []
    for s in stored.columns:
        res = json.loads((folder / "raw" / f"{s}.json").read_bytes())["chart"]["result"][0]
        dates = pd.to_datetime(res["timestamp"], unit="s", utc=True).tz_convert(res["meta"]["exchangeTimezoneName"]).strftime("%Y-%m-%d")
        q = pd.DataFrame({k: res["indicators"]["quote"][0][k] for k in ("open", "high", "low", "close")}, index=dates, dtype="float64")
        assert q.index.is_unique, s
        adj = pd.Series(res["indicators"]["adjclose"][0]["adjclose"], index=dates, dtype="float64")
        ok = usable(q)
        r, cap = limited(np.log(q.high / q.low).where(ok).reindex(stored.index))
        cols[s] = (LN * r) ** 2
        seen = stored[s].notna()
        stats["days"] += int(seen.sum()); stats["usable"] += int((seen & r.notna()).sum()); stats["limited"] += int((seen & cap).sum())
        stats["flat"] += int((seen & (q.high == q.low).reindex(stored.index, fill_value=False)).sum())
        price = q.close if res["meta"]["currency"] == "GBp" else adj
        price = price.where((price > 0) & (q.close > 0)).reindex(stored.index)
        d = (100 * np.log(price).diff() - stored[s]).abs()
        dev.append(d.median() if res["meta"]["currency"] == "GBp" else d.max())
        if dev[-1] > 1e-4:
            raise SystemExit(f"{rel} {s}: rebuilt returns differ from stored returns by {dev[-1]}")
    key = rel.split("/")[-1]
    out = Path(os.environ.get("RG_DATA", ROOT / "range"))   # the forward test keeps its own copy
    for d in ("data", "intake"):
        (out / d).mkdir(parents=True, exist_ok=True)
    pd.DataFrame(cols, index=stored.index).to_csv(out / "data" / f"{key}.csv.gz", index_label="date", float_format="%.8g")
    row = {"panel": key, "stocks": len(cols), "stock_days": stats["days"], "usable_share": stats["usable"] / stats["days"],
           "flat_share": stats["flat"] / stats["days"], "limited_share": stats["limited"] / stats["days"], "max_return_dev": max(dev)}
    pd.DataFrame([row]).to_csv(out / "intake" / f"{key}.csv", index=False)
    return row


if __name__ == "__main__":
    for rel in sys.argv[1:]:
        print(panel(rel), flush=True)
