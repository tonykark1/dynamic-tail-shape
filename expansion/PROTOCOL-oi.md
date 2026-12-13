# Option-implied information: does it tell a risk manager when to update volatility or tail shape?

Frozen on 2026-12-11, before any option-implied (OI) forecast was scored. User direction (2026-12-11): "experiment on this dataset based on the most appropriate projects we have done", where the dataset is the Cboe volatility-index panel.

## Status: new models on retrospective data, one look

Every US stock-year used here was scored in v2, v3, v8 and PZC. The OI models below have never been computed or scored. The hypotheses are written before the one scoring run. Read the results as a first, predeclared look at new models on a panel that has already been inspected. They are not an untouched holdout.

## Question

The roadmap asks when a risk manager should update volatility or tail thickness to improve one-day downside forecasts. Every earlier study used only each series' own past returns, through GJR or GAS. Option prices carry forward-looking information that neither filter sees. This study asks:

1. Does market-wide implied volatility, measured against each stock's own GJR forecast, improve the scale forecast?
2. Does an option-implied tail measure (Cboe SKEW, or VVIX) improve the tail-shape forecast?
3. Is a shape update still useful once the scale is updated?

## Data

- **Cboe indices:** VIX, SKEW and VVIX, from the Cboe daily-price files. `scripts/get_cboe_vol_data.R` downloads them into `../cboe_data/cboe_vol_panel.csv`, outside the repo because Cboe data are not redistributed.
  - Downloaded 2026-12-11; the panel has 9,341 rows through 2026-12-10.
  - SHA-256 of the panel is recorded in `expansion/oi/DATA.md`.
  - Known bad prints: VVIX 2006-03-15 to 2006-03-21 and 2006-11-13. VVIX is used only for test years from 2011, so its 1,000-session training windows start in 2007 and avoid these prints. VIX9D, VIX3M, VIX6M, GVZ and OVX are not used.
- **Stocks:** the US GJR stage A2 bundles (`expansion/long-v1`), test years 1995–2026, with the same excluded stock-origins as stages B–E.
- **Timing:** the predictor for session t is the last Cboe close dated strictly before t, or missing if that close is more than 7 calendar days old. A missing predictor on any row stops the year (data gate). Cboe index closes (16:15 ET) are known before the next session opens.

## Models

All models use the stage A2 GJR μ and σ_t. They are fitted on the 1,000-session training window by maximum likelihood, and the parameters are frozen through the test year. z = (y − μ)/σ_t, and the Student-t is unit-variance with ν_t = 2.1 + 57.9·logistic(η_t), as in `R/shape.R`.

- **B0: fixed Student-t.** Per-stock ML ν. It must reproduce the v8 stage D M1_L shape to a relative error of 1e-8, which is a sanity gate.
- **V: implied-volatility scale correction.** The forecast scale is σ_t·m_t, with log m_{t,j} = θ0_j + θ1·u_{t,j}.
  - u_{t,j} = log VIX_{t−1} − log(√252·σ_{t,j}), demeaned by the stock's training mean.
  - u is the gap between market-wide implied volatility and the stock's own GJR forecast. θ1 > 0 means that when implied volatility is high relative to the GJR forecast, the stock's realised scale exceeds the GJR forecast.
  - ν_j is fixed per stock.
- **S: SKEW-driven tail shape.** η_{t,j} = η_j + κ·s_{t−1}, where s is SKEW standardised by its training-window mean and sd. κ < 0 means a higher SKEW predicts fatter tails.
- **VS:** both of the above.
- **SX (descriptive):** as S, with standardised log VVIX in place of SKEW, for test years 2011–2026.

**Pooling.** The slopes θ1 and κ are pooled across the stocks in each origin year. The levels θ0_j and η_j are per stock. Per-stock dynamics lost in v3 (G = +0.00290) and pooled dynamics did better in v3.1, so the slopes are pooled.

**Estimation.**
- The pooled slopes are fitted by Brent for V and S (θ1 ∈ [−1.5, 1.5], κ ∈ [−3, 3]) and by Nelder–Mead for VS (maxit 60), starting from the V and S optima.
- The per-stock levels are fitted by vectorised golden section (θ0 ∈ [−1, 1], η ∈ [−8, 8]), with three coordinate rounds for models with a scale term.
- Nesting guard: if the fit with the pooled slopes at zero has a training loss no higher than the optimum, the slopes are set to zero.

**Reference:** the untuned GAS model M3_L from v8 stage D, matched on stock-days, is included for comparison only.

## Evaluation

The scores are the log score, FZ0 at 97.5% and 99%, and the breach rates at 97.5% and 99%. All are computed by `evaluate()` in `R/shape.R` on the matched stock-days of every model.

**Inference** is the same as in v8 and PZC:
- union-calendar date means;
- a 20-session circular block bootstrap with 2,000 replications and seed 20261201;
- Politis–White block-length sensitivity;
- stock-weighted averaging. There is a single market, so there is no market weighting.

Log-score contrasts are A − B, where positive means A is better. FZ0 contrasts are A − B, where negative means A is better.

## Hypotheses (written before scoring)

The primary sample is all US test years from 1995 to 2026. A hypothesis is **supported** if the 95% bootstrap interval excludes 0 in the stated direction.

- **C1 (scale, density).** V − B0 log score > 0.
- **C2 (scale, tail).** V − B0 99% FZ0 < 0.
- **C3 (option-implied shape, tail).** S does not improve 99% FZ0 over B0. This is falsified if the interval for S − B0 at 99% lies wholly below 0.
- **C4 (shape after scale).** VS does not improve 99% FZ0 over V. This is falsified if the interval for VS − V at 99% lies wholly below 0.

**Expectation behind C3 and C4.** In every equity study so far, a time-varying ν helped the density and not the 99% tail, and most of the apparent shape signal was scale misspecification (v3.1 and v4 absorption, and the Phase 1 pilot O3). If option-implied information carries a genuine tail signal that the return filters miss, C3 or C4 will be falsified. That would be the first evidence for exploitable shape predictability in this project.

## Descriptive (no hypotheses)

- Every contrast at 97.5% FZ0.
- Splits: 1995–2012 and 2013–2026; crisis years (2008–09 and 2020) excluded.
- SX against B0 and against S, for 2011–2026.
- S against M3_L: exogenous shape against the filter's own shape.
- θ1 and κ by year, and breach rates.

## Execution

- At most 4 workers at BelowNormal priority. They run alongside the Part 3 Phase 1 run, which also uses 4, and the two must not exceed 8 together.
- A training-only timing check on US 2013 is allowed before the run. It fits the models but computes no test-period forecast or score.
- Only aggregate tables are committed.
- `tests/test_oi.R` must pass before the run. It covers:
  - lag alignment;
  - golden section;
  - reproduction of the ML ν;
  - recovery of known slopes;
  - nesting;
  - realised-return invariance of the scoring.

## Implementation notes (recorded before any panel was scored)

- Golden section runs 30 iterations per coordinate. With a constant shape the per-stock log-likelihood evaluates lgamma once per column, and an exact test shows this matches the matrix path. During the scale search the shape's lgamma terms are computed once.
- Training-only timing check, US 2013 (408 stocks), no test-period forecast: 526 s for all four fits.
  - V: θ1 = +0.467; training loss per stock 1.3821 against 1.3898 for B0.
  - S: κ = −0.161; loss 1.3895.
  - VS: θ1 = +0.464, κ = −0.127; loss 1.3819.
  - SX: κ = +0.130; loss 1.3896.
- `tests/test_oi.R` passes.
