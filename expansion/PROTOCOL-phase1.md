# Part 3, Phase 1: when is tail predictability exploitable? Oracle decomposition and phase diagram

Frozen on 2026-12-11, before the full run. Only smoke runs had been made, into a scratch directory (listed under "Smoke test"). User go-ahead on 2026-12-10: "Yes, run Phase 1", after the pilot (PROTOCOL-oracle-pilot.md) met O1–O3. AGENTS.md ("Part 3 redesign" and "execution plan") sets the scope: separate **predictability** (does the true process have it?) from **recoverability** (can an estimator extract it?), and locate where the oracle gain is lost.

## Status

This is a known-truth simulation. Results are Monte Carlo estimates with Monte Carlo standard errors (MCSE). They are not sampling uncertainty about markets. The expectations below are descriptive predictions written before running, and they are not confirmatory tests of real-data claims.

## DGPs (assets independent; returns in percent)

All DGPs share the pilot's volatility: y_t = μ + σ_t z_t, with GJR(1,1) parameters μ 0.05, ω 0.02, α 0.03, γ 0.09, β 0.90. z_t is a unit-variance Student-t with ν_t = 2.1 + 57.9·logistic(η_t), as in R/shape.R. η̄ = eta(6).

| iD | Family | Tail process | Parameters |
|---|---|---|---|
| 1 | C | constant ν = 6 | none |
| 2–3 | G | observation-driven GAS (pilot DGP), B = 0.97 | A ∈ {0.3, 0.7} |
| 4–15 | L | **latent AR(1)**: η_t = η̄ + φ(η_{t−1} − η̄) + σ_η ε_t, ε_t ~ N(0, 1) independent of z | φ ∈ {0.9, 0.97, 0.99, 0.998} × signal sd(η) = s ∈ {0.25, 0.5, 1}; σ_η = s·√(1 − φ²) |
| 16–18 | R | **two-state Markov regime**: ν ∈ {4, 12}, symmetric | stay probability p ∈ {0.98, 0.995, 0.999} (mean durations 50, 200, 1,000 days) |

Asymmetric tails are not in Phase 1. Every forecaster here is symmetric, so asymmetry needs its own design with skewed forecasters (deferred to Phase 2).

**Window.** 500 burn-in days, then T training days, then 250 test days. Parameters are frozen at the end of training. All filters start at the first training day; the oracles run from day 1.

## Forecasts on the 250 test days

| Code | Volatility | Shape | Role |
|---|---|---|---|
| Ostate | true σ_t, μ | knows the latent state on day t − 1: Gauss–Hermite mixture (20 nodes) over η_t for L; regime-transition mixture for R | state oracle: an upper bound, includes information no estimator can have |
| Ohist | true σ_t, μ | exact predictive given past returns and true parameters: grid (point-mass) filter, 201 nodes over η̄ ± 6s, compressed to 50 bins for scoring, for L; Hamilton filter for R | history oracle: the best any forecaster could do |
| Fstar | true σ_t | population ML constant ν* (4 × 50,000-day path per DGP, true σ) | best fixed forecast |
| Dstar | true σ_t | two-stage pooled GAS at population (A*, B*), B ≤ 0.98, base eta(ν*) | best-in-class GAS as used empirically |
| Xstar | true σ_t | as Dstar with B ≤ 0.999 | does the empirical B cap matter? |
| FT, DT, XT | true σ_t | fixed ν per asset (`constant()`); pooled GAS (B ≤ 0.98, R/shape.R `fitgas` starts and fallback); pooled GAS (B ≤ 0.999) | estimated, volatility known |
| RT | true σ_t | rolling 250-day ML ν per asset, refitted every 21 test days | rolling challenger |
| FE, DE | EWMA λ = 0.94, training mean (misspecified) | as FT, DT | volatility misspecified |
| FG, DG, XG | GJR-t refitted on training (rugarch spec and admissibility of expansion/worker.R; EWMA fallback, counted) | as FT, DT, XT | stage B only |

For C and G, Ostate = Ohist = the true ν_t, which is exact because those DGPs are observation-driven.

EVT and LSTM challengers are not in Phase 1. The execution plan puts filtered POT/GPD EVT next as its own benchmark and keeps the LSTM minimal.

## Grid

