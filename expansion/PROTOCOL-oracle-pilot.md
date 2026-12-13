# Part 3, Phase 1 pilot: oracle loss decomposition under known observation-driven DGPs

Frozen on 2026-12-09, before any simulation was run. User direction (2026-12-07/08/09): Part 3 needs known-truth simulation. That reverses the 2026-12-02 "real data only" decision for Part 3. The user said "run stuff from the plan". This is the **pilot** of AGENTS.md tasks B1–B3/C1, restricted to observation-driven DGPs, where the history-information oracle is exact. Latent-state DGPs come later.

## Status

This is a pilot. It checks that the oracle and decomposition machinery works and gives first effect sizes. Monte Carlo error is reported for every cell, and nothing here is confirmatory. A confirmatory grid (200+ replications) needs its own protocol after the pilot has been reviewed.

## DGP (per asset; assets are independent)

- **Returns:** y_t = μ + σ_t z_t, with z_t a unit-variance Student-t with ν_t degrees of freedom.
- **Volatility:** GJR(1,1) with μ = 0.05, ω = 0.02, α = 0.03, γ = 0.09, β = 0.90. Returns are in percent, matching typical fitted equity values.
- **Shape:** the R/shape.R GAS recursion, η_{t+1} = (1 − B)η̄ + Bη_t + A·s_t, with ν = 2.1 + 57.9·logistic(η), η̄ = eta(6) and B = 0.97.
- **Signal A:** A ∈ {0, 0.1, 0.3, 0.7}. A = 0 is constant ν = 6, so any apparent tail dynamics are spurious.
- **Window:** a burn-in of 500 days, then T training days, then 250 test days.

## Grid (pilot)

- A ∈ {0, 0.1, 0.3, 0.7}
- T ∈ {500, 1000, 2500}
- N ∈ {1, 10, 50} assets
- 20 replications per cell

That is 720 tasks. Seeds are 20261209 + 100000·iA + 10000·iT + 1000·iN + rep.

## Forecasts on the 250 test days (all observation-driven; parameters frozen at the end of training)

| Code | Volatility | Shape |
|---|---|---|
| O | true σ_t, μ | true ν_t (history oracle, exact because the DGP is observation-driven) |
| Fstar | true σ_t | population ML constant ν*(A), from one 200,000-day path per A (seed 20261209) |
| FT | true σ_t | ML constant ν per asset on training z (`constant()`) |
| DT | true σ_t | pooled GAS (`fitgas`) on training z, base from FT |
| FG, DG | GJR-t refitted on training (same rugarch spec and admissibility as `expansion/worker.R` `gjr()`), filtered through the test days with frozen parameters | as FT, DT |
| FE, DE | EWMA (λ = 0.94; mean = training mean); the volatility model is misspecified | as FT, DT |

An asset whose GJR fit is not admissible falls back to EWMA for FG and DG. Fallbacks are counted.

## Losses and decomposition

Scores are 99% FZ0, 97.5% FZ0, log score and 99% breach rate, using `evaluate()` in R/shape.R on raw returns. For each cell the report gives the mean over reps and assets, with a Monte Carlo standard error equal to the sd of replicate means divided by √reps.

**Signed contrasts** (positive means worse than the reference):

| Contrast | Meaning |
|---|---|
| Fstar − O | Available gain over fixed |
| FT − Fstar | Fixed estimation cost |
| DT − O | Dynamic estimation cost (true volatility) |
| DT − FT | Practical decision with true volatility |
| DG − FG | Practical decision with estimated GJR volatility |
| DE − FE | Practical decision with misspecified EWMA volatility |
| (DG − FG) − (DT − FT) | Volatility-estimation interaction |
| (DE − FE) − (DT − FT) | Volatility-misspecification interaction |

These are reported as signed contrasts, not as forced percentage shares.

## Expectations written before running (pilot, not confirmatory)

- **O1.** At A = 0, DT − FT ≥ 0 at every T and N: spurious dynamics cost something. The cost shrinks as N·T grows.
- **O2.** At A = 0.7 with N = 50 and T = 2500, DT − FT < 0 at 99% FZ0: genuine dynamics can be exploited with enough data.
- **O3.** (DE − FE) − (DT − FT) is ≤ 0 in log score at A = 0. Misspecified volatility creates apparent tail dynamics that help the density, matching the earlier mechanism simulation.

## Execution

- At most 4 BelowNormal workers, started after the PZC run finishes.
- MVSK, DWT and GPU are not touched.
- Output goes to `expansion/oracle-pilot-v1/`. Only aggregate tables are committed.

## Smoke test (before the pilot run; scratch output, not part of the results)

- The population ν* values for A = 0, 0.1, 0.3 and 0.7 are 6.17, 6.12, 5.99 and 5.85. The A = 0 value sits slightly above the true 6, which is consistent with finite-sample ML on a single 200,000-day path.
- One task (A = 0.7, T = 500, N = 10) took 7.9 s. Its 99% FZ0 values were O 0.8171, Fstar 0.8205 and DT 0.8266. The GAS fit recovered B ≈ 0.97, while Â = 0.41 against a true 0.7.

## Outcome (recorded 2026-12-10, after the run; results 1d9a798)

720 tasks; 66 GJR fits fell back to EWMA. Monte Carlo SEs over 20 replications; pilot, not confirmatory.
- **O1 met.** At A = 0, DT − FT at 99% FZ0 is never significantly below 0 (largest +0.0032, SE 0.0048, at T = 500, N = 1) and is ≈ 0 for N ≥ 10. With true volatility the dynamic filter mostly switches itself off (Â = 0 in 55–65% of replications for N ≥ 10).
- **O2 met.** At A = 0.7, N = 50, T = 2500: DT − FT = −0.0025 (0.0005) at 99%; DG − FG = −0.0027 (0.0005) with GJR-estimated volatility. With strong genuine dynamics and enough data, estimation captures roughly the oracle gain (Fstar − O = +0.0022). At A = 0.3 the 99% gain is indistinguishable from 0 in every cell.
- **O3 met.** At A = 0 with N ≥ 10, (DE − FE) − (DT − FT) in log score is −0.0003 to −0.0004 (all *), while at 99% FZ0 it is +0.0012 to +0.0030 (all *). Under EWMA volatility the pooled filter finds spurious dynamics (Â ≈ 0.38–0.51, B̂ ≈ 0.89–0.95; Â = 0 in 0–15% of replications at N ≥ 10). With constant true ν this reproduces the empirical pattern: the density gets better and the 99% tail gets worse.
