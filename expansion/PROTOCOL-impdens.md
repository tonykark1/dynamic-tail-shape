# Option-implied density forecasts (protocol, frozen before any scoring)

## Status

Retrospective and short. User request (2026-12-17): "See if forecasting the density gets us somewhere", after the multi-horizon and capital results showed that dynamic ν does not help VaR, ES or capital. The question here is narrower than in PROTOCOL-ivrv.md. That study used IV/RV as a scale and shape driver and found the scale channel large and the shape channel null. This one asks whether the option smile itself, rather than the IV level, carries information about the one-day predictive density, and whether a more direct use of implied volatility in the scale improves the density further. Every US test year here was inspected in v2 to v8 and in the IV/RV study, so nothing is confirmatory in the strict sense. The option data run from February 2019 and are sparse before 2024, so the test years are 2021 to 2026, as in the IV/RV study.

## Data

- Option panel: `expansion/ivrv/data/implied_moments_30d.csv.gz` (gitignored, sha256 bc150d6700f53d99389aa01916d3cb36635cfd42027551f625fd6fa9c8bcd245), unchanged. For the expiry nearest 30 days it holds the ATM IV, the 25-delta call and put IVs, bf25 = (iv25c + iv25p)/2 − atm and bf25_rel = bf25/atm.
- Returns, mean and GJR σ: the US stage A2 bundles with the stage B screen, restricted to stocks in the option panel, exactly as in `expansion/worker_ivrv.R`. Quotes are aligned and carried forward at most 5 trading days with `ivrv_align`.
- Timing: a quote dated t drives the forecast for t + 1, as in the IV/RV study. A predeclared sensitivity lags every option input by one more day.

## Covariates

- Implied scale gap: d_t = log(100 · ATM IV_t / √252) − log σ_{t+1}, where σ_{t+1} is the frozen GJR forecast for day t + 1. It is unknown when there is no quote within 5 days, and then the scale is not adjusted.
- Smile curvature: b_t = bf25_rel_t, winsorised at the pooled 1st and 99th percentiles of the training window, centred at each stock's own training mean when the stock has at least 50 training quotes (otherwise the pooled training mean), and divided by the pooled training standard deviation of the centred values. Unknown values are set to 0. Centring by stock removes the level of the smile, which the per-stock ν base already absorbs, so only its time variation can move the shape.

## Models (per test year; training is the 1,000 days before; parameters frozen through the year)

| Model | Scale | Shape |
|---|---|---|
| M1 | GJR | fixed ν per stock |
| M3 | GJR | pooled GAS ν (stage B `fitgas`) |
| V1 | GJR · exp(θ x_{t−1}), x = log(IV/RV) as in PROTOCOL-ivrv.md | fixed ν per stock, refitted |
| V2 | GJR · exp(κ + θ d_{t−1}) when d is known, GJR otherwise; pooled κ ∈ [−1, 1], θ ∈ [−0.5, 1.5] | fixed ν per stock, refitted given (κ, θ) |
| V2G | as V2 | pooled GAS ν refitted on the V2-standardised residuals |
| V2B | as V2 | e_{t+1} = base + c · b_t, pooled c ∈ [−3, 3], base from V2 |
| M1B | GJR | e_{t+1} = base + c · b_t, pooled c ∈ [−3, 3], base from M1 |

V2 is a geometric blend of the GJR forecast and the option-implied daily volatility (θ = 1 replaces GJR by implied volatility up to the constant κ, which absorbs the variance risk premium). It is fitted by profile likelihood, with ν per stock refitted for each (κ, θ). V1 is reproduced from the IV/RV study for comparison. V2B and M1B nest V2 and M1 at c = 0. A negative c means a steeper smile predicts fatter standardised tails.

## Scoring and inference

One-step log score (primary), and FZ0 at 97.5% and 99% with 99% breach rates (secondary), on stock-days matched across all models. Paired date-level differences use a 20-session circular block bootstrap (2,000 replications, seed 20261201). Subsets: all (primary), option quote known on the previous day, and test years 2024 to 2026.

## Hypotheses (primary subset; a hypothesis is supported if the 95% interval excludes 0 in the stated direction)

- D1 (scale). V2 − V1 in log score > 0. A direct blend with implied volatility forecasts the density better than the IV/RV ratio.
- D2 (smile beyond scale). V2B − V2 in log score > 0. The smile adds density information once implied volatility is in the scale.
- D3 (smile alone). M1B − M1 in log score > 0.
- D4 (dynamic ν after a better scale). (V2G − V2) − (M3 − M1) in log score < 0. The GAS gain shrinks once the scale uses implied volatility, as the volatility-misspecification reading of Part 2 predicts.

Expectations before scoring, for the record: D1 uncertain, D2 and D3 small if present at all, D4 likely. FZ0 contrasts for V2 − M1, V2B − V2, V2G − V2 and M1B − M1 are reported as found and carry no hypothesis. With 6 test years a null is reported as "not detected in 2021 to 2026".

## Sensitivity (predeclared)

The whole model set is rerun with every option input lagged one extra day (IMPD_LAG = 2). A verdict that holds at lag 1 but reverses at lag 2 is reported as timing-dependent.

## Code and run

`expansion/impdens.R` (covariates and fits, reusing `expansion/ivrv.R` and `R/shape.R`), `expansion/worker_impdens.R` (output `expansion/impdens/stage/impdens-YEAR.rds`, gitignored), `expansion/report_impdens.R` (aggregates and `expansion/impdens/RESULTS-impdens.md`). At most 4 BelowNormal Rscript workers, no GPU. A pipeline smoke on a subset of one year may run after this file is committed; its numbers are not looked at for anything but errors and are overwritten by the full run.

## Limits stated in advance

V2 adjusts a frozen GJR rather than refitting a GARCH-X. The Student-t is symmetric, so the risk reversal (skew) is not used. The universe is current constituents. The years are the same as in the IV/RV study, so D1 to D4 are new model comparisons on previously inspected data, not an out-of-sample test of the option-return association.

## Deviations and outcome

Deviation 1 (code fix, 2026-12-17, before any score existed). The first launch failed in every worker before scoring. The smile series was passed through `ivrv_align`, whose IV-crush step divides consecutive quotes and returned NA where bf25_rel was 0. The fix gives the smile series a rising dte so that the crush step never triggers (it is meaningless for the smile). The design is unchanged.

Outcome (run 2026-12-17, 688,322 matched stock-days, both lags; `expansion/impdens/RESULTS-impdens.md`). D1 supported: V2 − V1 log +0.00944 [+0.00779, +0.01113]. D2 not supported: V2B − V2 +0.00005 [−0.00000, +0.00009]. D3 not supported: M1B − M1 +0.00000 [−0.00001, +0.00002]. D4 supported: −0.00265 [−0.00316, −0.00219]. All four verdicts are the same at lag 2. Secondary: V2 − M1 at 99% FZ0 −0.07940*, and V2G − V2 at 99% FZ0 −0.00094 (interval includes 0).
