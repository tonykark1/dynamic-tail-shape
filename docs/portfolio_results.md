# Shared-dependence portfolio precision pilot

20 of 20 predeclared dates have two verified seed banks, with 320,000 draws per bank. 0 of 480 individual model/date/level/bank precision records missed a gate. 5 of 20 paired mean FZ0 precision checks missed 0.005.

| Tail | Seed bank | GAS minus fixed FZ0 | Paired simulation SE | MC gate |
|---|---:|---:|---:|---|
| 99% | 1 | -0.005370 | 0.003937 | TRUE |
| 99% | 2 | -0.000436 | 0.006305 | FALSE |
| 97.5% | 1 | -0.000370 | 0.001520 | TRUE |
| 97.5% | 2 | -0.000938 | 0.001691 | TRUE |

The Gaussian copula correlation fit is frozen at the end of validation and shared across marginal forecasts. Date-specific draws are common across models, with independent banks. Positive FZ0 differences favor fixed Student-t. Portfolio score comparisons are descriptive. This grid is too small for a portfolio ranking and is distinct from the frozen decade copula study.
