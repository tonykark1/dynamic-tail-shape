"""Rebuild the adjusted-price panels used by the study from Yahoo Finance's public chart endpoint.

The price data are not redistributed in this repository. This script downloads each symbol's
daily chart, converts timestamps to New York trading dates and assembles the panels the same
way as the original study:

* decade panel: the 47 symbols in data/symbols-decade-panel.txt, inner-joined on dates and
  truncated at 2026-11-10 -> data/prices-decade-panel.csv (the core study uses 10 columns);
* equity100 panel: the decade panel plus the remaining symbols in
  transfer/data/symbols-equity100-panel.txt, reindexed to the decade calendar
  -> transfer/data/prices-equity100-panel.csv.

Yahoo revises adjusted closes whenever a later dividend or split is applied, so a fresh
download normally differs from the frozen November 2026 vintage. The script reports whether
each rebuilt file matches the SHA-256 recorded in data/SHA256SUMS. A mismatch is expected and
means you are working with a later vendor vintage. Price levels then change by a constant
per-symbol factor, which leaves most log returns unchanged.

Usage (from the repository root):
    python scripts/fetch_prices.py                 # decade panel only (enough for the core study)
    python scripts/fetch_prices.py --equity100     # also rebuild the 100-column transfer panel
"""
from __future__ import annotations

import argparse
import hashlib
import json
import time
import urllib.request
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
RAW = ROOT / "data" / "raw"
PERIOD1, PERIOD2 = 1325376000, 1794355200  # 2012-01-01 and 2026-11-11, 00:00 UTC (as in the original fetch)
END = "2026-11-10"
URL = ("https://query1.finance.yahoo.com/v8/finance/chart/{v}?period1={p1}&period2={p2}"
       "&interval=1d&events=div%2Csplits&includeAdjustedClose=true")


def sha256(path: Path) -> str:
    return hashlib.sha256(path.read_bytes()).hexdigest()


def download(symbol: str, pause: float) -> dict:
    """Return the chart result for one symbol, caching the raw JSON under data/raw/."""
    RAW.mkdir(parents=True, exist_ok=True)
    path = RAW / f"{symbol}.json"
    vendor = symbol.replace(".", "-")
    if not path.exists():
        request = urllib.request.Request(URL.format(v=vendor, p1=PERIOD1, p2=PERIOD2),
                                         headers={"User-Agent": "Mozilla/5.0 (research-replication)"})
        with urllib.request.urlopen(request, timeout=30) as response:
            payload = response.read()
        tmp = path.with_suffix(".partial")
        tmp.write_bytes(payload)
        tmp.replace(path)
        time.sleep(pause)
    chart = json.loads(path.read_bytes())["chart"]
    if chart.get("error") or chart["result"][0]["meta"]["symbol"] != vendor:
        raise RuntimeError(f"Provider error or identity mismatch for {symbol}")
    return chart["result"][0]


def adjusted_series(result: dict) -> pd.Series:
    dates = (pd.to_datetime(result["timestamp"], unit="s", utc=True)
             .tz_convert("America/New_York").strftime("%Y-%m-%d"))
    s = pd.Series(result["indicators"]["adjclose"][0]["adjclose"], index=dates, dtype="float64")
    if not (s.index.is_unique and s.index.is_monotonic_increasing):
        raise RuntimeError("Non-monotonic provider dates")
    return s[s.notna() & (s > 0)]


def expected_hashes() -> dict[str, str]:
    out = {}
    for line in (ROOT / "data" / "SHA256SUMS").read_text().splitlines():
        digest, name = line.split(maxsplit=1)
        out[name.lstrip("*")] = digest
    return out


def report(path: Path, recorded: dict[str, str]) -> None:
    rel = path.relative_to(ROOT).as_posix()
    got = sha256(path)
    want = recorded.get(rel)
    status = "MATCHES the frozen study vintage" if got == want else "differs from the frozen vintage (later vendor revision)"
    print(f"{rel}: sha256 {got[:16]}... {status}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--equity100", action="store_true", help="also rebuild the 100-column transfer panel")
    parser.add_argument("--pause", type=float, default=0.3, help="seconds between requests")
    args = parser.parse_args()
    recorded = expected_hashes()

    decade_symbols = (ROOT / "data" / "symbols-decade-panel.txt").read_text().split()
    series = {s: adjusted_series(download(s, args.pause)) for s in decade_symbols}
    panel = pd.concat(series, axis=1).loc[:END].dropna()
    out = ROOT / "data" / "prices-decade-panel.csv"
    panel.to_csv(out, index_label="date", lineterminator="\r\n")
    print(f"Decade panel: {panel.shape[1]} symbols, {len(panel)} dates {panel.index[0]}..{panel.index[-1]}")
    report(out, recorded)

    if args.equity100:
        symbols = (ROOT / "transfer" / "data" / "symbols-equity100-panel.txt").read_text().split()
        wide = panel.copy()
        for s in symbols:
            if s not in wide:
                wide[s] = adjusted_series(download(s, args.pause)).reindex(panel.index)
        wide = wide[symbols]
        missing = wide.columns[wide.isna().any()].tolist()
        if missing:
            print("Warning: missing prices on the study calendar for", ", ".join(missing))
        out = ROOT / "transfer" / "data" / "prices-equity100-panel.csv"
        wide.to_csv(out, lineterminator="\r\n")
        print(f"Equity100 panel: {wide.shape[1]} symbols, {len(wide)} dates")
        report(out, recorded)


if __name__ == "__main__":
    main()
