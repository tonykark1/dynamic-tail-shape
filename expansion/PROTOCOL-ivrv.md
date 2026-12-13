# Option-implied IV/RV as a driver of tail shape and scale (protocol, frozen before full scoring)

Origin: an exploratory, non-pre-registered finding by the hub session (11 Dec 2026; `expansion/ivrv/README-hub-study.md`, code `expansion/ivrv/build_panel.py` and `tail_study.py`, outputs `expansion/ivrv/{fama_macbeth,spearman}.csv`). Controlling for trailing realised vol, ATM implied vol predicts the number of 3σ days in the next 63 trading days (t 10.9). This protocol tests whether that information improves one-day VaR/ES and density forecasts.

**Status and limits, stated up front:**
- **Short sample.** Options data run Feb 2019–Aug 2026, and until 2024 they cover only about 3 days a week. Test years are 2021–2026 (6 years), and a training window (1,000 days) has IV for at most about 60–75% of its days in the early years.
- **Retrospective universe.** All US years were inspected in v2–v8. The IV/RV models are new; the returns are not.
- **Survivorship.** The universe is current constituents.
- **Event proxy.** The event control is a proxy (IV crush), not an earnings calendar.
- **Disclosure.** A 40-stock pipeline smoke run on 2022 was seen before this file was written; see the end.

## Data

- **IV panel.** `expansion/ivrv/data/implied_moments_30d.csv.gz` (gitignored; sha256 bc150d6700f53d99389aa01916d3cb36635cfd42027551f625fd6fa9c8bcd245), built by the hub's `build_panel.py` from the DoltHub `post-no-preference/options` option chain. It has the ATM IV of the expiry nearest 30 days.
- **Returns, mean and GJR σ.** The existing US stage A2 bundles (`expansion/long-v1/stageA2/origin-YEAR-gjr.rds`), with the stage B screen applied. Only stocks present in the IV panel are kept.
- **Covariate.**
  - Definition: x_t = log(ATM IV_t / RV_t), where RV_t = √252 · sd(last 21 daily returns). It is winsorised at ±2.
  - IV quotes are carried forward at most 5 trading days.
  - x is centred at the pooled training-window mean. Unknown x (no quote, or the first 20 days) is set to 0 after centring, which means "no information".
  - Timing: x_t uses the close of day t and drives the forecast for t+1. There is no look-ahead (tested).
- **Event days (IV crush).** ATM IV falls to at most 80% of the previous quote, on the same or a nearer expiry (dte not increased), with the two quotes at most 5 trading days apart. The trading days in (previous quote, crush quote] are flagged as event days. The intent is to mark the reaction day to a scheduled announcement, mostly earnings, using option data alone. No earnings calendar is downloaded.

## Step 1 (E1): does the tail-day effect survive the event control?

`expansion/ivrv_tailstudy.py` uses the hub's design unchanged (monthly dates, 63-day window, |r|/σ_hist > 3, Fama–MacBeth on ranks, Newey–West with 3 lags). It runs three specifications:
- (a) tail days ~ atm + rvol;
- (b) tail days on non-event days only ~ atm + rvol;
- (c) tail days ~ atm + rvol + number of future event days (event timing is known in advance from the calendar, so it is a legitimate control).

**E1 rule:** the IV effect "survives" if the atm slope in (b) keeps at least half of its value in (a) and has t > 2. Otherwise it is "mostly scheduled events". Specification (c) is reported alongside.

## Step 2: forecasting models (per test year; training = the 1,000 days before; all parameters frozen through the year)

| Model | Shape | Scale |
|---|---|---|
| M1 | fixed ν per stock (ML on training) | GJR |
| M3 | pooled GAS ν (A, B) as in stage B (`fitgas`) | GJR |
| M1X | e_{t+1} = base + c·x_t (pooled c; the M3X form with a = b = 0) | GJR |
| M3X | e_{t+1} = (1−b)·base + b·e_t + a·s_t + c·x_t (pooled a, b, c; bounds a ∈ [0, 5], b ∈ [0, 0.98], c ∈ [−3, 3]) | GJR |
| V1 | fixed ν per stock, refitted given θ | GJR σ_t · exp(θ·x_{t−1}), pooled θ ∈ [−1, 1] (the "GJR with an IV input" variant) |

Here base = eta(ν̂) per stock, as in M3. M1X and M3X nest M1 and M3 at c = 0. M3X starts from the M3 fit as well as the two standard starts. V1 is a multiplicative IV adjustment to the frozen GJR variance, not a refitted GARCH-X. That is a simplification, stated as such.

## Scoring and inference

Daily one-step log score and FZ0 at 97.5% and 99%, on matched stock-days, with 99% breach rates. Paired date-level differences use a 20-session circular block bootstrap (2,000 reps, seed 20261201).

Subsets:
- **all** (primary);
- **no event window** (stock-days not flagged);
- **IV known** (x_{t−1} observed);
- **2024–2026** (the daily-coverage years).

