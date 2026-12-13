# Expansion v7: training objectives and a focused score driver

Draft frozen 2026-12-04 before any v7 forecast was computed. User decision (2026-12-04): "Train on different calibration tasks", with both designs below, developed on inspected data and confirmed on never-downloaded markets.

## Question

Every model so far is fitted by maximum likelihood (ML) and then judged on the log score and on the 99% FZ0 loss. The main finding is that dynamic Student-t shape (GAS ν) improves the log score and worsens 99% FZ0. v7 asks whether that trade-off comes from the mismatch between the training objective and the evaluation objective:

1. **Training objectives.** Does dynamic shape still hurt the 99% tail when the shape parameters are trained on a tail objective?
2. **Focused driver.** Does a score-driven shape that is updated by the score of a tail-focused (censored) likelihood, instead of the full likelihood, keep the tail gains without the tail penalty?

## Fixed inputs

Each test year reuses the existing Stage A2 bundle: the same returns, the same GJR mean and scale forecasts, and the same degenerate-forecast screen. Only the shape layer changes. Standardised residuals are z = (y − μ) / σ, and the training window is the 1,000 sessions before the test year, as in v2.

FZ0 is zero-degree homogeneous: FZ0(λq, λe; λy) = FZ0(q, e; y) + log λ. Minimising FZ0 on z is therefore the same as minimising it on returns, up to a constant that does not depend on the shape parameters.

## Training objectives (O)

Each objective is a mean over training stock-days, written so that lower is better:

| Code | Objective | Notes |
|---|---|---|
| L | negative Student-t log likelihood | The existing fit; reproduces M1 and M3 |
| C | negative censored log likelihood (Diks, Panchenko and van Dijk 2011) | Threshold r_j = empirical 10% quantile of stock j's training z. Days with z < r contribute log f(z); other days contribute log(1 − F(r)). |
| F975 | FZ0 at 97.5% | VaR and ES of the standardised t |
| F99 | FZ0 at 99% | VaR and ES of the standardised t |

## Models

For each objective O:

- **M1^O, fixed shape.** Each stock's ν is chosen by minimising O over ν ∈ [2.1, 60]. For L, this is the existing `constant()` fit. For the other objectives, a 61-point grid in η is refined by Brent's method around the best grid point.
- **M3^O, GAS shape with the full-likelihood score driver.** The base η is per stock, from M1^O. One (A, B) per year is shared across stocks and minimises the pooled O. For L this is the existing `fitgas`. For the other objectives, a 10 × 7 grid over A ∈ [0, 5] and B ∈ [0, 0.98] is followed by bounded Nelder–Mead from the best grid point. (0, 0) is kept if it is no worse.
- **G^O, GAS shape with the censored-score driver.** Like M3^O, but the update uses the score of the censored log likelihood with respect to η, at the same threshold r_j:
  - for z < r, the full-likelihood score;
  - otherwise, −∂F(r; ν)/∂η ÷ (1 − F(r; ν)), by central difference with h = 1e-5.

That gives 12 models: 4 objectives × 3 shape designs.

**Sanity gate.** M1^L and M3^L must reproduce the stored stage B M1 and M3 forecasts to 1e-8 for every year. Otherwise the stage stops.

## Evaluation

Each model is scored on matched stock-days with:
- the log score;
- the censored log score (the same r_j, higher is better);
- FZ0 at 97.5% and 99%;
- the 99% breach rate.

The full train × evaluate matrix is reported. Intervals are date-level means with a 20-session circular block bootstrap (2,000 replications, seed 20261201), the same as v2–v5.

## Part 1: development (retrospective)

The development panel is the US GJR set for 2013–2026, whose M1 and M3 scores have already been inspected. Part 1 is exploratory. It is used for:
- checking the code;
- choosing among the pre-listed estimator details only if one fails numerically (each such change is logged);
- writing the confirmatory hypotheses in Part 2.

No Part 2 market is downloaded before Part 2 is frozen and committed.

