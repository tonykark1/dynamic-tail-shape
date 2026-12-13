# Provenance

This repository is a consolidated copy of a research project originally built in a Codex workspace,
`Documents/Codex/2026-11-03/build-the-first-milestone-of-my/` (called "the workspace" below).
Files were **copied, not moved**. The workspace copies stay frozen as the audit trail, and every hash
recorded in `results/*/manifest.json` refers to them.

## What came from where

| Repo path | Workspace source | Notes |
|---|---|---|
| `R/`, `R/upstream/`, `tests/test_shape.R`, `python/` | `dynamic-nu-research/R`, `dynamic-nu-research/*.py` | Core code. `R/archive/` holds phase scripts kept for checkpoint provenance. |
| `docs/*.md`, `docs/protocols/` | `dynamic-nu-research/*.md` | Renamed to lower case. The protocols were frozen before scoring. |
| `paper/` | `dynamic-nu-research/manuscript.md`, `LITERATURE_REVIEW.md` | Working-paper draft. |
| `results/core/`, `results/portfolio/` | `dynamic-nu-research/results` | CSV, PNG, TXT, JSON and logs only. See "Not copied". |
| `results/compute/` | `outputs/dynamic-t-performance-v1` | Runtime and parallel-scaling benchmarks. |
| `data/prices-decade-panel.csv` (not in git) | `outputs/tailrisk-decade-v1/candidate-adjusted-prices.csv` | 47-column adjusted-price panel; the study uses 10 of the columns. Yahoo-derived data are not redistributed. `scripts/fetch_prices.py` rebuilds the panel, and `data/SHA256SUMS` records the frozen vintage. The price files were also removed from this repository's git history before publication. |
| `transfer/` | `outputs/dynamic-t-empirical-v1`, `outputs/dynamic-t-expansion-v1/expansion-protocol.md`, `outputs/equity100-pilot`, `work/*.R/py` | Retrospective 61-stock transfer replay and the monthly volatility attribution. Frozen on 2026-11-29. |

## Not copied (large artifacts; to be published as a checksummed release asset)

- `dynamic-nu-research/results/forecasts.csv.gz` (185 MB: forecast-level rows for the core study)
- `egarch-forecasts.csv.gz`, `factorial-forecasts.csv.gz`, all `*.rds` checkpoints, `results/neural/`
- the 61-stock forecast archives (`outputs/dynamic-t-empirical-v1/eligible/*.rds`, `shards/`, `matched-forecast-differences.csv.gz`, `oos-scores.csv`)

## Superseded workspace stages (not part of this repo)

| Workspace path | Why superseded |
|---|---|
| `outputs/tailrisk-milestone` … `tailrisk-milestone9`, `tailrisk-milestone9-audit` (+ zips) | Earlier synthetic GJR/Student-t marginal and LSTM milestones. Their verified pieces (M4 cache, M8 data and LSTM helpers) are vendored in `R/upstream/`, and the M8 PITs were re-audited (`results/core/m8-audit.txt`). |
| `dynamic-nu-research.zip` | Snapshot from 2026-11-24, before the portfolio pilot was completed. |
| `outputs/dynamic-t-26-completed-tasks.zip`, `outputs/dynamic-t-expansion-v1.zip` | Intermediate archives of the expansion work. |
| `outputs/linkedin-*`, `tail-thickness-carousel`, `dynamic-nu-research/LINKEDIN.md`, `post-1-visuals/` | Social-media drafts, not research outputs. |

## Related but separate project

The dependence/copula study (47–50 securities, 2,513 dates: `outputs/decade-research-brief-v1`,
`tailrisk-scientific-audit-20261118`, `tailrisk-publication`, `tail-risk-public-release`, `tailrisk-*50`)
asks a different question, namely when updating dependence improves portfolio VaR/ES. It will be
consolidated in its own repository.

## Completion of the portfolio pilot

The 20-date portfolio pilot was completed on 2026-11-29. The first 11 dates had been computed under a
250-second launcher limit. The remaining 9 were run with the unchanged `R/portfolio.R`, which has the
same checkpoint key (`c72013136827503d5d3197232b520a25`) and deterministic seeds. All 20 checkpoints
passed key and payload-hash checks before reporting.
