# Empirical expansion v1

The 100-column convenience panel yielded 64 pre-score candidates after separating ten discovery names and quarantining 26 securities with unresolved large-move flags. Three candidates, ACN, KDP and TSCO, had no admissible GJR fit under the existing solver sequence. Keep their telemetry and use 61 common names across volatility filters for the main comparison.

The 12-name benchmark took 39.45 seconds. The eligible-roster forecast run took 175.74 seconds with eight workers and one numerical-library thread per worker. Both passed model, date, security, return alignment and VaR/ES ordering checks. The larger run scored 1,724 dates per name and model under GJR, symmetric GARCH and EWMA. The existing M0–M6 models and rolling-125/500 variants ran on matched dates. The EVT formulation was applied to each of the shared-scale paths. EVT supplies tail forecasts and lacks a full predictive density.

## Exploratory GJR results

Differences are GAS minus fixed Student-t and lower is better. Intervals use 20-session common-calendar blocks.

| Metric | Mean difference | 95% interval |
|---|---:|---:|
| Full NLL | −0.00465 | [−0.00571, −0.00365] |
| 1% censored NLL | +0.00047 | [+0.00031, +0.00067] |
| 95% FZ0 | −0.00524 | [−0.00713, −0.00365] |
| 97.5% FZ0 | +0.00052 | [−0.00021, +0.00126] |
| 99% FZ0 | +0.01499 | [+0.01068, +0.02016] |

The validation-frozen selector switched between fixed, rolling and GAS based on each stock's lagged volatility and paired validation FZ0. In the real historical evaluation, its GJR 99% FZ0 loss exceeded always-fixed by 0.01235 [0.00733, 0.01744]. The direction held under all three tested filters. It improved full NLL in all three. This is a retrospective proof of concept with prior market-calendar exposure.

Training-only characteristics include a leave-one-out cohort-market beta proxy and its date-block interval, skewness, excess kurtosis, downside volatility, extreme-return frequency and fitted volatility-path autocorrelation. The last measure is a persistence diagnostic. Parameter uncertainty for fitted GARCH and GAS coefficients remains open. Historical regime classifications are descriptive, and the lagged-volatility groups use training-only cutoffs.

The reserve intake scan found 16 other archived histories with complete positive prices on this calendar and no screen flags. They still require identity and event review. The remaining 12 have coverage or flag issues, or no archived daily observations. A validated 100-name cohort requires further real price histories or documented resolution of quarantined cases. The 500-name run remains pending that gate.

The forecast archive includes both splits. Model changes beyond rolling-window sensitivity remain pending. The versioned Excel tracker records the run status, scope and deferred simulation work. No new Monte Carlo experiments were launched.
