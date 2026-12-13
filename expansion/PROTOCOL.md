# Expansion v2: wider cross-section and longer history (rolling origin)

Frozen 2026-12-01, before any score in this design was computed. The user directed the expansion: "expand the dataset in both directions of the panel" (2026-12-01).

## Question

Does the core finding hold across many more stocks and three more decades? The finding is that score-driven (GAS) Student-t shape improves the one-day log score over fixed shape while worsening the 99% joint VaR/ES (FZ0) loss.

**Predeclared hypotheses.** These are tested on the pre-2013 evaluation years, which this project has never inspected:
- H1: GAS minus fixed mean log score > 0.
- H2: GAS minus fixed mean 99% FZ0 > 0, meaning GAS is worse.

Years 2013–2026 overlap earlier inspected evaluation periods. They are reported separately as retrospective.

## Universe and data

- **Universe.** The 505 tickers in the workspace list `outputs/equity100-pilot/candidates.csv` (current large-cap constituents, frozen before scoring). This is a current-constituent list, so the panel has **survivorship bias**: firms that were delisted, acquired or went bankrupt before 2026 are missing. Results describe surviving firms.
- **Source.** Yahoo Finance chart endpoint, daily, `period1` = 1990-01-01, `period2` = 2026-11-11, adjusted close. Downloaded 2026-12-01. Raw JSON and SHA-256 are archived locally and not redistributed.
- **Intake screens** (all outcomes logged in `intake-audit.csv`): the provider symbol matches; currency is USD; instrument type is EQUITY; adjusted prices are finite and positive; dates are unique and increasing.
- **Data-integrity flag.** Dividend-adjustment reconciliation uses the original rule: an absolute log-factor residual above 5e-6 flags a stock-day. Absolute daily log returns above 50% are flagged and **kept**, because they include real events such as AAPL on 2000-09-29. A sensitivity analysis excludes stock-origins that contain such a move.
- **Calendar.** The reference calendar is KO's observed sessions. Returns are 100 × the log difference of adjusted closes on consecutive reference sessions.

## Rolling-origin design

- **Test years.** Y = 1995, …, 2026 (2026 ends 2026-11-10).
- **Training window.** The 1,000 reference sessions immediately before the first session of Y. All parameters are estimated on this window and frozen through year Y. State recursions continue causally into Y.
- **Eligibility.** A stock enters origin Y if it has a price on every reference session in the training window and the test year, and no flagged adjustment residual in that span. Ineligible stock-origins are logged.
- **Volatility filters:**
  - GJR-GARCH(1,1) with Student-t innovations and a constant mean, fitted with `rugarch`. Solvers are tried in the order solnp then nlminb, with the admissibility rules of `R/run.R`: omega > 0, nonnegative ARCH terms, and persistence below 1. A failed fit drops that stock-origin from GJR, and the failure is logged.
  - EWMA with λ = 0.94, the training mean, and the initial variance set to the training variance. It is run from the training start.
- **Shape models,** applied to standardized residuals with the same μ and σ within a filter:
  - M0 Gaussian.
  - M1 fixed ν, the training MLE on [2.1, 60].
  - M2 rolling 250-session MLE.
  - M3 GAS with coefficients A and B pooled across the stocks eligible at that origin and fitted on the training window; the intercept is anchored at M1.
  - M6 conditional EVT: a generalized Pareto distribution fitted to training standardized losses above their 90th percentile, giving tail forecasts only.
  - All shape models use the code in `R/shape.R` and `R/evt.R`, unchanged.
- **Scoring.** Raw-return log score, VaR and ES at 97.5% and 99%, FZ0, and breaches, all from `evaluate()` in `R/shape.R`.

## Estimands and inference

- **Primary statistic.** For each date, the cross-sectional mean of the paired difference (model minus M1) over eligible stocks; the statistic is the mean of those date-level values over all dates. Each date gets equal weight regardless of how many stocks are eligible.
- **Intervals.** 95% circular block bootstrap over dates with 20-session blocks, 2,000 replications and seed 20261201. A 60-session block sensitivity is also reported.
- **Primary cells.** GJR filter, M3 vs M1, for the log score and 99% FZ0, on pre-2013 years. H1 and H2 hold if their 95% intervals lie entirely above zero.
- **Secondary and descriptive:**
  - all years, and 2013–2026 alone;
  - eras 1995–1999, 2000–2002, 2003–2007, 2008–2009, 2010–2019 and 2020–2026;
  - single years;
  - the EWMA filter;
  - M2, M0 and M6 versus M1;
  - 97.5% FZ0;
  - breach rates against the nominal rates;
  - per-stock means;
  - the original 10-stock cohort;
  - the large-move exclusion sensitivity.

  There is no multiplicity adjustment for these.

## Execution

- Code lives in `expansion/`. Stages: 0 download and intake; A volatility fits per stock; B shape models and scoring per origin and filter; C report.
- At most 4 parallel worker processes, all at BelowNormal priority.
- Checkpoints are written atomically per task. A rerun skips completed tasks. A failed task is retried once and then recorded.
- `expansion/long-v1/STATUS.json` is updated after every task.
- Wall-clock budget: 18 hours.

## Deviations

Any change after scoring begins is recorded here with a date and a reason.

- **2026-12-01, pipeline smoke test.** Before the full run, the pipeline was tested on 9 symbols (KO, AAPL, BA, BAC, CAT, CSCO, AMZN, CEG, BRK.B) in a scratch folder, scoring two origins:
  - 2008 under GJR, with 7 eligible stocks. GAS minus fixed was +0.0108 for the log score and +0.0345 for 99% FZ0, with an interval spanning zero.
  - 1998 under EWMA, with 6 eligible stocks.

  These years fall in the predeclared pre-2013 period, so a small slice of it was seen before the full run. After seeing them, the only changes were bug fixes: a parenthesis typo, decompressing the panel with base R because `R.utils` is not installed, the type of an empty bootstrap result, and the table formatting for empty periods. The design, models, eligibility rules and estimands are unchanged. Stage 0 also now records a ticker that can no longer be downloaded (for example ANSS, acquired in 2025) as a provider error instead of aborting.
- **2026-12-01, degenerate-forecast screen (added after the first full run).** The first full run produced absurd aggregate values: a mean log-score difference of −5×10¹¹ for M0, and FZ0 differences in the thousands. Diagnosis traced them to 10 GJR stock-origins whose volatility forecast collapsed to about 2×10⁻⁸ % per day: HUBB 1995–1997 and SW 2013–2019. Yahoo's early histories for these tickers are stale price series, with 50–95% zero returns in the training window. SW was listed in 2024, and its earlier history is a back-fill.

  New rule: a stock-origin is excluded from both filters if its GJR volatility forecast anywhere in the training or test window falls below 0.05% per day. A risk system would reject such a forecast as invalid. The rule uses ex-ante forecast inputs only, never test outcomes. Every other stock-origin's minimum GJR forecast is at least 0.15%, so any threshold between 0.001% and 0.1% excludes the same 10 stock-origins. The stale stocks also entered the pooled GAS coefficient fits for their years, so the 20 affected stage-B tasks (1995–1997 and 2013–2019, both filters) were rerun with the screen applied. The unscreened outputs are archived (`stageB-unscreened/`, `RESULTS-unscreened.md`), and the list is in `excluded-stock-origins.csv`.

  The pre-2013 primary cells were seen before this screen was added. Unscreened, they were H1 +0.00399 [+0.00357, +0.00442] and H2 +0.00406 [+0.00258, +0.00567]. The screen removes only HUBB 1995–1997 from that period.
