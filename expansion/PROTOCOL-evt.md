# Part 3 benchmark: filtered POT/GPD extreme-value VaR/ES (protocol, frozen before scoring)

Status: **retrospective, multiple looks.** All 18 panels have been scored before (v2 to v8, PZC), so this is a benchmark comparison, not a confirmatory test. This file is committed before the full run. The only scoring done before freezing was a pipeline smoke run on US 2013 (408 stocks), shown at the end.

## Question

Does a standard extreme-value challenger, filtered historical POT/GPD (McNeil and Frey, 2000) on the same GJR standardised residuals, beat the parametric Student-t forecasters at 99% and 97.5% FZ0? This is the second semiparametric benchmark in the Part 3 plan, after PZC (`PROTOCOL-pzc.md`).

## Models (per panel-year; training window = the same 1,000 days as v2 to v8; frozen through the test year)

Volatility and mean come from the existing stage A2 GJR bundles (`stageA2/origin-YEAR-gjr.rds`), with the same excluded-stock-origin screen as stages B to E. Standardised residuals are z = (y − μ)/σ. Losses are L = −z.

- **EVT1 (per-stock ξ).** For each stock, the threshold u is the empirical q-quantile of L in training. The exceedances L − u are fitted by GPD maximum likelihood, with ξ bounded to [−0.5, 0.9] and β profiled.
- **EVTP (pooled ξ).** One ξ per panel-year is shared across stocks, with a β and threshold per stock. This is the cross-sectional analogue of the pooled shape in M1/M3.
- **Risk measures.** With N_u exceedances out of n:
  - VaR_L = u + (β/ξ)[(α n / N_u)^(−ξ) − 1];
  - ES_L = (VaR_L + β − ξ u)/(1 − ξ);
  - on the return scale, VaR = μ + σ·(−VaR_L) and ES = μ + σ·(−ES_L), for α ∈ {0.01, 0.025}.
- **Threshold choice: training and validation only, the v8 split.**
  - Fit on training days 1–750 for each candidate q ∈ {0.90, 0.925, 0.95}, i.e. the top 10%, 7.5% and 5% of losses.
  - Score the mean FZ0 at the target α on standardised validation days 751–1000.
  - Choose the q with the lowest validation loss, separately for each model, α and panel-year.
  - Refit on all 1,000 training days at the chosen q.
  - No test-period data is used for any choice.

## Evaluation

Matched stock-days against M1_L, M3_L, M1S_f99, M3S_f99, M1S_f975 and M3S_f975 (v8 stage D) and FHS (PZC stage E). Rows must be present and finite for every model.

**Inference.** Paired date-level differences, a 20-session circular block bootstrap with 2,000 replications and seed 20261201. Results are shown stock-weighted and market-weighted, for these groups: Part 2 equities (15), all equities (17), each region, and ETF/crypto. 99% breach rates are reported.

**Code:**
- `expansion/evt.R` (model);
- `expansion/worker_evt.R` (stage F; output `stageF/evt-YEAR.rds`);
- `expansion/run_evt.py`, `expansion/launch_evt.ps1` (at most 4 BelowNormal workers; waits for any Phase 1, v8 or PZC launcher);
- `expansion/report_evt.R` → `expansion/evt/{RESULTS-evt.md, contrasts.csv, levels.csv, meta-summary.csv}`;
- tests in `tests/test_evt.R`.

## Expectations (descriptive; written before scoring)

All four are evaluated in Part 2 equities, stock-weighted, unless noted.

- **V1.** EVTP does not beat tuned fixed-t at 99%: the 95% interval of EVTP − M1S_f99 at 99% FZ0 is not entirely below 0.
- **V2.** Pooling ξ helps: EVTP − EVT1 < 0 at 99% FZ0, with the interval excluding 0.
- **V3.** EVTP is no worse than FHS at 99%: EVTP − FHS ≤ 0 as a point estimate. GPD smoothing beyond the empirical quantile should help at 1%.
- **V4.** In ETF/crypto, EVTP beats ML fixed-t at 99% (EVTP − M1_L < 0), as FHS did in the PZC benchmark.

Any other pattern is reported as found. "Not met" outcomes are reported with the same prominence.

## Pipeline smoke run before freezing (US 2013 only; not a result)

