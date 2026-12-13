# Part 3 benchmark: semiparametric dynamic VaR/ES (Patton, Ziegel and Chen 2019)

Frozen on 2026-12-09, before any PZC forecast was computed. User direction (2026-12-08/09): run the corrected Part 3 plan in AGENTS.md. Its highest-value new comparator is a direct semiparametric VaR/ES model.

## Status: retrospective, multiple looks

Every panel-year has already been scored in v2–v8. These results are not confirmatory. They answer the reviewer question: *do the parametric Student-t models (fixed, GAS, tuned) lose to a model that forecasts VaR and ES directly, with no distributional assumption?*

## Models

Each model is fitted **per stock, separately for each α ∈ {0.01, 0.025}**, by minimising mean in-sample FZ0 over the 1,000-session training window. The fitted parameters are then frozen through the test year, with the same windows, screen and test days as v8.

**FHS: filtered historical simulation on the GJR scale.**

VaR_t = μ + a·σ_t and ES_t = μ + b·σ_t, where μ and σ_t come from the existing GJR stage A2 bundle. Here a is the empirical α-quantile of the training z, and b is the mean of training z at or below a. These are the FZ0-optimal constants, because FZ0 is zero-degree homogeneous. FHS uses no parametric tail.

**PZC-1F: the one-factor GAS model of PZC (2019).**

- κ_t = β κ_{t−1} + γ · H_{t−1} / ES_{t−1}, with H_{t−1} = (1/α)·1{y_{t−1} ≤ VaR_{t−1}}·y_{t−1} − ES_{t−1}.
- VaR_t = a·exp(κ_t) and ES_t = b·exp(κ_t), with b < a < 0, and κ_0 = 0.
- It uses raw returns y, not the GJR inputs.

**PZC-H: the hybrid GAS/GARCH model of PZC (2019).**

As PZC-1F, plus δ·log|y_{t−1}| in the κ recursion. The intercept is absorbed by a and b.

## Parameterisation and estimation

- Parameters:
  - β ∈ [0, 0.999];
  - γ ∈ [0, 0.5];
  - δ ∈ [−1, 1];
  - a = −exp(θ_a) and b = a − exp(θ_b).
- Starts form a grid: β ∈ {0.9, 0.97, 0.995}, γ ∈ {0.001, 0.005, 0.02} and, for PZC-H, δ ∈ {0, 0.05}. The (a, b) start is the empirical α-quantile and tail mean of the training y.
- Bounded Nelder–Mead (maxit 2,000) runs from the 3 best grid points. The lowest loss wins.
- The recursion is in C++ (Rcpp).
- If every start gives a non-finite loss, the stock-year falls back to FHS, and the fallback is logged and counted.

## Evaluation

The scores are FZ0 at 97.5% and 99% (raw returns, the same formula as `evaluate()` in R/shape.R) and the breach rate. They are computed on stock-days matched to the v8 stage D rows. The comparison models are:
- M1_L (ML fixed-t);
- M3_L (untuned GAS);
- M1S_f99 / M1S_f975 (tuned fixed);
- M3S_f99 / M3S_f975 (tuned dynamic).

**Inference.**
- Date-level means over the union calendar, with a 20-session circular block bootstrap (2,000 replications, seed 20261201).
- Each contrast is reported both stock-weighted and market-weighted, following the A4 finding that weighting matters.
- Groups: all 15 Part 2 equity panels, each region, the full equity set once kr and br are available, and ETF/crypto separately.

## Expectations written before scoring (not confirmatory)

- **P1.** FHS beats M1_L at 99% FZ0 (stock-weighted), because the GJR residuals are left-skewed and the symmetric t under-covers the loss tail.
- **P2.** Neither PZC-1F nor PZC-H beats the best tuned Student-t model (M1S_f99) at 99% FZ0. Their four or five per-stock parameters, fitted on about 10 exceedances a year, are noisy.
- **P3.** The ranking at 97.5% is closer than at 99%.

## Execution

- At most 4 workers, at BelowNormal priority, started after the v8 resume finishes.
- MVSK, DWT and GPU are not touched.
- Only aggregate tables are committed.

## Implementation notes (recorded before any panel was scored)

- log|y| is floored at log(0.01). Returns are in percent, and about 1% are exactly 0.
- PZC-H also starts from the fitted PZC-1F optimum (δ = 0), so its in-sample loss is never above PZC-1F's.
- For each PZC-H grid start, (a, b) is re-centred at the implied mean log-scale if that lowers the start loss.
- `tests/test_pzc.R` passes. It checks:
  - the C++ loss and path against a plain-R recursion;
  - the raw FZ0 against the standardised FZ0 plus log σ;
  - that the FHS constants minimise FZ0;
  - that the fits are finite and ordered;
  - that PZC-H ≤ PZC-1F in-sample.
- Real-data check (US 2013, first 10 stocks): 1.3 s per stock for all fits; β mostly 0.92–0.99.

## Outcome (recorded 2026-12-10, after scoring; results 1d9a798)

18 panels; 62,128 stock-year-α fits per PZC model; 0 fallbacks to FHS. Part 2 equities (15 panels), stock-weighted, 99% FZ0:
- **P1 not met.** FHS − M1_L = +0.00750 [+0.00175, +0.01293]: filtered historical simulation is *worse* than ML fixed-t. US and Europe intervals include 0; Asia-Pacific, Greece and the v7 markets are worse; ETF/crypto is the only group where FHS wins (−0.01041*).
- **P2 met, by a wide margin.** PZC1F − M1S_f99 = +0.13635*, PZCH − M1S_f99 = +0.15147*. Every group and both weightings agree. US diagnostic: PZC-H is worse than FHS in 66% of 11,852 stock-years and in every test year; worst in 2008 (+0.97) and 2020 (+0.92); the 100 largest stock-days are 9% of the total, so a few blow-ups do not drive it. The single-factor recursion adapts too slowly to volatility shocks compared with a GJR scale.
- **P3 met.** At 97.5% FHS − M1_L is +0.00164 (interval includes 0) and the PZC gaps are about half the 99% gaps (PZCH − M1_L +0.05809*).
- Breach rates at 99%: Student-t models 1.14–1.18%, FHS 1.23%, PZC1F 1.31%, PZCH 1.33%.
