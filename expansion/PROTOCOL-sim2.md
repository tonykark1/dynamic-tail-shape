# Simulation v2: size, power and the reverse-misspecification check

Fixed 2026-12-02, before any replication was run. Like the first simulation (`PROTOCOL-sim.md`), this is a known-truth study, not a data test.

## Why

The first simulation showed two things, under a Beta-t-EGARCH truth:
- two-stage GAS on GJR residuals finds tail dynamics that do not exist;
- the joint model does not.

In that design, however, the joint model was the correctly specified one. A referee can fairly ask whether joint estimation "absorbs" the shape gain only because it matched the data-generating process (DGP). This study reverses the roles. It adds a GJR truth in which the **two-stage** model is correctly specified and the joint model is not. It also maps size and power across shape-dynamics strengths and training lengths, with fifteen times as many replications per cell.

## Design

Each replication simulates 30 stocks with 250 test sessions, after a 250-session burn-in that is discarded. Stock parameters are drawn independently per stock:
- μ = 0.04;
- unconditional scale σ ~ U(1.1, 2.4);
- ν̄ ~ U(4, 9);
- symmetric innovations.

**Family E: Beta-t-EGARCH truth.** This is `joint_sim`, as in simulation v1: φ ~ U(0.96, 0.99), κ ~ U(0.03, 0.06), κ* ~ U(0.01, 0.04), and log scale log σ. Shape follows the joint score with a shared (A, 0.95), where A ∈ {0, 0.1, 0.25, 0.5}. The joint models are correctly specified; GJR is not.

**Family G: GJR-GARCH truth with a two-stage GAS shape.**
- Variance: h_t = ω + (α + γ·1[e_{t−1} < 0]) e²_{t−1} + β h_{t−1}, with α ~ U(0.02, 0.06) and γ ~ U(0.05, 0.15). Persistence α + γ/2 + β ~ U(0.95, 0.99) fixes β, and ω = σ²(1 − persistence).
- Innovations: z_t is unit-variance Student-t with ν_t = shape(η_t).
- Shape: η_{t+1} = (1 − b)η̄ + bη_t + a·score(z_t, η_t). This uses the same `score()` and link as the empirical M3, with a shared (a, 0.95) where a ∈ {0, 0.25, 0.5, 1.0}.
- The two-stage models (M1 and M3) are correctly specified up to estimation; the joint models are not. The a grid is on the two-stage score scale and is not comparable with the A grid of family E.

**Training length.** All eight cells use 1,000 training sessions. In addition, the null cells (E A = 0, G a = 0) and the mid-strength cells (E A = 0.25, G a = 0.5) are repeated with 2,500 training sessions. That makes 12 cells.

**Replications.** There are 300 per cell, or 3,600 tasks. Seeds are 400000 + 1000·cell + rep. These are disjoint from simulation v1, which used seeds 9100–10120.

**Fitted models.** These are exactly as in simulation v1 (`sim_mechanism.R`):
- M1 and M3 on GJR standardized residuals, with GJR fitted per stock and frozen through the test window, and GAS (a, b) pooled;
- J1 per stock, and J3P with pooled (A, B) on each stock's J1 parameters;
- the true predictive density as an oracle.

**Scores.** Test-period log score, and FZ0 at 99% and 97.5%. These are averaged over stocks and days within a replication; contrasts are then averaged over replications, with 95% t-intervals across replications.

**Detection rate.** This is the share of replications whose pooled likelihood ratio against (0, 0) exceeds 5.99 (χ²₂ at 95%), separately for the two-stage GAS fit and the joint pooled fit. The ratio is on a boundary, so this is a descriptive rule, not a calibrated test.

## Hypotheses (training length 1,000)

| | Cell | Statement |
|---|---|---|
| R1 | E, A = 0 | M3 − M1 > 0 in log score (replicates S1 with new seeds) |
| R2 | E, A = 0 | M3 − M1 > 0 in 99% FZ0 (two-stage GAS worsens the tail under scale misspecification) |
| R3 | G, a = 0 | M3 − M1 log-score interval contains 0: GAS creates no spurious gain when the scale is right |
| R4 | G, a = 0 | M3 − M1 99% FZ0 interval contains 0: the tail penalty needs scale misspecification |
| R5 | E, A ≥ 0.1 | J3P − J1 > 0 in log score for every A ≥ 0.1, and increasing in A |
| R6 | G, a ≥ 0.25 | M3 − M1 > 0 in log score for every a ≥ 0.25, and increasing in a |

**The reverse check (key reading, no direction predicted).** Under G with a = 0, J3P − J1 is the effect of interest.
- If its log-score interval lies above 0, the joint model also manufactures shape dynamics when its own scale is misspecified. Section 10's attribution would then rest on Beta-t-EGARCH being closer to the truth than GJR, and the paper must say so.
- If the interval contains 0 or lies below 0, joint estimation is not merely benefiting from matching the DGP.

Either result is reported in the paper.

**Training length 2,500.** This is descriptive. Misspecification bias should not shrink with more data, so we expect E, A = 0 to keep M3 − M1 > 0. Power should rise.

## Execution

- 3,600 tasks (about 10.5 hours at the smoke-test timings), at most 4 BelowNormal workers, outputs in `expansion/sim2-v1/`.
- Cells are interleaved by replication, so every cell advances evenly. No new task starts after 11.5 hours from launch.
- The report uses every completed replication. A cell with fewer than 100 replications is flagged as incomplete, and its hypotheses are reported as "not assessable".
- The MVSK rerun processes are not touched.

## Deviations

These are recorded with the date and reason.

- **2026-12-02, pipeline test (before the full run).** Three tasks were run at idle priority to time the code, briefly alongside nothing else of this project: E A = 0 (n = 1,000), G a = 0.5 (n = 1,000) and E A = 0 (n = 2,500), with replication indices 997–999, which are outside 1–300. They took 32, 31 and 64 s, and all 30 stocks were usable. The printed fitted coefficients and likelihood ratios were seen; the scores were not. The replication count was then set to 300 per cell to fill the 12-hour budget. The design was not changed.
- **2026-12-02, run abandoned at the user's request.** The run was stopped about 35 minutes after launch, when the user chose to spend the compute on real data instead. By then 404 of 3,600 tasks had finished. They were not analysed: no report was produced and no scores were inspected. The partial outputs remain on disk in `expansion/sim2-v1/` and are not tracked in git. This protocol records a design that was not carried out.
