# Results

## Main comparison

The study evaluated 10 liquid equities over 1,724 retrospective sessions (January 2, 2020 through November 10, 2026), with 1,007 training and 754 validation sessions. It used the same estimated volatility path for each model compared within a column of volatility specifications. The analysis produced 1,627,500 stock-date forecast records including the replicated synthetic experiments and validation dates.

| Common volatility | GAS minus fixed mean log-density | 95% date-block interval | GAS minus fixed 99% FZ0 | 95% date-block interval |
|---|---:|---:|---:|---:|
| GJR-GARCH | +0.004839 | [+0.002992, +0.006927] | +0.022718 | [+0.009135, +0.037621] |
| Symmetric GARCH | +0.006037 | [+0.004065, +0.008225] | +0.032217 | [+0.018677, +0.046873] |
| EWMA | +0.002463 | [+0.000737, +0.004481] | +0.017095 | [+0.005537, +0.030856] |

Higher log density is better. Lower FZ0 is better. Each circular bootstrap samples 20-session blocks of date-level paired means across all ten stocks. Forty-session sensitivity is in the CSV. With GJR, GAS versus rolling 250-day shape was +0.000137 in log density with an interval of [-0.001950, +0.002491]. LSTM versus GAS was -0.005656 [-0.007759, -0.003688]. LSTM versus the simpler nonlinear feature model was -0.003516 [-0.004564, -0.002519]. Real LSTM validation selected its epoch cap of 18 in all three runs, so training convergence remains unresolved. These inferences are conditional on the retained cohort and design.

GJR GAS versus fixed had +0.003805 FZ0 at 97.5% [+0.000798, +0.007149]. The 99% stock-day breach count increased from 307 to 318, versus about 172 if coverage matched 1% across the panel. These are observed counts, with cross-sectional dependence. The downside EVT benchmark had 274 breaches. Its descriptive FZ0 differences versus fixed were -0.016945 at 97.5% and -0.014081 at 99%. The EVT interval and individual coverage results are in the tabular outputs. During the defined COVID shock period GAS improved log score by +0.022773 and worsened 99% FZ0 by +0.168972. Gains also appeared in the 2022 log score (+0.011558) alongside worse 99% FZ0 (+0.034897). Crisis estimates are descriptive.

## Identification

- The independently checked score had maximum finite-difference error 3.08e-9. On the correctly specified GAS path, conditional on the known long-run offset, the fitted update coefficients were 0.835 and 0.504 versus true 0.83 and 0.65. The predicted and true shape paths correlated 0.977 in the 600-date test. The parameter estimates and path tracking are separate results.
- With predictable energy-driven shape under oracle scale, both GAS and LSTM improved the log score on only one of four paths. Mean shape-tracking correlations were 0.019 and -0.005. On the separate rare-shift case, GAS improved log density in four of four paths but mean shape tracking remained 0.121. Constant-tail nulls showed no consistent gains.
- In the deliberate omitted-scale experiment, GAS improved density in four of four replications by a mean +0.003351 even though true shape was constant. With oracle scale that gain disappeared, and the mean was -0.000023. This is direct evidence that fitted tail dynamics can absorb scale error in this design.
- Alternating skewness with known scale produced no consistent gain for symmetric GAS or LSTM over fixed Student-t. This result covers the specified skew process only.
- An independent SciPy reconstruction validated the prior experiment's 6,000 PITs and its positive LSTM density result in one predictable-tail design. The new energy-driven DGP used a different signal and did not reproduce that gain consistently.

## Decisions

