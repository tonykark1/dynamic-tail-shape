# Multi-horizon study: do the one-day findings hold at 5, 10 and 22 trading days?

Written 2026-12-16 and committed before any h > 1 forecast was scored on market data.

## Status: retrospective

Every stock-year used here has already been scored at h = 1 (v2 for the US, v5 for Europe), and the one-day results are known. This study therefore asks whether known one-day conclusions carry over to longer horizons. It is not a confirmatory test on unseen data. The expectations below are written before scoring so that the direction of any surprise can be read, and every expectation is reported whether or not it is met.

Before freezing, the code was run only on synthetic data (`tests/test_horizons.R`) and on three US stocks in 2013 to time it and to check that h = 1 reproduces the stage B M1 forecasts (largest absolute difference in VaR, ES and log density 1e-14). No score at h > 1 was summarised or compared across models before this file was committed.

## Question

All earlier results concern one-day forecasts. With GJR volatility, GAS-updated tail shape (M3) improves the one-day log score but worsens 99% FZ0 against fixed Student-t (M1). Risk managers also use one-week, ten-day (Basel) and one-month horizons. Over h days, shocks are summed and the GJR recursion feeds simulated shocks back into volatility, so both the density gain and the tail penalty could shrink, persist or grow. The study measures the M3 − M1 contrasts at h = 5, 10 and 22 on the same stock-years, with h = 1 as the matched reference.

## Target

For an origin t, the target is the h-day cumulative log return Y = y_t + … + y_{t+h−1}, in percent (the panels store 100 × log price changes, so the sum is exact). The forecast uses information up to day t − 1, exactly like the one-day forecast for day t.

Origins are restricted to those whose whole h-day window lies inside the test year, so that parameters frozen at the start of the year are used throughout and no window crosses a re-estimation. Each test year therefore loses fewer than h days at its end.

## Inputs (unchanged, reused)

The inputs are the existing stage A GJR(1,1) fits and stage A2 bundles (`stageA/SYMBOL.rds`, `stageA2/origin-YEAR-gjr.rds`), with the same degenerate-forecast screen (`excluded-stock-origins.csv`) as stages B to F. The training window is the 1,000 sessions before the test year. Nothing is refitted except the shape layers, which are re-estimated exactly as in `R/shape.R`: M1's ν by per-stock ML on the training residuals, and M3's (A, B) by pooled `fitgas()` over all stocks of the panel-year, with the per-stock base ν equal to M1's.

## Models and h-day forecasts

Each one-day model is simulated forward with its own dynamics.

