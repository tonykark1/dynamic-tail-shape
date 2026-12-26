"""Stage 0 of expansion v2: download long daily histories and run the intake screens.

Writes into expansion/long-v1/:
  raw/<SYMBOL>.json            provider payloads (not redistributed)
  intake-audit.csv             one row per universe symbol with screen outcomes and SHA-256
  returns-wide.csv.gz          percentage log returns on the KO reference calendar (NA if missing)
  adjflag-wide.csv.gz          1 where the dividend-adjustment residual exceeds 5e-6
"""
from __future__ import annotations

import hashlib
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

import numpy as np
import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
OUT = Path(os.environ.get("EXP_OUT", ROOT / "expansion" / "long-v1"))
RAW = OUT / "raw"
URL = ("https://query1.finance.yahoo.com/v8/finance/chart/{v}?period1=631152000&period2=@P2@"
       "&interval=1d&events=div%2Csplits&includeAdjustedClose=true").replace("@P2@", os.environ.get("EXP_PERIOD2", "1794355200"))
END = os.environ.get("EXP_END", "2026-11-10")   # the forward test sets EXP_END and EXP_PERIOD2; defaults reproduce earlier studies
# v5 (international): local calendar, currencies and exchange-suffixed symbols. Defaults reproduce v2 and v4 exactly.
TZ = os.environ.get("EXP_TZ", "America/New_York")
REF = os.environ.get("EXP_REF", "KO")
CURRENCIES = os.environ.get("EXP_CURRENCY", "USD").split(",")
KEEP_DOTS = os.environ.get("EXP_KEEP_DOTS") == "1"


def provider(symbol: str) -> str:
    return symbol if KEEP_DOTS else symbol.replace(".", "-")


def fetch(symbol: str) -> Path:
    path = RAW / f"{symbol}.json"
    if path.exists():
        return path
    request = urllib.request.Request(URL.format(v=provider(symbol)),
                                     headers={"User-Agent": "Mozilla/5.0 (research-replication)"})
    last = "unknown"
    for attempt in range(4):
        try:
            with urllib.request.urlopen(request, timeout=30) as response:
                payload = response.read()
            tmp = path.with_suffix(".partial")
            tmp.write_bytes(payload)
            tmp.replace(path)
            time.sleep(0.35)
            return path
        except urllib.error.HTTPError as error:
            last = f"HTTP {error.code}"
            if 400 <= error.code < 500 and error.code != 429:   # e.g. delisted ticker: record, do not retry
                break
            time.sleep(5 * (attempt + 1))
        except (urllib.error.URLError, TimeoutError) as error:
            last = type(error).__name__
            time.sleep(5 * (attempt + 1))
    # Record the failure as a provider error so intake logs it and the run continues.
    path.write_text(json.dumps({"chart": {"result": None, "error": {"code": last}}}), encoding="utf8")
    return path


def ny_dates(ts) -> pd.Index:
    return pd.Index(pd.to_datetime(ts, unit="s", utc=True).tz_convert(TZ).strftime("%Y-%m-%d"))