| Question | Classification and reason |
|---|---|
| Reliable estimation of dynamic degrees of freedom? | Inconclusive outside the recovery design. Shape tracking was weak across the broader simulations. |
| Can a predictable component be recovered? | Supported for the correctly specified GAS recursion with known offset. Inconclusive across general mechanisms. |
| Can scale misspecification produce apparent tail dynamics? | Supported in the controlled omitted-scale case. |
| Does GAS improve retrospective marginal density? | Supported versus fixed shape in this fixed cohort under three volatility specifications. |
| Does GAS beat ordinary rolling Student-t? | Inconclusive under GJR. |
| Does the tested LSTM beat GAS? | Contradicted for retrospective marginal density under GJR. |
| Do gains survive volatility changes? | Supported for GAS density versus fixed across the three matched filters. Full joint scale/shape estimation is untested. |
| Do gains persist during crises? | Inconclusive as a general claim. Crisis-period log-score gains coincided with larger tail-score losses. |
| Do dynamic shapes improve individual VaR/ES? | Contradicted for GAS versus fixed at 99% in the three retrospective comparisons. LSTM risk improvements remain inconclusive. |
| Do gains carry into portfolio VaR/ES? | Inconclusive. The 20-date pilot is descriptive, and its GAS-versus-fixed portfolio differences are within simulation error. See the portfolio section below. |
| Are gains economically material? | Inconclusive. The loss-focused comparisons and computational costs do not justify the added model on this evidence. |
| Is real-market shape predictability identified? | Inconclusive. The real comparison is retrospective and the omitted-scale experiment establishes a plausible rival mechanism. |

## Gaussian fitting criterion sensitivity

A secondary 2-by-3 factorial crossed GJR scale parameters fitted by Gaussian or Student-t likelihood with Gaussian, fixed-t and GAS-t forecast innovations. With Gaussian-fitted scales, GAS minus fixed was +0.004777 for mean log density and +0.021681 for 99% FZ0. With Student-t-fitted scales, the corresponding differences were +0.004839 and +0.022718. The Gaussian-likelihood KO fit needed a constrained conditional Gaussian solver after both rugarch solvers failed the admissibility rules. Its bounds enforce positive variance and persistence below one. See results/factorial-summary.csv for all six cells. The experiment does not estimate scale and dynamic shape simultaneously.

## Further robustness

A secondary Student-t EGARCH filter passed the one-step forecast and future-mutation checks on all ten assets. GAS minus fixed mean log density was +0.016195 [0.011276, 0.022001]. The 99% FZ0 difference was +0.016945 [0.008340, 0.027744]. Rolling Student-t showed a larger descriptive density gain (+0.020890). The interval uses the same 20-session resampling scale and an independent seed.

The GJR GAS density gain was +0.008463 on 783 higher-volatility dates and +0.001823 on 941 lower-volatility dates, with respective 99% FZ0 differences of +0.035842 and +0.011799. Removing the 18 largest absolute equal-weight log-return dates left +0.005128 for density and +0.015292 for 99% FZ0. This descriptive influence check retains the all-date result as the primary evidence.

## Portfolio precision pilot (20 predeclared dates)

Equal-weight portfolio of the ten stocks. All marginal models share one frozen Gaussian copula from validation. Draws are common across models, with two independent banks of 320,000 draws per date. All 480 individual VaR/ES simulation-precision records passed their gates. Five of the 20 paired mean-FZ0 checks missed the predeclared 0.005 standard error: Gaussian and rolling-t at 99% in both banks, and GAS at 99% in bank 2. As the protocol requires, the draw cap was not raised after the fact.

GAS minus fixed Student-t portfolio FZ0 was −0.00537 (MC SE 0.00394) and −0.00044 (0.00631) at 99% in banks 1 and 2. At 97.5% it was −0.00037 (0.00152) and −0.00094 (0.00169). Both banks lean slightly toward GAS, but each difference is within about 1.4 simulation standard errors of zero. On the first 11 dates the 99% difference had been −0.0053 with an MC SE of about 0.0003. The nine added dates included November 26, 2021, a 99% VaR breach day with a −2.49% portfolio return. On that day the bank-level GAS differences were −0.016 and +0.088, with MC SEs of 0.079 and 0.126. That single date accounts for almost all of the 99% simulation error and of the gap between the two banks. Both Gaussian (+0.39) and rolling-t (+0.15 to +0.17) were clearly worse than fixed t at 99%. The LSTM was lower than fixed t at 99% (−0.017, MC SE about 0.004) and higher at 97.5%. Twenty dates support no portfolio ranking, and date-sampling uncertainty is not estimated here. Monte Carlo error is reported separately.
