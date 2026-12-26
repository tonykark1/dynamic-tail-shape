# Markov-switching GARCH benchmark (protocol, 2026-12-26)

**Status.** Written and committed before any Markov-switching forecast was scored. Before this file was written, training likelihoods and run times of 12 US stocks for 2009 were looked at, and nothing else. All years and markets have been inspected in earlier studies, so the results are retrospective.

## Question

Ardia, Bluteau, Boudt and Catania (2018) report that two-regime GARCH models improve on single-regime models for the risk of single stocks. Regime switching is also a second way to let the predictive shape change from day to day, because the forecast is a mixture whose weights move. Do these models beat the fixed-shape GJR model on our stock-days, and does letting the degrees of freedom switch reproduce the pattern of the score-driven shape (better density, worse 99% tail)?

## Data

The 17 panels, origins, training windows of 1,000 sessions, stored means, screens and stock-days of PROTOCOL-range.md. No download.

## Models

Returns minus the stored mean, so that every model has the same mean. Maximum likelihood with the authors' R package `MSGARCH` 2.51, per stock, on the training window. Parameters are frozen for the test year while variances and regime probabilities are updated daily.

- **SR**: single-regime GJR with Student-t innovations, estimated by the package. A control for software and for joint estimation of the degrees of freedom.
- **MS**: two regimes, each with its own GJR variance, first-order Markov chain, Student-t innovations with common degrees of freedom.
- **MSN**: as MS, with degrees of freedom that differ between regimes.
- Stored benchmarks on the same days: **M1** (fixed shape), **M3** (GAS shape), **RX** (fixed shape, daily range in the variance).

Starting values. MS: the package default, and the SR estimate in both regimes with persistence probabilities 0.95. MSN: the package default, and the MS estimate. The solution with the highest likelihood is kept, which enforces the nesting SR <= MS <= MSN up to optimizer tolerance. The optimizer is the package's BFGS without the final Hessian. A start that fails is recorded. If all starts of a model fail for a stock-year, or the forecasts are not finite, that stock-year is left out of every model and listed. It is not replaced by another model.

Forecasts. The one-day density is the mixture of the two regime densities with the predicted regime probabilities. VaR is found by solving the mixture distribution function for its quantile and ES from the closed form of the partial mean.

## Hypotheses

Date-level means of paired differences on identical stock-days, pooled over 17 panels.

- **S1**: MS - M1 > 0 in log score.
- **S2**: MS - M1 < 0 in 99% FZ0.
- **S3**: MSN - MS > 0 in log score.
- **S4**: MSN - MS > 0 in 99% FZ0 (regime-dependent degrees of freedom cost at the 99% tail).

Secondary: SR - M1, MSN - M1, MS and MSN minus M3 and RX, 97.5% FZ0, each market, equal market weights, and without the crisis dates.

## Inference

As in PROTOCOL-range.md: circular block bootstrap, 20 sessions, 2,000 replications (20,000 for Bonferroni at 0.05/4), seed 20261201. A result is called robust only if the interval also excludes zero with equal market weights and without the crisis dates.

## Limits

Maximum likelihood only. Ardia et al. also use Bayesian estimation, which integrates over parameter uncertainty. Our window has 1,000 observations. Survivorship applies as elsewhere.

## Deviations and outcome

**Deviations.**

1. After the freeze the report script was tried on 34 smoke stock-years (us 2009, uk 2005, gr 2012) and a few score levels were printed. No setting was changed afterwards.
2. The starts do not fully enforce the nesting. MS ends more than 0.01 below SR in 226 of 29,744 fits, and MSN below MS in 1,009. The union, including MSN below SR, is 1,223. `report_ms_nested.R`, written after the results were known, uses the nested model's forecasts in those cases or leaves them out (`msgarch/nested-check.csv`). No fit was rerun.
3. 38 stock-years failed and are left out of every model (`msgarch/dropped.csv`).

**Outcome (420 panel-years, 7,403,817 stock-days).**

- **S1 supported and robust.** Log score +0.00189 [+0.00099, +0.00286], Bonferroni [+0.00071, +0.00303].
- **S2 not supported, the sign is reversed.** 99% FZ0 +0.00658 [+0.00109, +0.01279], worse than fixed shape. Not robust: +0.00115 [-0.00226, +0.00438] without crises, and the interval includes zero with market weights.
- **S3 not supported after Bonferroni.** +0.00022 [+0.00001, +0.00043], Bonferroni [-0.00006, +0.00049]. In the post hoc nested version it is +0.00044 [+0.00024, +0.00064].
- **S4 supported, not robust.** +0.00306 [+0.00050, +0.00670], Bonferroni [+0.00010, +0.00789]. The interval includes zero with market weights and without crises.
- Against GAS (M3), MS has a lower log score (-0.00191*) and no distinguishable difference at 99% (+0.00321, includes zero). Against RX it is worse on every measure.

**Checks.** A separate base R aggregation reproduces the point estimates. M3 - M1 equals the published +0.00381 and +0.00337.
