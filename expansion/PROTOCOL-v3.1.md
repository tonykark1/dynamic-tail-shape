# Expansion v3.1: pooled joint scale–shape model (retrospective follow-up)

Frozen 2026-12-01, before any v3.1 score was computed. This protocol extends `PROTOCOL-v3.md` and reuses its universe, screen, test years, training windows, stage-B and stage-J outputs, bootstrap and execution limits.

## Status: retrospective

Every test year from 1995 to 2026 was already inspected through the v3 results. Those results included J3, J1, M3 and M1 scores and an exploratory breakdown of J3 − J1 by fitted score loading A. This follow-up is therefore **not** a fresh confirmatory test. It answers one question that v3 left open, and its rules are fixed here before its own scores exist.

## Question

v3 found that the dynamic-shape gain disappears under joint estimation: J3 − J1 < 0 in log score, and K1 attenuation D > 0. But J3 differs from the two-stage GAS model M3 in two ways:
1. it filters scale jointly with shape;
2. it fits the GAS coefficients (A, B) separately for each stock, whereas M3 pools them across that year's stocks (`fitgas`, `R/shape.R`).

Which of the two explains the result?

## Models (per test year, training window only, frozen through the year)

- **J3P (pooled shape, joint filter).** Each stock keeps its stage-J J1 parameters (μ, ω, φ, κ, κ*, η̄), read from the stage-J telemetry without refitting. One (A, B) is chosen per year to maximize the mean training log-likelihood across all eligible stocks, computed with the joint filter. This mirrors `fitgas`:
  - bounds A ∈ [0, 5], B ∈ [0, 0.98];
  - starts (0.25, 0.4) and (0.7, 0.85);
  - L-BFGS-B;
  - (0, 0) is used if it is at least as good.

  J3P is the joint-filter analogue of M3, which holds each stock's base shape fixed and pools (A, B).
- **J3PR (pooled shape, scale re-estimated).** (A, B) is fixed at the J3P value, and each stock's six scale and level parameters are refitted by maximum likelihood, starting from J1 and from J1 with φ = 0.9. If the refit's likelihood is below J1's, J1 is used instead and the fallback is logged.
- **Sanity gate.** For every stock, the J1 negative log-likelihood recomputed from the telemetry parameters must match the stored value to within 1e-8 relative. Otherwise the stage stops.

## Estimands

The setup matches v3: GJR set, matched stock-days, date-level cross-sectional means, and a 20-session circular block bootstrap with 2,000 replications and seed 20261201. Each estimand is reported for log score, 97.5% FZ0 and 99% FZ0. 1995–2012 is primary and all years is secondary.

- **P1:** J3P − J1 (the pooled dynamic-shape gain under joint filtering).
- **Joint-filter effect:** F = (M3 − M1) − (J3P − J1).
- **Per-stock-fitting effect:** G = (J3P − J1) − (J3 − J1). F + G = D, the v3 K1 attenuation.
- Also reported: J3PR − J1, J3PR − J3P, and a Model Confidence Set (90%) over M1, M2, M3, M6, J1, J3, J3P and J3PR. M6 is left out of the log-score MCS.

## Interpretation rules (log score, pre-2013)

- **Mechanism stands.** F's interval lies above 0, and P1's interval does not lie above 0. Even with pooled coefficients, joint filtering absorbs the shape gain and leaves no forecastable shape dynamics.
- **Mainly over-fitting.** P1's interval lies above 0, and F's interval does not lie above 0. The v3 attenuation then came mainly from per-stock fitting of (A, B). Paper section 10 is revised to say so, and the mechanism claim is weakened.
- **Both.** F's interval and P1's interval both lie above 0. Joint filtering absorbs part of the gain, a pooled dynamic shape still adds some, and per-stock fitting explains the rest.
- **Mixed.** Every other case. The paper reports F and G with their intervals and no verdict.
- The 99% FZ0 results and the MCS are descriptive.

## Execution

- Stage Q runs one task per year and writes `stageJP/pooled-YEAR.rds`. Stage R writes the report to `v3/pooled/`.
- Limits are the same as v3: at most 4 BelowNormal workers, checkpoints, resume, STATUS-v3.json, local commits only.
- A 7-stock 2008 smoke run is used as a pipeline test before the full run. Its numbers are recorded below if they are seen.

## Deviations

These are recorded with the date and reason.

- **2026-12-01, pipeline test.** Stage Q and the report were run on the 7-stock 2008 scratch slice to check the code. Only the exit status, the output file list, the row counts (1,771 per model) and the timing (3 s) were inspected. No v3.1 score was looked at. Test-suite change before the run: the constant-ν pooled check now uses a likelihood-ratio criterion (gain over (0, 0) below the 1% χ²₂ critical value) instead of a fixed A threshold. On simulated constant-ν data the fitted A was 0.158 with B at its 0.98 bound, an insignificant drift (LR 1.51).