## Part 2: confirmatory (to be frozen after Part 1, before any download)

**Markets.** These have never been downloaded in this project: Canada (S&P/TSX 60, `.TO`), India (Nifty 50, `.NS`), South Korea (`.KS`), Brazil (Ibovespa, `.SA`) and Taiwan (`.TW`). Each universe is fixed from a dated constituent list before download.

**Pipeline.** Each market runs through the unchanged v5 pipeline: stages 0–B, with GJR scale and the same screens, followed by v7 stage C.

**Hypotheses.** Four hypotheses, stated with their direction, are added here before download, with Bonferroni at 98.75%. Their intended content:
- dynamic shape against fixed shape at 99% FZ0, when both are trained on F99;
- tail training against ML for the dynamic model;
- the censored driver against the full-score driver;
- the best tail-trained dynamic model against the industry-standard M1^L.

## Execution

- At most 4 workers, at BelowNormal priority.
- The MVSK and DWT processes are not touched. No GPU.
- Only aggregate tables are committed.

## Part 1 outcome (development, retrospective; recorded 2026-12-04)

- **Run.** The smoke test was US 2013 (408 stocks, 480 s). The development run was US GJR 2013–2026: 14 years, 0 failures, 1,542,406 matched stock-days on 3,486 dates. The sanity gate passed every year. No estimator detail was changed. Results are in `expansion/v7/dev-us/`.
- **Tail training improves the tail.** Against M1^L, 99% FZ0 changes by −0.00894 for M1^F99, −0.00900 for M3^F99 and −0.00904 for G^F99. The log score falls by about 0.012.
- **Under F99, the pooled GAS coefficients are (0, 0) in the median year.** Training on the 99% tail switches the shape dynamics off. M3^F99 − M1^F99 at 99% FZ0 is −0.00006 [−0.00009, −0.00003].
- **M3^F975 is the compromise.** Against M1^L:
  - log score −0.00008 [−0.00087, +0.00074];
  - 97.5% FZ0 −0.00160 [−0.00228, −0.00094];
  - 99% FZ0 −0.00307 [−0.00565, −0.00083].
- **The censored driver does not help on its own score.** G^C − M3^C:
  - censored log score −0.00024 [−0.00034, −0.00015];
  - 99% FZ0 −0.00213.
- **99% breach rates** stay at 1.33–1.36% for every model. The FZ0 changes come from the ES side.

## Part 2 freeze (2026-12-04, before any ca, in, kr or br price was downloaded)

**Universe.** `universe-v7.csv`, 398 tickers, taken from English Wikipedia on 2026-12-04:
- **Canada (ca):** S&P/TSX 60, 60 names, table "as of January 31, 2026".
- **India (in):** NIFTY 50, 50 names. The table's stated date (8 December 2025) conflicts with rows added in 2026; the rows are used as shown.
- **South Korea (kr):** KOSPI 200, 200 names, undated table. The page was last edited 2026-10-25.
- **Brazil (br):** Ibovespa, 88 share classes, list dated 19 October 2021. It is the only ticker list available and is used as is. Delisted names fail intake and are logged.

**Taiwan** is not run, because no constituent list could be obtained (the Wikipedia index page returns 404). It is not replaced.

**Pipeline.** `launch_v5.ps1 -OutDir v7-markets -WithV7 -Universe expansion\universe-v7.csv -Only ca,in,kr,br -NoReport`. That is stages 0–B, J and Q unchanged from v5, then v7 stage C. Test years are 2001–2026 and the stale screen is 10%.

**Confirmatory hypotheses.** All use the four markets pooled on the union calendar, with the v5 estimator, bootstrap and seed. Each is supported if its 95% interval is on the stated side of 0. Bonferroni 98.75% intervals are reported alongside.

