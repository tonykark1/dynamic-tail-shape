# Forward test of dynamic tails, 2027 to 2031 (protocol, frozen 2026-12-24)

**Status.** Written before any 2027 return exists. The hypotheses come from retrospective studies of the same markets (`PROTOCOL-range.md`, `PROTOCOL-v8.md`), so this is their first test on data nobody could have inspected.

## Stocks and data

The 1,720 names in `expansion/forward/universe-forward.csv` (17 markets, SHA-256 `0476f211052ec5a75f749406be4671b0f3264f8995f394ef662293d6c169b088`). No name is added, and none is dropped for what happens after the freeze. Prices come from the provider and intake code used so far.

Snapshots are downloaded in January 2027 (for fitting), after each quarter end, and in January 2028. A stock missing from the last snapshot is taken from the newest earlier one that has it. Names without data in any snapshot are listed in the results.

## Fitting and scoring

`expansion/run_forward.py` and `expansion/forward.R`, frozen at the commit that adds this file.

1. **Fit, by 31 January 2027.** Parameters are estimated on the last 1,000 sessions of each market up to 31 December 2026. A stock is eligible if that window is complete, has no adjustment flag, has an admissible GJR fit whose volatility stays at or above 0.05% a day, and has at most 10% zero returns. Nothing after the window affects eligibility. Parameter files and SHA-256 hashes are committed at once.
2. **Score, January 2028.** Stored parameters are applied to every 2027 session. A missing session is skipped and the model state is carried over it. A stock that stops trading is scored to its last session. The script stops if any parameter file differs from its published hash.
3. The same two steps repeat each year through test year 2031, with a new fit each January.

Models: M1, M3 (fixed and GAS shape on GJR), RX, RXG (the same on the range-based GJR-X), and M1c, RXc (fixed shape plus one tail-trained offset), as defined in `PROTOCOL-range.md`. The option-implied model V2 is left out because its data source is not under our control.

## Hypotheses

Year-to-year variation in 2005 to 2025 gives approximate power for a two-sided 5% test, before the Holm adjustment. The 99% tests have little power in one year, so they are not decided in one year.

| Id | Contrast | Metric | Predicted | Power, 1 year | Power, 5 years | Decided |
|---|---|---|---|---:|---:|---|
| F1 | M3 - M1 | log score | > 0 | 0.69 | 1.00 | after 2027 |
| F2 | (RXG - RX) - (M3 - M1) | log score | < 0 | 0.73 | 1.00 | after 2027 |
| F3 | RX - M1 | log score | > 0 | 0.58 | 1.00 | after 2027 |
| T1 | RX - M1 | 99% FZ0 | < 0 | 0.17 | 0.60 | after 2031 |
| T2 | M3 - M1 | 99% FZ0 | > 0 | 0.13 | 0.45 | after 2031 |
| T3 | (RXG - RX) - (M3 - M1) | 99% FZ0 | < 0 | 0.17 | 0.61 | after 2031 |
| T4 | RXc - RX | 99% FZ0 | < 0 | low | low | after 2031 |

T4 is expected to be the weakest, since its gain appears only from 2011 in the retrospective data.

## Inference

`expansion/report_forward.R`: date-level means of paired differences on identical stock-days, stock-weighted (primary) and market-weighted, circular block bootstrap with 20-session blocks, 20,000 replications, seed 20261201, Holm adjustment within the F family and within the T family. A hypothesis is supported if its adjusted p-value is below 0.05 and the sign is as predicted. Yearly T estimates before 2031 are published as descriptive and are not tests. F estimates after 2027 are updates, and the 2027 decision stands.

A sensitivity result leaves out the 2027 sessions before the parameter hashes were made public. All results are published whatever they show, including failures.

## Checks done before the freeze

Fitting on data up to the previous December and scoring the next year reproduces the published range-study scores within 1e-12 for Greece 2024, the Netherlands 2026, Germany 2020 and Canada 2026 (`tests/test_forward.R`). The full chain, including a vanished stock, a refused refit and a tampered parameter file, was rehearsed on 2026 data for Greece, the Netherlands and Switzerland. The download step was checked only for unchanged defaults, since no new data was downloaded.

## Limits

The names are current constituents at the freeze, so the test describes firms that were large in late 2026. The provider can revise past prices. One vendor supplies all data.

## Deviations and outcome

**Addendum 1 (2026-12-26, before any 2027 return exists): software record.** The protocol did not name package versions. `expansion/forward/environment.txt`, written by `expansion/forward_env.R`, lists them with hashes of the source files: R 4.6.1, `rugarch` 1.5.6, `Rsolnp` 2.0.1, `data.table` 1.18.6.1, `Rcpp` 1.1.2. The author of `rugarch` has announced that its maintenance ends around 2027, so all five yearly fits use version 1.5.6, installed from the CRAN archive if needed. `run_forward.py` takes the library location from the environment variable `R_LIBS`, which must point to these versions. Before each fit and each score the record is written again and compared, and any difference is reported here before results are read. Models, code, hypotheses and tests are unchanged.

No outcome yet.