def main() -> None:
    RAW.mkdir(parents=True, exist_ok=True)
    universe = pd.read_csv(os.environ.get("EXP_UNIVERSE", ROOT / "expansion" / "universe-candidates.csv")).ticker.drop_duplicates().tolist()
    symbols = [REF] + [s for s in universe if s != REF]
    for k, s in enumerate(symbols, 1):
        fetch(s)
        if k % 50 == 0:
            print(f"downloaded {k}/{len(symbols)}", flush=True)

    audit, adjusted, flags = [], {}, {}
    for s in symbols:
        path = RAW / f"{s}.json"
        payload = path.read_bytes()
        row = {"symbol": s, "in_universe": s in universe, "sha256": hashlib.sha256(payload).hexdigest()}
        try:
            chart = json.loads(payload)["chart"]
            result = (chart.get("result") or [None])[0]
            if chart.get("error") or not result or not result.get("timestamp"):
                raise ValueError("provider error or empty history")
            meta = result["meta"]
            row.update(provider_symbol=meta.get("symbol"), currency=meta.get("currency"),
                       instrument=meta.get("instrumentType"), name=meta.get("longName", ""))
            if meta.get("symbol") != provider(s):
                raise ValueError("provider identity mismatch")
            allowed = os.environ.get("EXP_INSTRUMENTS", "EQUITY").split(",")   # v4: EQUITY,ETF,CRYPTOCURRENCY
            if meta.get("currency") not in CURRENCIES or meta.get("instrumentType") not in allowed:
                raise ValueError("not a " + "/".join(CURRENCIES) + " " + "/".join(allowed).lower())
            dates = ny_dates(result["timestamp"])
            if not (dates.is_unique and dates.is_monotonic_increasing):
                raise ValueError("non-monotonic dates")
            ind = result["indicators"]
            a = pd.Series(ind["adjclose"][0]["adjclose"], index=dates, dtype="float64").loc[:END]
            c = pd.Series(ind["quote"][0]["close"], index=dates, dtype="float64").loc[:END]
            good = np.isfinite(a) & (a > 0) & np.isfinite(c) & (c > 0)
            a, c = a[good], c[good]
            events = result.get("events", {}) or {}
            div = {ny_dates([e["date"]])[0]: e["amount"] for e in events.get("dividends", {}).values()}
            implausible = pd.Series(False, index=a.index)
            if meta.get("currency") == "GBp":   # v5 deviation 1: Yahoo applies LSE pence dividends to adjclose at 1/100 scale; rebuild adjclose from close and dividends
                d = a.index.to_series().map(div).fillna(0)
                ratio = d / c.shift()
                implausible = ratio >= 0.5                     # mis-scaled dividend record: not applied, and the session is flagged
                factor = (1 - ratio.where(~implausible, 0)).fillna(1)
                a = c * factor[::-1].cumprod()[::-1].shift(-1).fillna(1)
                div = {k: v for k, v in div.items() if k not in set(implausible[implausible].index)}
            residual = (np.log(a / c).diff() + np.log1p(-a.index.to_series().map(div).fillna(0) / c.shift())).abs()
            adjusted[s] = a
            flags[s] = ((residual > 5e-6) | implausible).astype(int)
            row.update(status="ok", first=a.index[0], last=a.index[-1], sessions=len(a),
                       adjustment_flags=int(flags[s].sum()), splits=len(events.get("splits", {})),
                       dividends=len(div))
        except Exception as error:  # every failure is recorded, never silently dropped
            row.update(status=str(error))
        audit.append(row)

    calendar = adjusted[REF].index
    returns = pd.DataFrame({s: 100 * np.log(a.reindex(calendar)).diff() for s, a in adjusted.items()}, index=calendar)
    flagged = pd.DataFrame({s: f.reindex(calendar).fillna(0).astype(int) for s, f in flags.items()}, index=calendar)
    audit = pd.DataFrame(audit)
    off = {s: int((~a.index.isin(calendar)).sum()) for s, a in adjusted.items()}
    audit["off_calendar_sessions"] = audit.symbol.map(off)
    audit["moves_over_50pct"] = audit.symbol.map({s: int((returns[s].abs() > 50).sum()) for s in returns})
    universe_cols = [s for s in returns.columns if s in universe]
    returns[universe_cols].to_csv(OUT / "returns-wide.csv.gz", index_label="date", float_format="%.10g")
    flagged[universe_cols].to_csv(OUT / "adjflag-wide.csv.gz", index_label="date")
    audit.to_csv(OUT / "intake-audit.csv", index=False)
    ok = audit[(audit.status == "ok") & audit.in_universe]
    print(f"calendar {calendar[0]}..{calendar[-1]} ({len(calendar)} sessions); "
          f"{len(ok)}/{len(universe)} universe symbols passed intake")
    print(audit[audit.status != "ok"][["symbol", "status"]].to_string(index=False))


if __name__ == "__main__":
    sys.exit(main())
