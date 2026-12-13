# Mechanism simulation: can volatility misspecification alone create tail dynamics?

Fixed 2026-12-01, before any replication was run. This is a simulation, not a data test. Its role is to check, under a known truth, the mechanism that sections 7.3 and 10 of the paper read from the data.

## Design

- **DGP.** Each replication draws 30 stocks from the joint Beta-t-EGARCH model with leverage (`joint_sim`). Stock parameters are drawn independently:
  - log scale: log U(1.1, 2.4);
  - φ ~ U(0.96, 0.99), κ ~ U(0.03, 0.06), κ* ~ U(0.01, 0.04);
  - ν̄ ~ U(4, 9);
  - μ = 0.04, symmetric innovations.

  These ranges bracket the stage-J estimates on the 483-stock panel. There are 1,000 training and 250 test sessions per stock.
- **Two DGPs, 20 replications each:**
  - `const`: true shape constant (A = B = 0);
  - `dyn`: true shape score-driven with a shared (A, B) = (0.5, 0.95).
- **Fitted models, as in the empirical study:**
  - M1 and M3 on GJR-GARCH standardized residuals. GJR is fitted per stock and filtered one step ahead with frozen parameters. M3's GAS coefficients are pooled across the 30 stocks.
  - J1 per stock, and J3P with pooled (A, B) on top of each stock's J1.
  - The true model as an oracle.

  GJR is misspecified for the Beta-t-EGARCH scale; the joint models are correctly specified.
- **Scores.** Test-period log score and 99% FZ0, averaged over stocks and days within a replication. Contrasts are averaged across replications, with t-intervals over the 20 independent replications.

## Expectations

| | DGP | Expectation |
|---|---|---|
| S1 | const | M3 − M1 > 0 in log score: two-stage GAS finds tail dynamics that do not exist |
| S2 | const | J3P − J1 is within ±0.0005 and its interval contains 0: the joint model finds none |
| S3 | dyn | J3P − J1 > 0: the joint model finds real shape dynamics |
| S4 | both | Joint-filter effect F = (M3 − M1) − (J3P − J1) is above 0 under const |

If S1–S3 hold, the simulation supports the reading that the two-stage density gain can arise from volatility misspecification, and that joint estimation separates spurious from real shape dynamics. If S1 fails, the GJR misspecification is too mild in this design to produce the effect, and that is reported.

## Execution

20 replications × 2 DGPs = 40 tasks, at most 4 BelowNormal workers, with outputs in `expansion/sim-mechanism-v1/`. The run starts only after the v4 cross-asset run has finished, so the worker limit holds.

## Deviations

These are recorded with the date and reason.

- **2026-12-01, pipeline test.** Before the full run, one `const` replication with seed index 99 (outside replications 1–20) was run at idle priority to test the code, briefly as a fifth process. It used 29 of 30 stocks, because one GJR fit was inadmissible, and took 29 s. Its fitted coefficients were seen: pooled two-stage GAS (a, b) = (0.28, 0.93), and pooled joint (A, B) = (0, 0). This matches the expected mechanism. Its scores were not inspected, and the design was not changed.
- **2026-12-01, coding bug found after the first full run; all replications rerun.** The first run reported two-stage GAS (M3) with a log-score loss of −0.024 against M1, even under the dynamic DGP. A maximum-likelihood fit cannot do worse than its nested constant model in-sample, yet M3 also lost in-sample, so the result was impossible. Diagnosis: `sim_mechanism.R` applied `shape()` to the output of `gas()`, which already returns ν. That double transform pushed every M3 forecast to ν ≈ 60. The empirical pipelines call `gas()` correctly and are not affected. The joint-model contrasts (J3P − J1, S2 and S3) did not use the faulty line. The fix removes the extra `shape()`, and all 40 replications are rerun with the same seeds. The first run's outputs are kept as `*-run1-bug.*` and `tasks-run1-bug/`. The design and expectations are unchanged.
