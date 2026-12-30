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

**Addendum 2 (2026-12-26, before any 2027 return exists): price errors on test days.** `docs/crosscheck-gas.md` found vendor price errors on scored days of the retrospective data. The frozen protocol had no rule for them. The rule below uses prices only, never a forecast or a score, and leaves no room for judgement:

1. *Spike.* A move of more than 50 log points is undone within 5 sessions by one opposite move, to within 10% of its size, and the high-low range of both sessions is below 10% or unusable. All sessions from the first to the second are void.
2. *Step.* A move of more than 100 log points on a session whose high-low range is below 5% or unusable. That session is void.

A void session is treated as a missing one: it is not scored, and the model state is carried over it. The rule is applied to test years only, so eligibility and fitting are unchanged. Every void session is published with its market, date, symbol and reason. Code: `expansion/price_screen.R` and `expansion/forward_screen.R`, tested in `tests/test_price_screen.R`. The files frozen on 2026-12-24 are not edited.

The screened scores decide all hypotheses, F1 to F3 and T1 to T4. The unscreened scores, which were the original plan, are evaluated in the same way and published beside them. If the two disagree on a hypothesis, that is stated with the result.

The rule was designed on the retrospective data, after seeing its largest moves. It voids all nine errors listed in `docs/crosscheck-gas.md`. It keeps the moves that look like real collapses, which trade through a wide range, such as AMER3.SA in January 2023, CTD.AX in September 2026 and PARA in November 2026. In those data it voids nothing after 2015, so it is a safeguard and is expected to act rarely. It does not catch errors of less than 100 log points that are not undone, such as an unadjusted two-for-one split or a spin-off like HOLN.SW in 2025. It could void a real move of more than 100 log points on a day with almost no trading range.

**Addendum 3 (2026-12-30, before any 2027 return exists): e-backtest as a secondary check.** The hypotheses compare models. They do not say whether any model forecasts enough risk. The e-backtest of Wang, Wang and Ziegel (Management Science, 2025) is added for that. It decides none of F1 to F3 and T1 to T4, enters neither Holm family, and cannot change a verdict.

- *Statistic.* For M1, M3, RX and RXG, each stock and session has the e-statistic of the 99% ES, (v - y)+ / (0.01 (v - e)), where v and e are the VaR and ES forecasts and y is the return. Its expected value is at most 1 if the VaR is right and the ES is not too small.
- *Series.* The statistics are averaged over all stocks quoted on a calendar date (main series), and over the stocks of each market (17 further series). An average of e-values is an e-value.
- *Betting.* The rule is that of our retrospective study of 28 December 2026: capital starts at 1, the fraction bet maximises log growth over the last 500 earlier sessions of the forward test, on a grid from 0 to 0.5 in steps of 0.01, and starts at 0. No retrospective data enters. The process continues from year to year.
- *Reading.* A model is rejected if its capital ever reaches 20, which has probability of at most 5% for a model that is right. This holds at every look, so the process is reported after each scored year without a correction for repeated looks. There is no correction across the four models and the market series, which are descriptive.
- *Stocks.* The share of stocks rejected is reported for each model, for stocks with at least 250 scored sessions. It is descriptive, and it is empty for markets with fewer sessions in the first year.
- *What we expect.* In the retrospective data both M1 and M3 were rejected in 14 of 17 markets, over many years. So all models may be rejected before 2032. That would mean they understate tail risk, whatever the hypotheses on the ranking say. One year is short, and no rejection after 2027 would not show that a model is adequate. The test detects risk that is too low, not too high.

The screened sessions of Addendum 2 are used. Code: `expansion/forward_ebacktest.R`, run after `forward_screen.R`. It runs the frozen scoring function again to obtain VaR and ES, and stops unless the 99% FZ0 equals the stored screened score. Checks in `tests/test_forward_ebacktest.R`: none of 100 simulated correct models and all of 20 with too thin tails were rejected, the statistics for Greece 2024 equal those from the stored retrospective forecasts, and the command line was rehearsed on that year. The files frozen on 2026-12-24 are not edited.

No outcome yet.
