"""Build the public release asset without redistributing vendor returns.

Included:
* synthetic-data checkpoints (`results/core/synthetic-*.rds`) and their LSTM training states;
* synthetic forecast rows from `forecasts.csv.gz`, with all columns;
* real-data forecasts with outcome columns removed: only the issued forecast (nu, mu, sigma,
  VaR, ES) per stock-date and model. Realized returns, PIT, log density, breach flags and FZ0
  are dropped, because each one can be inverted to recover the return. EWMA rows are dropped
  entirely: with the fixed EWMA decay, consecutive sigma forecasts give back |return| exactly
  (checked 2026-12-01: correlation 1.0000 with realized absolute returns). GJR and EGARCH
  parameters are not released, so their sigma paths do not identify returns;
* portfolio-pilot checkpoints (simulated VaR/ES and one equal-weight portfolio return on each of 20 dates).

Excluded: real-data `.rds` checkpoints and real-data LSTM states, which contain realized returns.
Rebuild those from `scripts/fetch_prices.py` and the full pipeline (see docs/reproducibility.md).

Usage (repository root, with the full local artifacts present):
    python scripts/build_release.py
"""
from __future__ import annotations

import hashlib
import io
import zipfile
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
CORE, PORT, OUT = ROOT / "results" / "core", ROOT / "results" / "portfolio", ROOT / "release"
NAME = "dynamic-tail-shape-artifacts-v1"
OUTCOME = ["realized", "log_density", "pit", "hit975", "idES975", "fz975", "hit99", "idES99", "fz99"]


def sha(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def gz_csv(frame: pd.DataFrame) -> bytes:
    buffer = io.BytesIO()
    frame.to_csv(buffer, index=False, compression={"method": "gzip", "mtime": 0})
    return buffer.getvalue()


def main() -> None:
    entries: dict[str, bytes] = {}
    for path in sorted(CORE.glob("synthetic-*.rds")) + sorted(PORT.glob("portfolio-*.rds")):
        entries[path.relative_to(ROOT).as_posix()] = path.read_bytes()
    for path in sorted((CORE / "neural").glob("synthetic-*/**/*")):
        if path.is_file():
            entries[path.relative_to(ROOT).as_posix()] = path.read_bytes()

    core = pd.read_csv(CORE / "forecasts.csv.gz", low_memory=False)
    synthetic = core["job"].str.startswith("synthetic")
    entries["results/core/synthetic-forecasts.csv.gz"] = gz_csv(core[synthetic])
    real = core[~synthetic & (core["job"] != "real-EWMA")]   # EWMA sigma paths are invertible: see module docstring
    entries["results/core/real-forecasts-issued.csv.gz"] = gz_csv(real.drop(columns=OUTCOME + ["truth"]))
    for name in ("egarch", "factorial"):
        frame = pd.read_csv(CORE / f"{name}-forecasts.csv.gz", low_memory=False)
        entries[f"results/core/{name}-forecasts-issued.csv.gz"] = gz_csv(frame.drop(columns=OUTCOME))

    checksums = "".join(f"{sha(data)}  {name}\n" for name, data in sorted(entries.items()))
    OUT.mkdir(exist_ok=True)
    target = OUT / f"{NAME}.zip"
    with zipfile.ZipFile(target, "w", zipfile.ZIP_DEFLATED, compresslevel=6) as archive:
        for name, data in sorted(entries.items()):
            archive.writestr(zipfile.ZipInfo(name, date_time=(2026, 11, 30, 0, 0, 0)), data, zipfile.ZIP_DEFLATED)
        archive.writestr(zipfile.ZipInfo("CHECKSUMS-contents.txt", date_time=(2026, 11, 30, 0, 0, 0)), checksums)
    digest = sha(target.read_bytes())
    (OUT / f"{NAME}.zip.sha256").write_text(f"{digest}  {target.name}\n", encoding="ascii", newline="\n")
    print(f"{len(entries)} files, {target.stat().st_size / 1e6:.1f} MB, sha256 {digest}")


if __name__ == "__main__":
    main()