| | Contrast | Measure | Predeclared direction |
|---|---|---|---|
| V1 | M1^F99 − M1^L | 99% FZ0 | < 0 (training on the target improves the 99% tail) |
| V2 | M3^F975 − M1^L | 99% FZ0 | < 0 (the tail-trained dynamic model beats the industry-standard ML fixed-t at 99%) |
| V3 | M3^F975 − M1^L | 97.5% FZ0 | < 0 (and at 97.5%) |
| V4 | G^C − M3^C | censored log score | < 0 (the censored driver does not improve its own focused score) |

V4's direction follows the development result, against the draft's expectation; this is stated openly.

**Descriptive, not tested:**
- the full train × evaluate matrix;
- the log-score cost of M3^F975 against M1^L;
- the share of years with pooled (A, B) = (0, 0) under F99;
- per-market splits;
- the same matrix on the existing European and Asia-Pacific panels, if run later (retrospective).

## Part 2 outcome (confirmatory; recorded 2026-12-05, after the run and before any paper change)

**Execution.**
- The launcher finished at 2026-12-05 02:09 and wrote no report (`-NoReport`).
- Intake:

  | Market | Accepted | Notes |
  |---|---:|---|
  | ca | 60 of 60 | |
  | in | 50 of 50 | |
  | kr | 200 of 200 | |
  | br | 69 of 88 | 19 provider errors or empty histories, as expected for the 2021 list |

- Failed early years, the same pattern as the v5 deviation 3:

  | Market | Stages 0–B | Stages J and Q | Missing EWMA |
  |---|---|---|---|
  | kr | GJR 2001–2003 | 2001–2003 | 2007–2009 |
  | br | GJR 2001–2003 | 2001–2003 | 2005 |

- Stage C had 0 failures. There are 26 calib years each for ca and in, and 23 each for kr and br. The sanity gate passed every year.
- `report_v7.R` uses the v5 estimator: matched stock-days, date means over the union calendar, and the same bootstrap and seed. It was checked against `report_v5.R` before reading the results.
- Pooled result: 1,314,420 matched stock-days on 6,734 dates. Results are in `expansion/v7/v7-confirm/`, with per-market splits in `v7-confirm-<m>/`.

**Hypotheses** (95% interval; Bonferroni 98.75% in brackets):

| | Contrast | Measure | Estimate | 95% | 98.75% | Verdict |
|---|---|---|---:|---:|---:|---|
| V1 | M1^F99 − M1^L | 99% FZ0 | +0.00259 | [−0.00718, +0.01406] | [−0.00903, +0.01860] | not supported |
| V2 | M3^F975 − M1^L | 99% FZ0 | +0.00768 | [−0.00115, +0.01887] | [−0.00265, +0.02365] | not supported |
| V3 | M3^F975 − M1^L | 97.5% FZ0 | +0.00102 | [−0.00245, +0.00507] | [−0.00333, +0.00652] | not supported |
| V4 | G^C − M3^C | censored log score | −0.00067 | [−0.00081, −0.00053] | [−0.00086, −0.00048] | supported |

**Reading.**
- The development result does not transfer. On these markets, training the shape on a tail loss does not improve that tail loss out of sample.
- ML fixed-t is already conservative here: the 99% breach rate is 0.90%, against 1.35% in the US development set.
- The tail-trained models breach at 1.03–1.06% and lose about 0.02 in log score.
- The tail-trained differences are imprecise. Brazil dominates them (V1 +0.024 [−0.002, +0.074]).
- The censored driver again loses on its own focused score, in every market.

**Descriptive.**
- Two-stage GAS (M3^L − M1^L) does not show the equity 99% tail penalty in the pooled panel: −0.00110 [−0.00333, +0.00079]. By market:
  - Canada: +0.00296 [+0.00160, +0.00462];
  - India: −0.00145;
  - Korea: −0.00035;
  - Brazil: −0.00442.
- The log-score gain holds: +0.00428 [+0.00371, +0.00492].
- Under F99, pooled (A, B) is (0, 0) in 39 of 98 market-years: ca 12/26, in 10/26, kr 12/23, br 5/23.
- M3^F99 − M1^F99 at 99% FZ0: −0.00026 [−0.00062, +0.00001].
