# Execution status

| Stage | Status |
|---|---|
| Prior evidence and market data audit | Complete. Verified every price for the selected ten assets against source archives, and independently reproduced the 6,000 Milestone 8 PITs and published marginal log-score differences. |
| Protocol, literature and benchmarks | Complete for the executed scope. The direct score-driven shape precedent is cited. Gaussian, fixed, rolling, GAS, neural, nonlinear and downside EVT comparisons were implemented. |
| Synthetic | Complete. Six mechanisms with four independent seeds each, four matched omitted-scale EWMA checks, and a separate GAS recovery experiment. Core and neural outputs saved for all 28 configuration/seed cases. |
| Real-data core | Complete. All 1,724 dates on ten assets under GJR, symmetric GARCH and EWMA. Added EGARCH, Gaussian-versus-t scale criterion, rolling windows and EVT diagnostics. |
| Numerical validation | Passed the score derivative, density, unit variance, analytic VaR/ES, causal perturbation and rolling-window tests. The independent forecast audit checked the full 1,627,500-row core dataset, matched scales, likelihoods, FZ0 and PITs. |
| Portfolio | Complete. All twenty predeclared dates have keyed checkpoints from both independent banks. Two earlier resumable passes hit 250-second subprocess limits after 11 dates. On November 29, 2026 the 11 checkpoints passed a key and payload check, and the remaining 9 dates were run with the unchanged `R/portfolio.R` called directly by Rscript, with no subprocess time limit. See PORTFOLIO_RESULTS.md and the portfolio section of RESULTS.md. |
| Reporting | Completed for saved results. Results, editable manuscript, source inventory, plots, forecast-level tables and LinkedIn copy are present. |

Initial fitted GJR and symmetric GARCH attempts failed because generic coefficient dispatch did not resolve the rugarch method. Both succeeded after explicitly using rugarch methods. Initial R torch attempts failed because of Windows path encoding and verification subprocess library discovery. Local read-only source copies and a configured library path resolved the issue. The model definition and test dates stayed fixed. The Gaussian-GJR factorial required a constrained conditional fit for KO after the standard solvers rejected the unconstrained solution.

Core realized-sample workers took 21.34 s for EWMA, 30.33 s for GJR and 28.08 s for symmetric GARCH, including score fits and reporting payload generation. The corresponding CPU neural jobs took 8.69 s, 13.31 s and 10.99 s. The EGARCH benchmark took 78.44 s. The full runtime and fit table is in results/timing-and-parameters.csv. Portfolio subprocesses were originally limited to 250 seconds. The completion run used five parallel single-thread batches with the launcher's environment variables. It took 80 s of wall time for 9 dates, about 35 s per date after startup. No additional full-universe run was launched.