- M1 (fixed ML Student-t). Innovations are standardised Student-t with the stock's ML ν. Volatility follows the stock's GJR recursion with frozen coefficients, driven by the simulated shocks.
- M3 (pooled GAS ν). As M1, but along each simulated path ν is updated by the GAS recursion of `R/shape.R` (same score, same pooled A and B, the stock's base), starting from the filtered GAS state at the origin.
- FHS (filtered historical simulation, non-parametric reference). Shocks are resampled with replacement from the stock's 1,000 training standardised residuals, with the same GJR recursion. FHS has no density, so it gets VaR/ES scores only.

The conditional mean μ is the GJR constant. The volatility at the origin is the stage A2 one-step value σ_t.

The first h − 1 days are simulated on M paths. The h-th day is integrated analytically (conditional Monte Carlo). Given a path, Y equals the path sum plus μ plus σ_{t+h−1} times a standardised Student-t (or an FHS atom), so the h-day forecast is an equal-weight mixture of M location-scale components. VaR is the α-quantile of the mixture CDF, found by a safeguarded secant search. ES is the mixture's lower partial expectation divided by α, in closed form for Student-t components and exact over the 1,000 atoms for FHS. The log density is the log of the mixture density at Y. At h = 1 the mixture has a single component, so the forecasts equal the stage B forecasts exactly. The integration removes the largest part of the Monte Carlo noise in the tail, because the last day's distribution is not sampled. Code: `expansion/horizons.cpp`, `expansion/worker_horizons.R`; synthetic checks in `tests/test_horizons.R` compare the mixture VaR/ES with brute-force simulation of the h-day sum.

Paths and seeds:
- primary: M = 1,000 paths, non-overlapping origins (below), seed stream 0;
- Monte Carlo replicate: M = 1,000, identical origins, seed stream 2, on test years divisible by 4 (1996, 2000, …, 2024 in the US);
- overlapping secondary: M = 250, every daily origin, seed stream 1.

The seed for a stock-year is 20261216 + stream offset (0, 100000 or 200000) + 1000 × (year − 1990) + the stock's position in the sorted stage A symbol list. M1, M3 and FHS restart from the same seed for each stock-year and horizon (common random numbers).

Monte Carlo error is reported separately from sampling error. For each contrast, the per-cell Monte Carlo variance is estimated from the replicate years as half the mean squared difference between the two seed streams' contrast values. This gives a Monte Carlo standard error for each pooled estimate, assuming independence across stock-origins (true by construction). Finite M also biases simulated VaR/ES towards slightly worse scores. It is gauged descriptively by comparing, on the non-overlapping origins, the M = 1,000 primary scores with the M = 250 overlapping run. This bias affects all three models and is absent at h = 1.

## Scoring

At each origin the realised Y is scored by:
- log score of the h-day mixture density (M1, M3);
- FZ0 at α = 2.5% and α = 1%, with the formula of `R/shape.R` `evaluate()`;
- VaR breach indicators at both levels; PIT is stored but not tested.

FZ0 differences are invariant to the scale of Y, so values at different h can be compared as numbers, but they are not per-day quantities and are not rescaled.

## Overlap handling

Primary design: non-overlapping h-day blocks, starting at the first test day of each year (origins 1, 1 + h, 1 + 2h, …). Blocks are aligned across stocks within a panel-year. At h = 1 all days are used, as in stage B.

Secondary design: every daily origin. The resulting loss series is autocorrelated by construction (MA(h − 1) at least). It is handled only through the block bootstrap below, with blocks several times longer than h.

## Inference

Matched rows only: a stock-origin enters a contrast only if every model in that contrast has a finite score there.

Date-level means are computed over the origin dates (the union calendar when panels are pooled). Intervals come from a circular block bootstrap of the date-mean series with 2,000 replications and seed 20261201, as in `report_v8.R`. The block covers 60 sessions: ⌈60/h⌉ consecutive origins in the primary design (60, 12, 6 and 3 origins for h = 1, 5, 10, 22) and 60 daily origins in the secondary design. A 120-session sensitivity is also reported. A 95% interval that excludes 0 is marked *.

Stock-weighted results average the union-calendar date means (each date's mean over all stocks). Market-weighted results first average within each market on each date, then across markets present on that date. With the US alone the two coincide; they differ only if Europe is added.

Contrasts at every h: M3 − M1 (log score, FZ0 97.5%, FZ0 99%), FHS − M1 (FZ0 97.5%, FZ0 99%) and FHS − M3 (FZ0 99%). Breach rates are reported for every model, level and h.

## Panels and years

The US panel (`expansion/long-v1`), test years 1995–2026, is primary: about 11,850 screened stock-years. If compute allows after the US primary and Monte Carlo replicate, the seven v5 European markets (uk, de, fr, ch, nl, es, it; test years 2001–2026) are run in the primary design only and reported as a separate group and pooled with the US, stock- and market-weighted. The US overlapping run comes last.

Compute: at most 4 worker processes at BelowNormal priority, CPU only, one task per (mode, panel, year), driver `expansion/run_horizons.py`, launcher `expansion/launch_horizons.ps1`, report `expansion/report_horizons.R` → `expansion/horizons/{RESULTS-horizons.md, contrasts.csv, levels.csv, mcse.csv}`. Per-stock outputs (`stageH*/hz-YEAR.rds`) contain forecasts derived from prices and stay out of git.

## Expectations (written before scoring; descriptive, not confirmatory)

All three refer to the US primary design, stock-weighted.

- H1. The density gain survives aggregation but shrinks. M3 − M1 in log score is positive at h = 5 with an interval excluding 0, and its point estimate at h = 22 is smaller than at h = 5. Reason: with B ≤ 0.98 the GAS ν reverts towards its base within days, and summing shocks pushes the h-day distribution towards normality, so the shape matters less.
- H2. The 99% tail penalty persists at h = 5 but shrinks with h. M3 − M1 in 99% FZ0 is positive at h = 5 with an interval excluding 0, and its point estimate at h = 22 is smaller in absolute value than at h = 5.
- H3. At the ten-day horizon and the 97.5% ES level used by the Basel FRTB, the shape choice does not matter: the interval of M3 − M1 in 97.5% FZ0 at h = 10 includes 0.

Any other pattern is reported as found. An expectation that is not met is reported with the same prominence as one that is.

## Limits stated in advance

Parameters are frozen for the year, so the h-day forecasts inherit any GJR misspecification. The simulated h-day distribution is the model's own; no direct h-day model (for example square-root-of-time scaling or a model fitted to h-day returns) is compared. The number of independent h-day blocks per year is small at h = 22 (11), so intervals widen with h, and a non-significant contrast at long horizons is weak evidence of no difference. The study uses current index constituents, so survivorship bias applies as in v2.

## Deviations

Deviation 1 (2026-12-16, post hoc, after the full results were seen). The finite-path gauge turned out much larger than expected. On the same US non-overlapping origins, M = 250 instead of M = 1,000 worsens each model's mean 99% FZ0 by 0.035 to 0.066 and its log score by 0.008 to 0.022. The worsening differs between models: at h = 10 and 22 it is larger for M1 than for M3 and FHS. If the bias falls as 1/M, the M = 1,000 primary still carries a bias of about one third of these gaps, and the M3 − M1 contrast at 99% would be biased towards M3 by roughly 0.0025 (h = 10) and 0.004 (h = 22), about the size of the contrasts themselves. Two additions follow, both labelled post hoc in the results:
- an M = 4,000 run (seed stream 3, offset 300000) on the US test years 2000, 2008, 2016 and 2024, primary origins, h = 5, 10, 22, to check whether the scores move as 1/M across M = 250, 1,000 and 4,000;
- a bias-corrected sensitivity for each US contrast, the Richardson extrapolation v_1000 − (v_250 − v_1000)/3 computed cell by cell on the primary origins and passed through the same date-block bootstrap.

The primary M = 1,000 tables and the verdicts against H1–H3 stay as defined above. The corrected figures are reported next to them and are used only to say whether a verdict depends on finite-path bias.

Deviation 2 (2026-12-16, post hoc, requested after the results were seen, written and committed before any of its statistics were computed). The comparison that matters for a regulator is the Basel backtest and the capital it drives, and banks mostly use historical simulation, so FHS is the relevant benchmark there. This addition is descriptive and has no expectations. It uses the stored primary forecasts (M = 1,000) for M1, M3 and FHS in the US and in the seven European markets, with the stock-year as the unit, as in v6 Part A.
- Backtest: each stock-year's one-day 99% VaR breaches (h = 1 rows) give a Basel traffic-light zone (green below the 95% binomial point, red from the 99.99% point, for that year's number of days), a Basel 2.5 plus factor (0 for up to 4 breaches per 250 days, then 0.40, 0.50, 0.65, 0.75, 0.85, and 1 from 10) and an FRTB-style multiplier (1.5 for up to 4, then 1.70, 1.76, 1.83, 1.88, 1.92, and 2.0 from 10), all scaled to 250 days. Kupiec rejection at 5% is reported too.
- Capital proxies, in percent of position value, with the multiplier from the same year's breaches (ex post and illustrative, as in v6): C1 = (3 + plus factor) × mean one-day 99% VaR × √10 (square-root-of-time); C2 = (3 + plus factor) × mean simulated ten-day 99% VaR over the year's non-overlapping h = 10 origins; C3 = FRTB multiplier × mean simulated ten-day 97.5% ES on the same origins.
- Ten-day calibration: the breach rate of the simulated ten-day 99% VaR on non-overlapping origins.
- Paired differences FHS − M1, M3 − M1 and FHS − M3 for each capital proxy, with 95% intervals from a bootstrap over whole test years (2,000 replications, seed 20261201), also as a percentage of the second model's capital.
Script: expansion/backtest_horizons.R; output expansion/horizons/regulatory/. These are single-stock positions, not a bank's trading book, and the capital figures are proxies, not regulatory capital.
