# Reproducibility

Run every command from the repository root.

## Environment

- R 4.6.1 (x64) with `rugarch` 1.5-6, `data.table` 1.18.6.1, and optionally `torch` 0.17.0 (needed only for the LSTM stage)
- Python 3.12 with `numpy`, `pandas`, `scipy`, `matplotlib`
- Optional environment variables:
  - `RSCRIPT`: path to `Rscript` (default: `Rscript` on `PATH`)
  - `DTS_R_LIB`: extra R library path to put first (for example, a local `torch` install)
  - `DTS_TIMEOUT`: per-worker time limit in seconds for `python/run.py` (default: none)

For the paper build, install Python-Markdown (pip package markdown), pypdf 6.21.4 and reportlab. The HTML renderer fetches KaTeX 0.16.9 from cdnjs. The Windows expansion launchers assume R 4.6.1 and Rtools45. Set DTS_OPTION_CHAIN to the external DoltHub CSV before running expansion/ivrv/build_panel.py.

The original runs used Windows 11 with one numerical-library thread per worker.

## Price data

The adjusted-price panels come from Yahoo Finance and are not redistributed. To rebuild them, run:

```powershell
python scripts/fetch_prices.py               # data/prices-decade-panel.csv (47 symbols, the core study uses 10)
python scripts/fetch_prices.py --equity100   # also transfer/data/prices-equity100-panel.csv
```

The script follows the original construction: the same chart endpoint and period, New York trading dates, and an inner join truncated at 2026-11-10. It reports whether each file matches the SHA-256 of the frozen November 19, 2026 vintage in `data/SHA256SUMS`. Yahoo re-applies dividend adjustments over time, so a later download usually differs in its bytes but not materially. A rebuild on November 30, 2026 produced the same 3,486 dates. For the ten study stocks, its percentage log returns differed from the frozen vintage by at most 0.00015 percentage points.

## Rebuild the 61-stock exhibit

Run `python scripts/volatility_exhibit.py` with Python 3.12 and matplotlib (verified with 3.11.2). This command reads tracked summaries, reconciles solver attempts to eligible asset-months, checks the date-level sums and writes `transfer/results/volatility-exhibit.png`. Uncertainty bars use the archived 20-session common-calendar bootstrap.

## Release asset and local scoring archive

The separate local archive (not bundled with the source snapshot) contains synthetic artifacts, issued real-data forecasts with outcome columns removed, and the portfolio pilot checkpoints. EWMA real-data forecasts are left out, because with a fixed decay their volatility path gives back each absolute daily return. The rolling-origin expansion (`expansion/`) ships no per-date forecasts at all. Only the aggregate tables committed under `expansion/long-v1/` are released, and the per-date results are rebuilt from `scripts/fetch_prices.py` and the expansion pipeline. Verify its SHA-256 sidecar and internal checksum manifest. Recreating the full historical scoring audit requires the separate local outcome-bearing archive. A fresh price download can differ in vintage.

## Historical reporting commands using the full local archive

```powershell
Rscript --vanilla tests/test_shape.R            # score derivative, density, VaR/ES quadrature, GAS recovery (~2 s)
python python/validate_forecasts.py             # independent SciPy check of all 1,627,500 forecast rows (~10 s)
Rscript --vanilla R/report.R                    # core tables and figures (~15 s)
python python/summarize_extra.py
python python/robustness_slices.py
python python/make_figure.py
Rscript --vanilla R/portfolio_report.R          # portfolio pilot tables
python python/package_evidence.py               # docs/portfolio_results.md and results/manifest.json
```

Starting from the full local archive, each of these commands regenerated every committed CSV, PNG and Markdown output with identical bytes.

## Full re-estimation (slow, writes new checkpoints)

```powershell
python python/run.py                            # synthetic A–F and real GJR/sGARCH/EWMA workers
python python/run.py neural synthetic-neural    # CPU LSTM jobs (needs torch)
Rscript --vanilla R/evt.R
Rscript --vanilla R/egarch.R
Rscript --vanilla R/factorial.R
python python/run.py portfolio                  # 20-date portfolio pilot, 5 batches
```

Checkpoints are keyed by the MD5 of their code, protocol and input files, and that hash covers the file paths. The original checkpoints were written under the original workspace layout (`dynamic-nu-research/...`). The repository's scripts would therefore compute different keys, and `m4_read` refuses to reuse those files. To re-estimate, start from empty `results/core/` and `results/portfolio/` folders (the reporting scripts read whatever keys the files carry). Seeds: 1101–1104 for the six synthetic mechanisms, 381 for score recovery, 6810 for the CPU LSTM, 9011 plus block length for date-block inference, and 67003 + 31 × target index + bank for portfolio draws.

Measured runtimes (Ryzen 9 9900X): about 30 s per real-data worker, 8–13 s per neural job, 78 s for EGARCH, and about 35 s per portfolio date with 5 parallel workers. See `docs/execution_status.md` and `results/core/timing-and-parameters.csv`.

## Not runnable from this repository

`python/archive/audit.py` and `python/archive/audit_m8.py` checked the price panel against the raw Yahoo chart archives and against Milestone 8 outputs. Neither is redistributed. Their outputs are kept as `results/core/data-audit.csv` and `results/core/m8-audit.txt`. `R/archive/` holds the phase scripts whose hashes keyed the earliest checkpoints.

## Transfer replay (`transfer/`)

The 61-stock scripts in `transfer/code/` are frozen copies and still use workspace paths. They are included for transparency, not as a one-command rerun. Their summary outputs are in `transfer/results/`.

## External check of the shape filter

`Rscript --vanilla scripts/crosscheck_gas.R sim` compares the filter with the CRAN package `GAS` on simulated data and needs no price data. Results on the market data are in `docs/crosscheck-gas.md`.