## Hypotheses (primary subset "all"; directional; supported if the 95% interval excludes 0 in the stated direction)

- **IV1 (density).** Adding x to the GAS shape filter improves the log score: M3X − M3 > 0.
- **IV2 (tail, shape channel).** IV/RV in the shape improves 99% FZ0: M1X − M1 < 0.
- **IV3 (tail, scale channel).** IV/RV in the scale improves 99% FZ0: V1 − M1 < 0.
- **IV4 (events).** E1 as above. In addition, the 99% FZ0 gains in IV2 and IV3 shrink by at least half on the no-event subset if the effect comes from scheduled events. This is descriptive.

With 6 test years, a null result is weak evidence of no effect. It will be reported as "not detected in 2021–2026", not as "no effect".

## Code and run

- Model functions: `expansion/ivrv.R`.
- Worker: `expansion/worker_ivrv.R` (output `expansion/ivrv/stage/ivrv-YEAR.rds`, gitignored).
- Report: `expansion/report_ivrv.R`, giving `expansion/ivrv/{RESULTS-ivrv.md, contrasts.csv, levels.csv, fits.csv}`. E1 writes `expansion/ivrv/E1-*.csv`.
- Tests: `tests/test_ivrv.R`.
- Launcher: `expansion/launch_ivrv.ps1`. It waits for the Phase 1 and EVT launchers, then runs at most 4 BelowNormal Rscript workers. No GPU.

## Pipeline smoke run before freezing (not a result)

**Run:** 2022, the first 40 stocks only, 25 s.
**Fitted values:** M3 (A, B) = (0.53, 0.98); M3X c = 0.018; M1X c = 0.68; θ = 0.23. IV coverage was 60% in training and 88% in the test year; the event share was 0.57% of test stock-days.
**Results:**
- M3X − M3 log = −0.00046 [−0.00071, −0.00022].
- M1X − M1 at 99% FZ0 = +0.00762 [+0.00353, +0.01230].
- V1 − M1 log = +0.00246 (interval includes 0).

These are 40 stocks in one year. The hypotheses above follow the hub's finding and were not changed after seeing them.

## Outcome (run 2026-12-12 10:16 to 10:22; 6 test years, 461–474 stocks a year, 688,322 matched stock-days)

All figures are for the primary subset "all", with 95% block-bootstrap intervals. Full tables are in `expansion/ivrv/RESULTS-ivrv.md`.

- **IV1 (density, shape channel): not supported.** M3X − M3 in log score = +0.00003 [−0.00025, +0.00029]. Adding x to the GAS shape filter adds nothing: the fitted c is about 0.01–0.05.
- **IV2 (99% tail, shape channel): not supported, and the sign is reversed.** M1X − M1 at 99% FZ0 = +0.01249 [+0.01001, +0.01540]. With x in the shape, 99% FZ0 is *worse*, although log score improves slightly (+0.00105*). The fitted c > 0 means high IV/RV *thins* the standardised tail, so IV/RV acts as a volatility signal, not a tail-shape signal. M3X − M3 at 99% is also worse (+0.00408*).
- **IV3 (99% tail, scale channel): supported, and large.** V1 − M1 at 99% FZ0 = −0.04468 [−0.05401, −0.03636]. At 97.5% it is −0.02867*, and log score is +0.00590*. The 99% breach rate falls from 1.27% to 1.22%. θ is 0.24–0.30 in every year. This is about ten times the size of any shape effect in the project.
- **IV4 (events).** E1: the atm slope keeps 92% of its size once event days are excluded (0.407 against 0.444; Newey–West t 10.5). **The IV effect survives the event control.** The control for the number of future event days is null (t −1.2). The event proxy flags about 0.9 days per stock per 63 trading days and contains 10.3% of tail days. On no-event stock-days the V1 gain at 99% shrinks by 28%, to −0.03210*, which is less than half, so the effect is not mostly scheduled events.

**Post-hoc timing check (not pre-registered).** The option snapshot time within the day is not documented, so a quote dated t could contain overnight information. I reran every model with the covariate lagged one extra day (IVRV_LAG = 2; `expansion/ivrv/posthoc-lag2/`). V1 − M1 at 99% FZ0 = −0.04117 [−0.05040, −0.03346], 92% of the gain. The result is not an overnight look-ahead artefact.

**Reading.** In 2021–2026, option-implied volatility relative to realised volatility is highly informative about the next day's *scale*, beyond GJR, and uninformative or harmful as a driver of tail *shape*. This fits the Part 2 thesis: what looks like tail dynamics in returns is mostly a volatility-forecasting problem. The fix that works is a better volatility input, not dynamic ν.

**Caveats.**
- The sample is short (6 test years).
- V1 is a multiplicative adjustment to a frozen GJR, not a refitted GARCH-X.
- All US years had been inspected before.
- The IV/RV-tail link was discovered on overlapping data (the hub's study), so IV3 is confirmatory only for the new forecasting models, not for the underlying association.