- **Stage A** (true and EWMA volatility): all 18 DGPs × T ∈ {250, 500, 1000, 2500, 5000} × N ∈ {10, 50} assets = 180 cells, with **100** replications per cell, in jobs of 10. Jobs are ordered by replication block, so every cell reaches 50 replications before any reaches 60.
- **Stage B** (GJR-estimated volatility; N = 50; T ∈ {1000, 2500}): DGPs 1, 3, 9, 12, 15 and 17, with **30** replications, in jobs of 5. Stage B checks that the stage A conclusions survive realistic volatility estimation. The pilot found (DG − FG) − (DT − FT) ≈ 0, which is why GJR is not run on the full grid.
- N = 1 is dropped. In the pilot it was dominated by noise, and every empirical panel pools at least 19 stocks.
- **Seeds.** Replication r of cell (iD, iT, iN) uses 20261211 + 10^7·[stage B] + 10^5·iD + 10^4·iT + 10^3·iN + r. Population paths use 20261211 + 1000·iD.

## Scores and decomposition

Scores are 99% FZ0, 97.5% FZ0, log score and 99% breach rate on raw returns. They are computed by `mix_score()`, which reproduces R/shape.R `evaluate()` for single-t forecasts (tests/test_phase1.R). Each cell reports the mean over replications of the asset-and-day mean, with MCSE = sd of the replicate means / √reps. Positive means worse; log score is sign-flipped so positive is also worse.

**Decomposition of the available gain**, per cell and loss:

    Fstar − Ohist  =  (Fstar − DT)  +  (DT − Dstar)  +  (Dstar − Ohist)
    available gain     captured        estimation loss  specification loss
    Ohist − Ostate  = information unavailable from returns (reported, not part of the identity)

A negative "captured" term means the estimated dynamic model is worse than the best fixed model. The same identity is reported with X in place of D. All terms are signed contrasts on the same replications. They are not forced into percentage shares.

**Practical contrasts:** DT − FT, XT − FT, RT − FT, DE − FE, the misspecification interaction (DE − FE) − (DT − FT), and in stage B DG − FG and (DG − FG) − (DT − FT).

**Phase diagram (predeclared classification).** For each DGP, T and N, at 99% FZ0 and separately in log score:
- **dynamic wins** if DT − FT < −2·MCSE;
- **fixed wins** if DT − FT > +2·MCSE;
- **comparable** otherwise.

The figure plots persistence (φ for L, p for R, plus C and G as reference rows) against T, with one panel per signal level and N. A second figure does the same for DE − FE. The ±2·MCSE band is a Monte Carlo resolution rule, not a significance test. Cells are also shown with their mean contrast, so that a "comparable" cell can be told apart from a negligible-but-resolved one.

## Expectations written before the full run (descriptive)

- **Q1 (no free lunch).** For C, DT − FT is never "dynamic wins" at 99% FZ0. For C with N ≥ 10, DE − FE > 0 at 99% FZ0 and < 0 in log score, replicating pilot O3.
- **Q2 (where it pays).** For L, "dynamic wins" at 99% FZ0 occurs only with φ ≥ 0.99 and s ≥ 0.5. With φ = 0.9 no cell shows a 99% gain at any T or N.
- **Q3 (specification loss).** For L and R, the two-stage GAS at population parameters (Dstar) captures less than half of the history oracle's 99% gain (Dstar − Ohist > 0.5·(Fstar − Ohist)) in most cells where that gain is resolved (> 2 MCSE).
- **Q4 (B cap).** For φ = 0.998, Xstar beats Dstar at 99% FZ0. For φ ≤ 0.97 the cap makes no resolved difference.
- **Q5 (unavailable information).** The gap Ohist − Ostate is larger than Fstar − Ohist when φ = 0.9, so most of the predictability of fast-moving tails cannot be recovered from returns at all.

## Execution

- Python driver `expansion/run_phase1.py`, using the v2 BelowNormal pool. **At most 4 workers, all BelowNormal.** MVSK (Rscript under Desktop\work\gemi), DWT and the GPU are not touched.
- Stages: P (population, 18 jobs), A (stage A), B (stage B), R (report). Each job is a block of replications for one cell, saved atomically, so the run is resumable.
- Output: `expansion/phase1-v1/`. Only aggregate tables, figures, the status file and the launch log are committed. Task files are reproducible from the seeds.
- Report: `expansion/report_phase1.R` writes `RESULTS-phase1.md`, `contrasts.csv`, `decomposition.csv`, `phase-diagram-*.png` and `ab-recovery.csv`.

## Smoke test and implementation notes (before the full run; scratch output, not part of the results)

- `tests/test_phase1.R` passes. It checks:
  - single-t `mix_score()` against `evaluate()` (FZ0 within 1e-5, log score within 1e-10);
  - the mixture VaR and ES against 2 million Monte Carlo draws;
  - the Gauss–Hermite moments;
  - grid-filter insensitivity, 201 vs 401 nodes at φ = 0.998, s = 0.25 (99% FZ0 differs by 3e-8, log score by 8e-9);
  - the information ordering Ostate > Ohist > fixed in log score, for L (φ = 0.99, s = 1) and R (p = 0.995);
  - C++ GAS against R `gas()` (within 1e-6).