On 408 stocks and 102,816 stock-days, stock-weighted 99% FZ0:
- EVTP − M1S_f99 = +0.00806 [−0.00113, +0.01661];
- EVTP − EVT1 = −0.00379 [−0.00732, −0.00022];
- EVTP − FHS = +0.00111 [−0.00412, +0.00537].

The chosen thresholds were q = 0.925 (EVT1) and 0.95 (EVTP). Median ξ was 0.11 per stock and 0.18 pooled. Each panel-year takes about 9 s. The expectations above were written after this smoke run had been seen. V2 agrees with the smoke result and V3 does not; US 2013 is one of 446 panel-years.

## Amendment 1 (before any full scoring): the existing M6 EVT model

After the commit above I found that stage B has scored an EVT model, **M6**, since v2. It is a per-stock POT/GPD on the same GJR residuals, with the threshold fixed at q = 0.90 (`expansion/worker.R`, `evt_forecast`; ported from `R/evt.R`). EVT1 and EVTP are therefore extensions of M6 rather than a new model class. EVT1 adds the validation-chosen threshold; EVTP adds the pooled ξ.

The report now includes M6 on the same matched stock-days, with these contrasts: M6 − M1_L, EVT1 − M6 and EVTP − M6 at 99%, and EVTP − M6 at 97.5%. Rows where M6's fit failed (FZ0 NA) drop out of the matched set for every model.

V1–V4 are unchanged. One descriptive addition, **V5**: tuning the threshold and pooling ξ improve on M6 at 99% (EVTP − M6 < 0).

V5 was written after the US 2013 smoke run with M6 had been seen: EVTP − M6 = −0.00384 [−0.00738, −0.00025] on 102,564 stock-days. That run is one panel-year and not a result.

## Outcome (run 2026-12-12 10:08 to 10:15; 446 panel-years, 0 failures)

The headline group is Part 2 equities (15 markets, 6,565,886 matched stock-days), stock-weighted, 99% FZ0. Market-weighted figures are in `expansion/evt/RESULTS-evt.md`.

- **V1: met.** EVTP − M1S_f99 = −0.00045 [−0.00513, +0.00339]. Pooled-ξ EVT ties tuned fixed-t; it does not beat it.
- **V2: met.** EVTP − EVT1 = −0.00527 [−0.00706, −0.00342]. Pooling ξ is the useful ingredient.
- **V3: met.** EVTP − FHS = −0.01202 [−0.01555, −0.00865].
- **V4: met.** In ETF/crypto, EVTP − M1_L = −0.01735 [−0.03258, −0.00429].
- **V5: met.** EVTP − M6 = −0.00506 [−0.00676, −0.00329]. Market-weighted it is −0.00472 [−0.00908, +0.00058].

**Further findings:**
- **Threshold tuning alone does not help.** EVT1 − M6 = +0.00021 [+0.00007, +0.00035]: EVT1, with its validation-chosen threshold, is slightly *worse* than M6 with q fixed at 0.90. Validation picks q = 0.90 in 265 of 446 panel-years.
- **The untuned dynamic-t loses to pooled EVT.** EVTP − M3_L = −0.00842 [−0.01457, −0.00377].
- **Against ML fixed-t it depends on weighting.** EVTP − M1_L = −0.00459 [−0.01018, −0.00016] stock-weighted, and −0.00234 [−0.00843, +0.00359] market-weighted.
- **97.5%.** EVTP ties M1_L and the tuned fixed-t, and beats FHS (−0.00300*).
- **99% breach rates.** All models over-breach: EVTP 1.09%, M6 1.10%, M1_L 1.17%, FHS 1.23%.
- **Tail index.** The median pooled ξ is 0.135, which corresponds to a tail index of about 7.4, close to the fitted Student-t ν.

**Reading.** A semiparametric EVT tail with a cross-sectionally pooled tail index is as good as the best tuned Student-t at 99%, and better than untuned GAS-ν and FHS. The cross-sectional pooling, not the tail model class, does the work. That matches the v8 finding that shrinkage toward the cross-sectional median helps. Two consistency checks pass: the implied FHS − M1_L (+0.0074) matches the PZC run (+0.00750), and the US 2013 smoke run fell within the range.
