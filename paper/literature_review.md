# Literature and research gap

| Primary source | Setting, method and relevance |
|---|---|
| [Bollerslev (1987)](https://www.jstor.org/stable/1925546) | Conditional Student-t GARCH fitted by likelihood to speculative series. Establishes the heavy-tailed fixed-shape starting point. Evidence on fitted density does not establish that changing shape adds out-of-sample value. |
| [Hansen (1994)](https://users.ssc.wisc.edu/~behansen/papers/ier_94.pdf) | Observation-driven conditional densities, including skewed Student-t exchange-rate applications. Allows multiple density parameters to move. A symmetric tail model can otherwise pick up omitted asymmetry. |
| [Creal, Koopman & Lucas (2013)](https://doi.org/10.1002/jae.1279) | Derives likelihood-score updates for time-varying parameters and demonstrates several applications. A framework for M3, with scale and score transformations requiring explicit choices. |
| [Blazsek & Monteros (2017)](https://doi.org/10.1080/00036846.2017.1307935) | Direct precedent. Compares constant versus score-driven shape in a QAR/Beta-t-EGARCH setting for S&P 500 and 150 component stocks. This project asks whether marginal gains survive matched scale, rolling/feature benchmarks and portfolio scoring. Exact forecast split and empirical effects require full-text verification. |
| [Salinas et al. (2020)](https://doi.org/10.1016/j.ijforecast.2019.07.001) | Pooled recurrent probabilistic forecasting across related series, with likelihood training and held-out forecasting. Methodological precedent for pooling rather than evidence for equity tail predictability. |
| [McNeil & Frey (2000)](https://doi.org/10.1016/S0927-5398(00)00012-8) | Fits EVT to filtered residuals and backtests conditional risk on financial daily series. Relevant downside benchmark. Threshold sensitivity and joint dependence remain separate issues. |
| [Diebold, Gunther & Tay (1998)](https://www.nber.org/papers/t0215) | Probability integral transforms for forecast distribution diagnostics. Serial and cross-asset dependence matter when interpreting pooled PITs. |
| [Kupiec (1995)](https://fedinprint.org/item/fedgfe/34596/original) | Likelihood-ratio checks and power limits for very-low-probability VaR exceptions. Apply at the security level, and keep the achieved counts visible. |
| [Christoffersen (1998)](https://users.ssc.wisc.edu/~behansen/718/Christoffersen1998.pdf) | Conditional interval coverage by separating unconditional calibration from breach independence. Demonstrates the method on exchange-rate forecasts. Rare hit transitions require caution with asymptotic inference. |
| [Patton, Ziegel & Chen (2019)](https://public.econ.duke.edu/~ap172/Patton_Ziegel_Chen_JoE_2019.pdf) | Joint VaR/ES scoring, dynamic risk models and forecast comparisons. Equation 6 supplies FZ0. A better whole-distribution log score can coexist with worse performance at a target tail level. |

The novelty cannot be a dynamic degrees-of-freedom model by itself. The study targets incremental OOS value with scale held common, then tests whether shape forecasts react spuriously to omitted scale or skew and whether stock-level results transfer to portfolio forecasts with dependence held constant.