- Speed:
  - The first version took 597 s for one replication at T = 5000, N = 50. The pooled GAS objective now runs in C++ (`expansion/gas_phase1.cpp`), with the e-only lgamma and digamma terms tabulated (step 2.5e-4) and interpolated.
  - Single-t forecasts are scored in closed form.
  - The oracle grid constants are precomputed.
  - The same replication now takes 41 s, with identical scores to 7 significant digits.
  - The planned B ≤ 0.999 fit under EWMA volatility (XE) was dropped to save time, because no expectation used it.
- Population fits (smoke):
  - C: ν* = 6.04, A* ≈ 0.
  - G (A = 0.7): ν* = 5.97, A* = 0.728, B* = 0.967, recovering the true values.
  - L (φ = 0.998, s = 0.25): ν* = 5.90. The B ≤ 0.98 fit stops at the cap (A* = 0.27), while B ≤ 0.999 gives B* = 0.998 (A* = 0.13).
- Smoke replication (L, φ = 0.998, s = 0.25, T = 5000, N = 50) at 99% FZ0: Ostate 1.0142, Ohist 1.0120, Fstar 1.0137, Dstar 1.0133, Xstar 1.0121, FT 1.0124, DT 1.0123, XT 1.0118.

## Outcome (run 2026-12-11 20:09 to 2026-12-12 10:07; results reviewed 2026-12-12)

Stage A: 180 cells and 18,000 replications. Stage B: 6 DGPs × 2 T × 30 replications. Monte Carlo SE throughout; a cell counts as a win when |mean| > 2 MCSE. Aggregates are in `expansion/phase1-v1/` (RESULTS-phase1.md, contrasts*.csv, decomposition.csv, ab-recovery.csv, population.csv and the phase-*.png diagrams).

- **Q1: met.** With constant ν and true volatility, DT − FT at 99% FZ0 is never a dynamic win (0 of 10 cells). Under EWMA volatility, DE − FE is worse at 99% FZ0 in 10 of 10 cells and at 97.5% in 10 of 10, and better in log score in 9 of 10. Spurious dynamics from volatility misspecification reproduce the empirical split between density and tail. Stage B with correctly specified GJR gives DG − FG ≈ 0 for C, so the split needs the misspecification.
- **Q2: not met as written.** For latent AR tails, the number of 99% dynamic-win cells (out of 10) is:

  | φ | s = 0.25 | s = 0.5 | s = 1 |
  |---|---:|---:|---:|
  | 0.9 | 0 | 1 | 7 |
  | 0.97 | 0 | 3 | 9 |
  | 0.99 | 0 | 8 | 10 |
  | 0.998 | 0 | 5 | 9 |

  **Signal strength (the stationary sd of the log-shape state), not persistence, is the main boundary.** Weak signals (s = 0.25) never pay at any persistence or sample size, while strong signals pay even at φ = 0.9. Persistence matters at moderate signal (s = 0.5), where wins appear only at φ ≥ 0.99 and grow with T.
- **Q3: not met.** Among cells where the available oracle gain (Fstar − Ohist) exceeds 2 MCSE, the population GAS (Dstar) captures a median share of 0.99 (G), 0.65 (L) and 0.69 (R) of the gain; it captures less than half in only 22 of 102 cells. Specification loss is small: the median Dstar − Ohist at N = 50 is about 0.0001–0.0002. **Estimation loss dominates at short samples**: the median DT − Dstar at N = 50 is 0.0043 at T = 250, 0.0021 at 500, 0.0010 at 1,000 and 0.00025 at 2,500–5,000.
- **Q4: met.** Raising the cap to B ≤ 0.999 (Xstar) beats Dstar at φ = 0.998 in 15 of 30 cells (mean −0.00062), and for regimes with p = 0.999 in 9 of 10 (−0.0020). At φ ≤ 0.97 it does not (0 of 30 at φ = 0.9; 4 of 30 at 0.97 with mean ≈ 0).
- **Q5: met.** At φ = 0.9, information not available from past returns (Ohist − Ostate) exceeds the available gain in 30 of 30 cells. For example, at s = 1 the mean unavailable gain is 0.0063 against 0.0017 available.

**Reading.** In this design, dynamic tails pay at 99% when the tail signal is strong. The binding cost is finite-sample estimation, not the GAS functional form, and the B ≤ 0.98 cap matters only for near-unit-root tails. Under misspecified (EWMA) volatility and constant tails, the filter manufactures dynamics that improve log score and hurt 99% FZ0. That is the pattern seen in the stock data. These are simulation results under Student-t DGPs with symmetric tails; they do not by themselves identify which regime real stocks are in.
