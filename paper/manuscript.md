---
title: "Better densities, worse tails: does time-varying Student-t shape improve equity VaR and expected shortfall?"
date: "Working paper draft, December 2026"
---

## Abstract

Updating Student-t tail thickness can improve a one-day density forecast while worsening the forecasts used to measure downside risk. We quantify that trade-off on matched stock-days and measure how it changes when the volatility filter also responds to the likelihood score. With a common GJR-GARCH volatility path, score-driven shape increases the log score by +0.00389 and raises the 99% joint VaR/ES loss (FZ0) by +0.00438 in the predeclared US test. A predeclared replication across 278 stocks in seven European markets gives +0.00420 and +0.00353, respectively, and a further predeclared test on 453 stocks in Japan, Australia and Hong Kong gives +0.00337 and +0.00260. Holding pooling fixed across the model comparisons, joint scale–shape filtering reduces the estimated log-score gain from dynamic shape by about 94% in a retrospective US follow-up, 86% in Europe and 93% in Asia-Pacific. In a retrospective comparison over 17 markets, adding the daily high–low range to the volatility equation lowers 99% FZ0 by 0.02948 and reduces the tail cost of dynamic shape by about two thirds. The retrospective US backtest shows a change of about −0.1% in the illustrative capital proxy relative to fixed shape. These results identify where dynamic shape helps in the tested models and show why a density improvement is an unreliable guide to extreme-tail performance.

## 1. Introduction

A risk manager can improve a model's predictive density and still make its one-day VaR and expected shortfall forecasts worse. The distinction matters when the model uses a Student-t innovation with time-varying degrees of freedom. A likelihood-based update can reward better forecasts for ordinary returns while changing the small set of tail forecasts that matter most for VaR and ES. It can also react to residuals whose apparent tail thickness reflects an imperfect volatility forecast.

Student-t GARCH has a long history (Bollerslev, 1987), and score-driven models provide a way to update conditional distribution parameters (Creal, Koopman & Lucas, 2013). Blazsek & Monteros (2017) already compare fixed and score-driven shape for equities. Our contribution is to measure the density and extreme-tail effects on identical volatility paths, replicate that comparison in a separately specified European sample, and measure how much of the density gain survives when scale and shape are filtered jointly and the shape recursion is pooled in both designs. The comparison separates the change in filter from changing how the shape coefficients are fitted.

The paper asks four questions. Does daily shape updating improve density and 99% VaR/ES forecasts together? How much does joint filtering reduce any density gain? Does the tail cost persist when the volatility forecast uses better information? How much does updating shape change breaches and an illustrative capital proxy? The first three questions have paired score comparisons. The fourth uses retrospective backtests and a surcharge that depends on realized breaches.

## 2. Forecasts and evaluation

**Two-stage forecasts.** Each year, M1 fits a fixed Student-t degrees-of-freedom parameter for each stock. M3 updates the same parameter daily using the likelihood score, with the update coefficients pooled across eligible stocks within the market and origin. Both forecasts share each stock's fitted conditional mean and GJR-GARCH scale path. This makes their paired score difference a comparison of the shape forecasts conditional on that filter.

**Joint forecasts.** J1 uses a Beta-t-EGARCH scale recursion and fixed shape. J3P uses the same fixed-shape scale parameters and a pooled shape recursion, with the model's likelihood score allowing scale to respond to shape. J3 instead estimates the update coefficients separately for each stock. Comparing (M3 − M1) with (J3P − J1) keeps the pooling convention aligned. Appendix A gives the forecast equations. Appendix D describes the joint fits and the alternative specifications.

**Scoring.** The log score evaluates the full predictive distribution. The FZ0 loss of Patton, Ziegel & Chen (2019) evaluates the VaR/ES pair at a specified tail level. In the tables, M3 − M1 is favorable to GAS when log score is positive and when FZ0 is negative. We average paired stock-day differences by date. Circular blocks of 20 sessions account for serial dependence across dates while keeping the cross-section for each date together. The European calculation uses the union of local calendars and matches the reported models before forming date means.

## 3. US and European equity evidence

The US rolling-origin study covers 483 stocks and 11,852 screened stock-years across 1995–2026. Its predeclared test uses 1995–2012. The later years are retrospective. The protocol records a limited smoke test and a screen added after the initial run. The predeclared European test covers 278 stocks and 5,101 matched stock-years across the United Kingdom, Germany, France, Switzerland, the Netherlands, Spain and Italy in 2001–2026. The protocol was frozen before download and records the UK dividend-unit correction and missing early origin bundles. A third predeclared test, added by protocol deviation before any of its prices were downloaded, covers 453 stocks and 6,820 matched stock-years in Japan, Australia and Hong Kong; data limits put its first scored year between 2003 and 2007, depending on the market. Details are in Appendices C and F. [US protocol](../expansion/PROTOCOL.md) · [European protocol](../expansion/PROTOCOL-v5.md)

| Predeclared test, M3 − M1 | Log score [95% interval] | 99% FZ0 [95% interval] |
|---|---:|---:|
| US, 1995–2012 | +0.00389 [+0.00346, +0.00431] | +0.00438 [+0.00295, +0.00596] |
| Europe, 2001–2026 | +0.00420 [+0.00375, +0.00466] | +0.00353 [+0.00191, +0.00559] |
| Asia-Pacific, 2001–2026 | +0.00337 [+0.00298, +0.00380] | +0.00260 [+0.00126, +0.00389] |

Both US hypotheses (H1 and H2) and the corresponding European (I1 and I2) and Asia-Pacific (A1 and A2) hypotheses are supported. Both European and both Asia-Pacific contrasts also retain positive intervals after the prespecified Bonferroni adjustment. The estimands use the matching rules of each protocol. In particular, the US pooled joint comparison in Section 4 uses a separate matched set. The result concerns the 99% tail. At 97.5% the US all-years result slightly favors GAS, and the pooled European interval includes zero. [US estimates](../expansion/long-v1/summary.csv) · [European estimates](../expansion/intl-v1/contrasts-v5.csv) · [Asia-Pacific estimates](../expansion/intl-v1/extension/contrasts-extension.csv)

## 4. How much does joint filtering change the gain?

The original US joint-model comparison changed both the scale filter and the way the shape coefficients were fitted. Its attenuation statistic D compares M3 − M1 with J3 − J1, where J3 is fitted stock by stock. To quantify the difference with pooled shape coefficients in both designs, define F = (M3 − M1) − (J3P − J1). The US pooled follow-up is retrospective, since all its evaluation years had already been scored. The European protocol prespecified F as hypothesis I4, and the Asia-Pacific test as A4.

| Log-score gain [95% interval] | US, 1995–2012 | Europe, 2001–2026 | Asia-Pacific, 2001–2026 |
|---|---:|---:|---:|
| Two-stage, pooled (M3 − M1) | +0.00389 [+0.00346, +0.00431] | +0.00420 [+0.00375, +0.00466] | +0.00337 [+0.00298, +0.00380] |
| Joint, pooled (J3P − J1) | +0.00024 [+0.00017, +0.00031] | +0.00060 [+0.00045, +0.00075] | +0.00025 [+0.00016, +0.00036] |
| Attenuation under joint filtering (F) | +0.00365 [+0.00325, +0.00404] | +0.00360 [+0.00323, +0.00397] | +0.00312 [+0.00276, +0.00351] |
| Share attenuated, F / (M3 − M1) | 94% | 86% | 93% |

The attenuation accounts for most of the two-stage gain, with a small positive remainder in all three panels. In the US, the stock-by-stock joint specification instead gives J3 − J1 = −0.00266 [−0.00331, −0.00203]. Pooling therefore matters for interpreting the original comparison. The estimated attenuation measures how sensitive the gain is to the filter specification. [US pooled results](../expansion/long-v1/v3/pooled/contrasts-pooled.csv) · [European results](../expansion/intl-v1/contrasts-v5.csv) · [Asia-Pacific results](../expansion/intl-v1/extension/contrasts-extension.csv)

![US results. Left, annual differences between GAS and fixed shape, with 95% date-block intervals. Right, log-score gains under the two-stage and two joint designs in 1995–2012. Both joint estimates are retrospective comparisons.](figures/hero.png)

**Known-truth check.** In the simulation with constant true shape and a misspecified first-stage volatility filter, two-stage GAS improves the log score by +0.00095 and raises 99% FZ0 by +0.00208. The joint pooled log-score interval spans zero (−0.00002 [−0.00007, +0.00004]). With true shape dynamics in the simulated process, the joint pooled log-score gain is +0.00028 [+0.00016, +0.00039]. This demonstrates that omitted scale dynamics can produce the empirical pattern under the simulated mechanism. Appendix E describes both simulation designs. [Simulation estimates](../expansion/sim-mechanism-v1/contrasts-sim.csv)

## 5. Does a better volatility forecast remove the tail cost?

If the tail cost comes from residuals that carry volatility error into the shape recursion, it should shrink when the volatility forecast improves. We test this with the daily high and low. The Parkinson (1980) range variance of the previous day enters the GJR equation as an additional regressor, all coefficients are refitted for each stock and training window, and fixed and score-driven shape are then compared on the new scale. The exercise covers the 17 equity panels used in this paper and its appendices, with 420 market-years and 7,413,289 stock-days. The models and hypotheses were fixed before scoring, but the years and markets had been examined before, so the evidence is retrospective. [Protocol and outcome](../expansion/PROTOCOL-range.md)

| 17 markets, stock-weighted | Log score [95% interval] | 99% FZ0 [95% interval] |
|---|---:|---:|
| Range-based scale minus GJR scale, fixed shape | +0.00930 [+0.00836, +0.01038] | −0.02948 [−0.03740, −0.02320] |
| GAS minus fixed shape on the GJR scale | +0.00381 [+0.00354, +0.00410] | +0.00337 [+0.00248, +0.00436] |
| GAS minus fixed shape on the range-based scale | +0.00169 [+0.00155, +0.00184] | +0.00108 [+0.00057, +0.00161] |
| Change in the effect of GAS | −0.00211 [−0.00229, −0.00195] | −0.00229 [−0.00286, −0.00179] |

The range improves the 99% forecast by roughly nine times the size of the shape effect, in every test year and in 16 of the 17 markets. On the better scale the density gain from dynamic shape falls by more than half and its tail cost by about two thirds. Both changes keep their sign and exclude zero after a Bonferroni adjustment, with equal weight on each market and without the 2008–2009 and 2020 crisis dates. The reduction in the tail cost also holds up to 2010, from 2011, and without the US. The remaining tail cost is small but still distinguishable from zero in the stock-weighted average. With equal market weights it is +0.00031 [−0.00109, +0.00130]. A pooled blend of the frozen GJR forecast and a five-day range average gives nearly the same estimates, so the result does not depend on refitting the GJR coefficients. [Estimates](../expansion/range/contrasts.csv)

Option-implied volatility gives a sharper version of the same comparison on a shorter sample. For US stocks in 2021–2026, a GARCH equation with implied variance raises the log score by +0.01428 [+0.01204, +0.01671] over GJR. On that scale the density gain from GAS falls from +0.00455 to +0.00148, and its 99% FZ0 difference moves from +0.00391 to −0.00081 [−0.00200, +0.00040]. The two exercises use different information and different samples and point in the same direction. In these data, a large part of what the shape recursion responds to is volatility that the GJR filter has missed. Appendix I gives the results by market and the supporting checks. [Implied-volatility estimates](../expansion/garchx/RESULTS-garchx.md)

## 6. Calibration and economic magnitude

The retrospective backtests describe previously scored forecasts. All four models exceed the 1% VaR breach target in the US, pooled European, and pooled ETF/crypto panels. In the US, moving from fixed shape to GAS with GJR scale raises the breach rate from 1.22% to 1.24%. The Greek GJR models and the joint models in the crypto-only subset breach less often than the target. Appendix G reports the comparisons and their exceptions.

The capital proxy multiplies mean absolute 99% VaR by a base multiplier plus a same-year breach surcharge. In the US and Europe it falls by 0.11% and 0.16% relative to fixed shape, respectively, even as the breach rates rise. The FZ0 difference measures forecast performance. The change in capital is specific to this ex post formula, whose surcharge uses outcomes that become known after forecasting. [Backtest protocol](../expansion/PROTOCOL-v6.md) · [Backtest and capital results](../expansion/v6/RESULTS-v6.md)

In a separate US replay, updating only the volatility forecast monthly changed 99% FZ0 by −0.11002 [−0.14548, −0.07916]. This larger change occurred on the replay sample, where scale and shape updates were compared separately. Appendix B reports the design and calibration. [Replay estimates](../transfer/results/monthly-refit/location-scale-factorial/paired-calendar-intervals.csv)

## 7. Scope and conclusion

The predeclared cross-asset test leaves the pooled 99% FZ0 effect uncertain (−0.00073 [−0.00455, +0.00171]). The separate Greek panel also leaves the tail effect unresolved (−0.00139 [−0.00642, +0.00299]), with 19 stocks and 264 stock-years. A later predeclared test in Canada, India, South Korea and Brazil finds the density gain again (+0.00428 [+0.00371, +0.00492]) but no pooled tail cost (−0.00110 [−0.00333, +0.00079]). Only Canada shows the cost seen in the US and Europe. That test was designed to confirm that fitting the shape parameter directly to the 99% loss improves tail forecasts, as it had in US development data, and it did not (+0.00259 [−0.00718, +0.01406]). These results limit the scope of the main equity finding. Appendices F, G and I report the supporting contrasts.

The stock universes use surviving constituents, with automated intake and revised historical prices. The later tests used newly scored years or instruments, subject to the logged deviations. A delisting-complete universe remains open. A forward test on 1,720 stocks was frozen in December 2026, with density hypotheses to be decided on 2027 data and tail hypotheses on 2027–2031 data, because one year has little power for differences in 99% loss. [Forward protocol](../expansion/PROTOCOL-forward-2027.md) The simulation establishes a possible mechanism within its specified process, while the paired empirical comparisons establish how large the attenuation is under the tested filters.

In the main US and European tests, an improvement in the log score did not carry over to 99% VaR/ES loss. Joint filtering with pooled shape coefficients left a much smaller log-score gain, and a volatility forecast that uses the daily range improved the 99% forecast far more than any change to the shape rule. For one-day risk forecasts, the results favor improving the volatility forecast first, then evaluating any shape update directly on the target tail loss and checking calibration alongside it.

## Reproducibility

Code, frozen protocols, summary results and a byte-for-byte reproduction guide are in this repository (`docs/reproducibility.md`). The public exhibit uses tracked summaries. Full real-data scoring used a local outcome-bearing archive. The release asset contains issued real-data forecasts and selected checkpoints.

## Appendix A. Forecast specifications and evaluation

### A.1 Shape rules and volatility filters

Returns follow $r_t=\mu_t+\sigma_t z_t$. Here $z_t$ is a unit-variance Student-t innovation with $\nu_t>2$ degrees of freedom. The conditional mean $\mu_t$ and scale $\sigma_t$ come from one of four filters, all estimated once on training data and advanced causally:

- **GJR-GARCH(1,1)-t** (primary), estimated by Student-t likelihood with `rugarch`;
- **symmetric GARCH(1,1)-t**;
- **EWMA** with $\lambda=0.94$ and the training mean;
- **EGARCH(1,1)-t** (secondary feasibility check).

Within a filter, all shape rules below use the *same* $(\mu_t,\sigma_t)$ path.

| Label | Shape rule |
|---|---|
| M0 | Gaussian innovation (shape contrast on the common scale) |
| M1 | Fixed $\nu$ per stock, fitted by training likelihood on $[2.1, 60]$ |
| M2 | Rolling $\nu$ re-estimated on the previous 250 standardized residuals (125 and 500 as sensitivity) |
| M3 | Score-driven (GAS) $\nu$ |
| M4 | Pooled one-layer, eight-unit LSTM on 20 lagged standardized residuals |
| M5 | Nonlinear feature model: $\tanh$ of an exponentially smoothed lagged absolute residual |
| M6 | Conditional EVT: generalized Pareto fit to standardized losses above the training 90th percentile (tail forecasts only) |

**Score-driven shape.** The link is $\nu_t=2.1+57.9\,\mathrm{logit}^{-1}(\eta_t)$. The state follows $\eta_{t+1}=(1-B)\bar\eta+B\eta_t+A s_t$, where $s_t$ is the score of the standardized log density with respect to $\eta$:

$$\frac{\partial \ell}{\partial \nu}=\tfrac12\Big[\psi\big(\tfrac{\nu+1}{2}\big)-\psi\big(\tfrac{\nu}{2}\big)-\tfrac1h-\log\big(1+\tfrac{x}{h}\big)+\tfrac{(\nu+1)x}{h(h+x)}\Big],\qquad h=\nu-2,\;x=z^2,$$

multiplied by $57.9\,p(1-p)$ with $p=\mathrm{logit}^{-1}(\eta)$. Each stock's intercept $\bar\eta$ is anchored at its M1 estimate. The coefficients $0\le A\le 5$ and $0\le B\le 0.98$ are shared across stocks and fitted on training data. The analytic score agrees with finite differences to a maximum error of $3.1\times10^{-9}$.

**Risk forecasts.** For Student-t models, VaR uses the t quantile scaled by $\sqrt{(\nu-2)/\nu}$, and ES uses the analytic truncated first moment. Both were verified against numerical quadrature. Full specifications are in `docs/model_specs.md`.

### A.2 Score definitions and numerical checks

The primary metric is the paired mean raw-return log score per stock-date. Tail accuracy is measured by the FZ0 loss of Patton, Ziegel & Chen (2019) at $\alpha=2.5\%$ and $1\%$:
$$\mathrm{FZ0}(q,e;r)=-\frac{1}{\alpha e}\,\mathbf 1\{r\le q\}(q-r)+\frac{q}{e}+\log(-e)-1,$$
with $q$ and $e$ the forecast return VaR and ES (lower is better). We also report breach counts with Kupiec unconditional and Christoffersen independence tests per stock. Tests with sparse transition tables are flagged rather than given an asymptotic p-value.

Uncertainty comes from a circular block bootstrap over *dates* of the cross-sectional mean paired difference, with 20-session blocks (40-session sensitivity). Resampling dates preserves both serial dependence and cross-stock correlation. The ten stocks on a single date are not ten independent observations. An independent SciPy reimplementation recomputes the PIT, log density and FZ0 for all 1,627,500 forecast rows. It confirms that all models within a comparison share identical realized returns, means and scales.

## Appendix B. Discovery and replay results

### B.1 Discovery panel

The cohort is ten liquid US equities chosen for sector breadth before any scoring: AAPL, MSFT, JPM, XOM, WMT, JNJ, AMAT, HD, KO and ABBV. We use daily adjusted closes from January 2, 2013 to November 10, 2026 (3,486 aligned prices per stock, with no interpolation). The adjusted prices were verified against per-symbol source archives and their SHA-256 hashes (`docs/data_audit.md`). Returns are percentage log returns. The sample is split chronologically into training (2013–2016, 1,007 sessions), validation (2017–2019, 754 sessions) and evaluation (January 2020 – November 2026, 1,724 sessions). In the main discovery comparison, fitted coefficients use the training period. The rolling rule re-estimates shape from past innovations. The transfer experiments separately evaluate monthly refitting and validation-based selection of a training objective. The evaluation period is chronologically out of sample. It is not a fresh holdout, because the period was available when the design was set, and the cohort consists of surviving large caps.

### B.2 Main comparison (GJR volatility)

Differences are relative to fixed Student-t (M1) over 10 stocks and 1,724 dates. Brackets give 95% date-block intervals.

| Model | Log score gain (higher better) | 97.5% FZ0 diff (lower better) | 99% FZ0 diff (lower better) | 99% breaches (expected ≈ 172) |
|---|---:|---:|---:|---:|
| M0 Gaussian | −0.0650 [−0.0878, −0.0453] | +0.0631 [+0.0434, +0.0882] | +0.2524 [+0.1734, +0.3532] | 447 |
| M1 Fixed t | 0 | 0 | 0 | 307 |
| M2 Rolling 250 | +0.0047 [+0.0017, +0.0077] | +0.0084 [+0.0038, +0.0134] | +0.0423 [+0.0215, +0.0649] | 337 |
| M3 GAS | +0.0048 [+0.0030, +0.0069] | +0.0038 [+0.0008, +0.0071] | +0.0227 [+0.0091, +0.0376] | 318 |
| M4 LSTM | −0.0008 [−0.0017, +0.0000] | +0.0002 [−0.0011, +0.0018] | −0.0003 [−0.0066, +0.0082] | 313 |
| M5 Nonlinear | +0.0027 [+0.0018, +0.0037] | +0.0012 [+0.0000, +0.0029] | +0.0107 [+0.0037, +0.0207] | 315 |
| M6 EVT | — | −0.0169 [−0.0291, −0.0067] | −0.0141 [−0.0341, +0.0038] | 274 |

Every Student-t rule breaches 99% VaR far more often than the nominal 1%: 307–337 breaches across 17,240 stock-days against about 172 expected. The miscalibration is shared and comes largely from the common volatility path, not from the shape rule. The dynamic-shape rules that improve the log score make 99% calibration slightly worse. GAS matches rolling re-estimation on the log score (difference +0.0001 [−0.0020, +0.0025]). The LSTM is worse than GAS (−0.0057 [−0.0078, −0.0037]) and worse than the simpler nonlinear model (−0.0035). Its validation-selected epoch hit the 18-epoch cap in all three runs, so its training is not fully converged. Only the tail-specific EVT benchmark improves 97.5% FZ0 and reduces breaches.

### B.3 Robustness across volatility filters

| Volatility filter | GAS − fixed log score | GAS − fixed 99% FZ0 |
|---|---:|---:|
| GJR-GARCH | +0.0048 [+0.0030, +0.0069] | +0.0227 [+0.0091, +0.0376] |
| Symmetric GARCH | +0.0060 [+0.0041, +0.0082] | +0.0322 [+0.0187, +0.0469] |
| EWMA | +0.0025 [+0.0007, +0.0045] | +0.0171 [+0.0055, +0.0309] |
| EGARCH (secondary) | +0.0162 [+0.0113, +0.0220] | +0.0169 [+0.0083, +0.0277] |

The sign pattern of a better density and worse 99% tail loss holds under all four filters. It also holds when volatility coefficients are fitted by Gaussian rather than Student-t likelihood (+0.0048 and +0.0217). It holds on high- and low-volatility days separately (log score +0.0085 and +0.0018; 99% FZ0 +0.0358 and +0.0118). It survives removing the 18 largest absolute portfolio-return dates (+0.0051 and +0.0153). In the COVID shock window GAS improved the log score by +0.023 and worsened 99% FZ0 by +0.169. In 2022 the figures were +0.012 and +0.035. These crisis splits are descriptive.

### B.4 Why the objectives disagree

The log score evaluates the whole distribution, and the 99% FZ0 loss evaluates the VaR/ES pair. An update that thins the tails in calm periods can improve density forecasts for common outcomes but lose on the rare breaches that enter FZ0. The simulation in Appendix E illustrates how a misspecified scale forecast can lead a dynamic shape rule to respond to scale errors. A rolling shape estimate achieves a similar discovery log score.

### B.5 Replay on 61 additional equities

The comparison was replayed on a retrospective convenience panel of additional US equities. The panel had 100 candidate columns. Ten discovery names were removed, 26 were quarantined for unresolved large-move flags, and three had no admissible GJR fit (ACN, KDP, TSCO). Their telemetry is kept. That left 61 names, with the same dates and the same code (`transfer/`).

| GAS − fixed (GJR, 61 stocks) | Mean difference | 95% interval |
|---|---:|---:|
| Full NLL (lower better) | −0.00465 | [−0.00571, −0.00365] |
| 99% FZ0 | +0.01499 | [+0.01068, +0.02016] |
| 97.5% FZ0 | +0.00052 | [−0.00021, +0.00126] |

The stock-level conclusion transfers: a better density and a worse 99% tail loss. A validation-frozen selector chose between fixed, rolling and GAS per stock using lagged volatility and validation FZ0. It lost to always using fixed shape on 99% FZ0 by 0.0124 [0.0073, 0.0174], under all three filters.

**Volatility versus shape.** On 104,666 matched stock-days, replacing only the volatility forecast with a monthly-refit GJR path, while holding mean and shape fixed, reduced mean 99% FZ0 by 0.110 [0.079, 0.145]. That improvement is about seven times larger than the deterioration caused by dynamic shape. It held for 42 of 61 stocks and survived every single-stock and contiguous 20- or 40-day exclusion. The 99% breach rate fell from 2.00% to 1.46%, still above the 1% target (`transfer/docs/volatility-attribution-v3.md`).

![99% breach rates with calendar-block intervals and all 61 stock-level score differences](../transfer/results/volatility-exhibit.png)

Of 5,063 asset-months, 25 had no admissible volatility fit after the allowed solver attempts. The pooled comparison uses only matched stock-days. The 95% breach-rate intervals were 1.73–2.33% for the original forecasts and 1.20–1.78% after updating volatility. The stocks shared a market calendar. The ES calibration interval also excluded its zero target.

**Did the training objective explain the result?** Ordinary GAS fits its update by full-density likelihood. In a separate 61-stock comparison on shared original GJR paths, training with either direct 99% FZ0 or an equal-weight NLL–FZ0 objective returned a zero update coefficient. Both tied on chronological validation FZ0; the predeclared ordering selected the hybrid. Its retrospective mean FZ0 matched fixed shape to numerical precision over January 2, 2020 through November 10, 2026. This result applies to the tested pooled recursion, starts and bounds. Separately, allowing a monthly shape refit on the monthly location and volatility path changed 99% FZ0 by +0.00150 (95% interval −0.00456 to +0.00697). [Objective protocol and results](../transfer/results/risk-objective-gas/)

## Appendix C. US rolling-origin evidence and robustness

The discovery results use previously inspected evaluation dates from 2020 onward. For the larger US panel and earlier years, the study froze a protocol before scoring (`expansion/PROTOCOL.md`).

**Design.** The universe is 505 current large-cap constituents, with daily Yahoo histories from 1990. After intake, 489 symbols remained; 16 tickers had been delisted or could not be downloaded. Each test year from 1995 to 2026 is forecast from parameters fitted on the previous 1,000 trading sessions and frozen through that year. Within each year:

- GJR-t and EWMA volatility are fitted for each stock.
- Fixed ν, rolling-250 ν, GAS ν (coefficients pooled over that year's eligible stocks), the Gaussian model and the EVT tail are compared on identical scale paths.

A stock enters a year only if it has complete, adjustment-consistent prices for the whole window. The result is 11,862 stock-origins with an admissible GJR fit, of which 11,852 remain after the screen described below, with 238 to 466 stocks per date (370 on average).

**Predeclared hypotheses**, tested on 1995–2012:

- H1: GAS improves the mean log score.
- H2: GAS worsens mean 99% FZ0.

**Two deviations from the protocol** are recorded:

- A pipeline smoke test scored 2008 for seven stocks before the full run.
- A degenerate-forecast screen was added after the first full run. It excludes 10 stock-origins (HUBB 1995–97 and SW 2013–19) whose stale Yahoo histories drove the GJR volatility forecast to about 10⁻⁸ % per day. Those stocks had also entered the pooled GAS fits for their years, so the affected years were refit. The screen uses only ex-ante forecasts. The unscreened primary estimates were within 0.0004 of those reported here.

| GAS − fixed (GJR) | Log score (higher better) | 97.5% FZ0 | 99% FZ0 (lower better) |
|---|---:|---:|---:|
| 1995–2012 (predeclared) | **+0.00389 [+0.00346, +0.00431]** | −0.00062 [−0.00091, −0.00030] | **+0.00438 [+0.00295, +0.00596]** |
| 2013–2026 (retrospective) | +0.00492 [+0.00428, +0.00558] | −0.00072 [−0.00106, −0.00037] | +0.00615 [+0.00370, +0.00942] |
| 2008–2009 | +0.00562 [+0.00428, +0.00728] | +0.00012 [−0.00083, +0.00120] | +0.01379 [+0.00516, +0.02479] |
| All years | +0.00434 [+0.00396, +0.00474] | −0.00066 [−0.00088, −0.00043] | +0.00515 [+0.00375, +0.00675] |

![GAS minus fixed by test year, with 95% date-block intervals; teal years mark the predeclared test period](../expansion/long-v1/gas-minus-fixed-by-year.png)

**Both hypotheses are supported.** The density gain from GAS appears in all 32 test years and in 475 of 483 stocks. The 99% VaR/ES loss is positive in 28 of 32 years (significantly so in 18) and never significantly negative. It is worse for 420 of 483 stocks and largest in 2008–2009. The pattern survives:

- EWMA volatility: log score +0.00354, 99% FZ0 +0.00720 before 2013;
- 60-session blocks;
- removing stock-origins with a daily move above 50%;
- the original ten stocks alone: before 2013, +0.00134 and +0.00354.

One result differs from the ten-stock study. Over this wider and longer panel, GAS is slightly *better* than fixed shape at 97.5% FZ0 (−0.00066). The disagreement between density and tail losses therefore concentrates at the 1% tail. Rolling re-estimation is worse than GAS at 99% (+0.0107 versus fixed). The EVT tail has the lowest 99% loss (−0.0052 [−0.0138, +0.0012]) and a 99% breach rate of 1.11%.

**Calibration with annual refits.** With annual refitting in the larger panel, fixed-t 99% breach rates are 1.22% of stock-days over all years and 1.08% before 2013. In the ten-stock design, whose parameters were frozen from 2016, the rate was 1.78%. The cohorts and periods differ, so this comparison is descriptive. It agrees with the monthly-refit evidence in Appendix B: refreshing volatility matters more for calibration than updating shape.

The universe consists of today's constituents, so firms that failed or were acquired before 2026 are missing. The results describe surviving large caps, and survivors probably had calmer tails than the full historical market. The 1995–2012 years are new to this project but are well-known history, not a prospective test.

## Appendix D. Joint specifications, skew and model comparisons

Section 4 compares the dynamic-shape gain across the volatility filters. A two-stage design fits GJR first and then lets ν react to standardized residuals that still carry volatility errors. If that explanation is right, estimating scale and shape **jointly**, with one likelihood driving both, should shrink the gain. We tested this on the same 483-stock, 1995–2026 rolling-origin panel. A second protocol was frozen before any score was computed, and its interpretation rules were committed before the results existed (`expansion/PROTOCOL-v3.md`).

**Models.** The innovation is Hansen's (1994) skewed-t, standardized to zero mean and unit variance. Log scale follows a Beta-t-EGARCH recursion with leverage (Harvey, 2013), driven by the score of the predictive density. Shape uses the same logistic link and GAS recursion as M3. Four nested variants are fitted by maximum likelihood on each stock's 1,000 training sessions and frozen through the test year:

| Model | ν | Skew |
|---|---|---|
| J1 | fixed | none |
| J3 | score-driven, jointly with scale | none |
| J4 | fixed | static ξ |
| J5 | score-driven | static ξ |

All 11,852 screened stock-origins produced finite forecasts from all four models. For 16.3% of J3 fits and 12.1% of J5 fits, the larger model did not improve its nested model's likelihood, and the nested solution was used. One design difference matters for interpretation. M3 pools its GAS coefficients across that year's stocks, whereas J3 estimates them for each stock separately.

**Primary hypothesis K1.** The attenuation D = (M3 − M1) − (J3 − J1) is measured in log score on the predeclared 1995–2012 period. It is positive if joint estimation absorbs the two-stage shape gain.

| Pre-2013, GJR set | Log score (higher better) | 97.5% FZ0 | 99% FZ0 (lower better) |
|---|---:|---:|---:|
| M3 − M1 (two-stage shape gain) | +0.00389 [+0.00346, +0.00431] | −0.00062 [−0.00091, −0.00030] | +0.00437 [+0.00293, +0.00596] |
| J3 − J1 (joint shape gain) | −0.00266 [−0.00331, −0.00203] | +0.01530 [+0.01129, +0.01974] | +0.02205 [+0.01546, +0.02910] |
| **D (K1)** | **+0.00655 [+0.00574, +0.00738]** | −0.01591 [−0.02022, −0.01186] | −0.01768 [−0.02405, −0.01189] |
| J4 − J1 (static skew) | −0.00009 [−0.00054, +0.00036] | +0.00391 [−0.00011, +0.00843] | +0.00794 [+0.00104, +0.01545] |
| (J5 − J4) − (J3 − J1) (skew × shape) | +0.00005 [−0.00020, +0.00030] | −0.00071 [−0.00328, +0.00170] | −0.00094 [−0.00531, +0.00353] |
| J1 − M1 (joint vs GJR scale, fixed ν) | +0.00226 [+0.00079, +0.00357] | +0.00407 [−0.00103, +0.00995] | +0.01280 [+0.00538, +0.02164] |

**K1 is supported.** D even exceeds the two-stage gain itself: the share absorbed is 168%. With per-stock coefficients, letting ν move under joint estimation makes the log score *worse* than keeping it fixed. This held in 30 of 32 test years, with D positive in all 32. The predeclared checks agree:
- excluding the nested fallbacks: D = +0.00707 [+0.00616, +0.00804];
- 60-session blocks: [+0.00546, +0.00781];
- every subperiod, from +0.00421 in 1995–1999 to +0.01148 in 2008–2009.

Joint dynamic shape is also worse at the tail. J3 − J1 in 99% FZ0 is +0.022 before 2013, and it is positive in 28 of 32 years.

![Dynamic-shape gain by test year, two-stage versus joint](../expansion/long-v1/v3/k1-by-year.png)

**Pooling or joint filtering? (v3.1, retrospective).** J3 differs from M3 in two ways. It filters scale jointly with shape, and it fits its GAS coefficients per stock rather than pooled. An exploratory breakdown pointed to over-fitting: J3's loss against J1 grows with its fitted score loading A, and J3 puts 3.2% of stock-days below ν = 3, against 0.8% for J1. To separate the two effects we froze a follow-up protocol before scoring (`expansion/PROTOCOL-v3.1.md`). All years had already been inspected through v3, so this test is retrospective by construction. J3P keeps every stock's J1 scale parameters and chooses one (A, B) per year by pooled likelihood, exactly as M3 does. D then splits into a joint-filter effect F = (M3 − M1) − (J3P − J1) and a per-stock-fitting effect G = (J3P − J1) − (J3 − J1).

| Pre-2013, GJR set | Log score (higher better) | 97.5% FZ0 | 99% FZ0 (lower better) |
|---|---:|---:|---:|
| M3 − M1 (two-stage, pooled) | +0.00389 [+0.00346, +0.00431] | −0.00062 [−0.00091, −0.00030] | +0.00437 [+0.00293, +0.00596] |
| J3P − J1 (joint, pooled) | +0.00024 [+0.00017, +0.00031] | −0.00018 [−0.00051, +0.00013] | −0.00129 [−0.00194, −0.00069] |
| J3 − J1 (joint, per stock) | −0.00266 [−0.00331, −0.00203] | +0.01530 [+0.01129, +0.01974] | +0.02205 [+0.01546, +0.02910] |
| F: joint-filter effect | +0.00365 [+0.00325, +0.00404] | −0.00044 [−0.00086, −0.000004] | +0.00565 [+0.00418, +0.00728] |
| G: per-stock-fitting effect | +0.00290 [+0.00228, +0.00355] | −0.01547 [−0.01983, −0.01144] | −0.02333 [−0.03041, −0.01668] |

Under the predeclared rule the verdict is **both**:
- **Joint filtering absorbs about 94% of the two-stage density gain** (F = +0.00365 of +0.00389).
- **A small pooled dynamic remains**: J3P − J1 = +0.00024 before 2013, about one sixteenth of the two-stage gain.
- **The per-stock fitting contrast is positive.** The log-score estimate for J3 − J1 is negative, while the estimate for J3P − J1 is positive.

The tail results flip as well. Two-stage GAS worsens 99% FZ0 (+0.0044). Pooled dynamic shape under joint filtering slightly *improves* it (−0.0013 [−0.0019, −0.0007]). Re-estimating each stock's scale around the pooled shape dynamics (J3PR) gives +0.00045 in log score and −0.0030 in 99% FZ0 relative to J1. The pooled coefficients are small: the median A is 0.12, against 0.53 per stock, and (0, 0) is chosen in 9 of 32 years.

The move to joint filtering substantially reduces the estimated log-score gain. With pooled shape coefficients, the remaining gain is small and 99% FZ0 is slightly lower for J3P than J1 on this sample.

**Skewness.** Static skew does not improve the log score (J4 − J1 interval includes 0) and slightly worsens 99% FZ0 before 2013. Skew does not change the dynamic-shape gain before 2013 (interval includes 0). Over all years, the interaction is −0.0004 [−0.0006, −0.0002]. That is technically below 0 but negligible. Fitted skew is small (median ξ = −0.025; negative for 62% of stock-origins). This static-skew specification provides little support for an asymmetry explanation.

**Model Confidence Set.** We use the MCS of Hansen, Lunde & Nason (2011), with the T_max statistic, a 20-session circular block bootstrap and the M models of Appendix C alongside the J models. All paired intervals in this section are Diebold & Mariano (1995)-style comparisons of mean loss differences, with the same bootstrap. The set keeps every model that cannot be rejected as best at 90% confidence; models inside the set are not ranked.

| Loss, period | Models in the 90% MCS |
|---|---|
| 99% FZ0, 1995–2012 | M1 (fixed ν) only |
| 99% FZ0, all years | M6 (EVT), M1 |
| 97.5% FZ0, 1995–2012 | M3, M1, M2, J1 |
| Log score, 1995–2012 | M3 (GAS), M2, J1, J4 |

At the 1% tail before 2013, only fixed shape survives among these candidates. On the log score, fixed shape (M1) is eliminated, and dynamic or rolling shape survives. This is the paper's split between objectives, now as a formal set result. No per-stock joint dynamic-shape model (J3, J5) survives under any loss. Adding the pooled joint models (v3.1) broadens the 99% set. Fixed shape still ranks first at 99% before 2013, but M3, M6 and J3PR now also survive (p = 0.22). On the log score M1 is still eliminated (`expansion/long-v1/v3/pooled/RESULTS-pooled.md`).

**Pooled LSTM.** The one-layer LSTM shape forecaster from Appendix B was retrained for each test year on all eligible stocks. On the matched set over all years it is slightly better than fixed ν in log score (+0.00084 [+0.00049, +0.00119]) but worse than GAS (−0.00350 [−0.00393, −0.00306]). Its 99% FZ0 is worse than fixed (+0.00315 [+0.00064, +0.00682]). Training remains unresolved, as in the ten-stock study. Validation loss was still falling at the 18-epoch cap in 14 of 32 years, and it was lowest after the first epoch in 7.

## Appendix E. Simulation designs and results

### E.1 Discovery simulations

Six synthetic mechanisms (A–F) each have ten series, 1,200 days (600 training, 200 validation, 400 evaluation) and four independent seeds. A separate recovery experiment fits GAS to a path simulated from the GAS recursion itself.

| Design | Truth | GAS minus fixed log score (mean of 4) | Paths where GAS improves |
|---|---|---:|---:|
| A | Constant scale and shape | −0.00002 | 1/4 |
| B | Dynamic scale, fixed shape (oracle scale) | −0.00002 | 1/4 |
| C | Predictable, energy-driven shape (oracle scale) | −0.00001 | 1/4 |
| D | Constant shape, **omitted** scale (causal EWMA filter) | **+0.00335** | **4/4** |
| D | Same paths with oracle scale | −0.00002 | 1/4 |
| E | Rare abrupt shape regimes | +0.00038 | 4/4 |
| F | Asymmetric innovations, known scale | −0.00008 | 1/4 |

Three results follow.

- **Recovery works only under correct specification.** On its own data-generating process, the GAS fit recovers $A=0.835$ and $B=0.504$ (true values 0.83 and 0.65), and the predicted and true shape paths correlate at 0.977. Outside that design, shape tracking is weak: mean correlation 0.019 for GAS and −0.005 for the LSTM in C, and 0.121 for GAS in E.
- **Omitted scale produces spurious tail dynamics.** In D the true shape is constant. When volatility is filtered by a misspecified EWMA, GAS improves the log score in every replication, and the LSTM does so in three of four. With the oracle scale the gain disappears. The fitted shape dynamics absorb volatility error.
- **Symmetric shape models do not pick up the asymmetry process.** In F neither GAS nor the LSTM gains consistently, for the specific skew process simulated.

### E.2 Known-truth scale–shape simulation

The decomposition reads a mechanism from data. To test that reading where the truth is known, we fixed a simulation protocol before running it (`expansion/PROTOCOL-sim.md`). Each of 20 replications draws 30 stocks from the joint Beta-t-EGARCH model, with parameters bracketing the stage-J estimates. We use 1,000 training and 250 test sessions, and the models are fitted exactly as in the data: GJR then M1/M3 for the two-stage design, and J1/J3P for the joint design. Under the joint DGP, GJR is a misspecified volatility filter.

| Simulated truth | M3 − M1, log | M3 − M1, 99% FZ0 | J3P − J1, log |
|---|---:|---:|---:|
| Constant ν | +0.00095 [+0.00065, +0.00124] | +0.00208 [+0.00120, +0.00297] | −0.00002 [−0.00007, +0.00004] |
| Score-driven ν, (A, B) = (0.5, 0.95) | +0.00208 [+0.00164, +0.00251] | +0.00259 [+0.00139, +0.00379] | +0.00028 [+0.00016, +0.00039] |

All four predeclared expectations are met, and the first row reproduces the paper's empirical signature with nothing but volatility misspecification. When the true tail thickness is constant, two-stage GAS improves the log score and worsens 99% FZ0, as it does on the 483 stocks. The pooled two-stage GAS coefficients are large (median a = 0.59), yet there are no shape dynamics to find. The pooled joint model finds none: its (A, B) is (0, 0) in the median replication. When shape truly moves, the joint model detects it, and the two-stage design overstates it about sevenfold. One deviation is recorded. A coding error in the simulation's two-stage branch produced impossible first-run results, in which M3 lost to its nested constant model in-sample. It was fixed and all replications were rerun with the same seeds; the empirical pipelines were not affected.

[Simulation protocol](../expansion/PROTOCOL-sim.md) · [Simulation results](../expansion/sim-mechanism-v1/RESULTS-sim.md)

## Appendix F. Cross-asset and European confirmation

### F.1 Cross-asset test

To see whether the US single-stock results extend across instruments, the study froze a cross-asset protocol before downloading any data (`expansion/PROTOCOL-v4.md`). None of its instruments had entered any earlier analysis, so all of its test years are confirmatory.

**Design.** The universe has 67 instruments:

- 31 country and regional equity ETFs;
- 10 bond ETFs;
- 12 commodity ETFs;
- 8 currency ETFs;
- 4 REIT ETFs;
- Bitcoin and Ethereum.

Apart from the two cryptocurrencies, all are US-listed and USD-denominated. The design is otherwise unchanged: test years 2001–2026, 1,000-session training windows, the same models (M0–M6, J1–J5, J3P), and the v2 degenerate-forecast screen applied before scoring. The screen excluded three instrument-years (MBB 2021, 2023 and 2024). The panel covers 1,282 instrument-years, and all stages finished without failures.

| All years, GJR set | Estimate [95%] | Bonferroni [98.75%] | Verdict |
|---|---:|---:|---|
| X1: GAS − fixed, log score | +0.00088 [+0.00059, +0.00125] | [+0.00052, +0.00134] | supported |
| X2: GAS − fixed, 99% FZ0 (GAS worse if > 0) | −0.00073 [−0.00455, +0.00171] | [−0.00630, +0.00215] | not supported |
| X3: attenuation D, log score | +0.00179 [+0.00131, +0.00237] | [+0.00120, +0.00253] | supported |
| X4: joint-filter effect F, log score | +0.00090 [+0.00062, +0.00127] | [+0.00054, +0.00136] | supported |

**Cross-asset estimates.**

- **Density gain (X1).** GAS still improves the log score, but by less than a quarter of the stock-level gain.
- **Joint-filter attenuation (X3, X4).** F is 103% of M3 − M1. The pooled joint estimate J3P − J1 is −0.00002, with a 95% interval [−0.00005, +0.0000006] that spans zero. The pooled joint (A, B) is exactly zero in 19 of 26 years. These estimates apply to the model tested.
- **Tail penalty (X2).** The pooled estimate leaves the 99% effect uncertain. Country equity ETFs behave like single stocks: +0.0016 [+0.0001, +0.0033]. Bonds, currencies and crypto lean the other way, and crypto is significantly so: −0.0105 [−0.0159, −0.0052]. These class results are descriptive, with as few as two instruments per class.

This cross-asset result suggests the 99% penalty varies by asset class. The aggregate estimate leaves its direction uncertain, while joint-filter attenuation appears across several classes. In every class where GAS significantly improves the density (country equity, bonds, currencies, crypto), joint filtering absorbs that gain. In commodities and real estate there is no significant gain to absorb. At the 1% tail, conditional EVT is the only model left in the cross-asset 90% Model Confidence Set over all years. For stocks it also ranks first over all years (`expansion/cross-asset-v1/`).

### F.2 European single stocks

The protocol was frozen before download. The completed markets are the United Kingdom, Germany, France, Switzerland, the Netherlands, Spain and Italy. Together they contribute 278 stocks and 5,101 matched stock-years across the 2001–2026 test window. Sweden, Japan, Australia and Hong Kong missed the original run cutoff and were run later under a recorded deviation (F.3); the seven-market record above is unchanged. Current index membership introduces survivorship bias. The protocol records the UK dividend-unit correction and missing market-years from early run failures.

The primary comparison uses matched GJR stock-days with forecasts from M1, M3, J1, J3 and J3P. It averages paired scores by date over the union of local calendars. Intervals use a 20-session circular block bootstrap. Higher log score is better, and higher 99% FZ0 is worse. D is the log-score attenuation when moving from two-stage pooled shape to joint per-stock fitting, and F is the attenuation when both designs pool the shape coefficients.

| Hypothesis | Estimate [95% interval] | Bonferroni [98.75%] | Verdict |
|---|---:|---:|---|
| I1 · M3 − M1, log score | +0.00420 [+0.00375, +0.00466] | [+0.00364, +0.00482] | Supported |
| I2 · M3 − M1, 99% FZ0 | +0.00353 [+0.00191, +0.00559] | [+0.00164, +0.00649] | Supported |
| I3 · D, log score | +0.00571 [+0.00493, +0.00652] | [+0.00466, +0.00668] | Supported |
| I4 · F, log score | +0.00360 [+0.00323, +0.00397] | [+0.00313, +0.00412] | Supported |

The density gain and the 99% loss replicate in the pooled European sample. Joint filtering absorbs about 86% of the two-stage density gain. The remaining pooled joint log-score gain is +0.00060 [+0.00045, +0.00075]. Individual market estimates are descriptive. [Protocol](../expansion/PROTOCOL-v5.md) · [Results and coverage](../expansion/intl-v1/RESULTS-v5.md)

### F.3 Asia-Pacific single stocks and Sweden

Deviation 3 of the v5 protocol was recorded before any Swedish, Japanese, Australian or Hong Kong price was downloaded. The four markets run with the unchanged v5 pipeline. Hypotheses A1–A4 are I1–I4 computed on Japan, Australia and Hong Kong pooled, with the same estimator, calendar rule, bootstrap and seed. The panel has 453 stocks (Japan 219, Australia 157, Hong Kong 77) and 6,820 matched stock-years. Early years with too few eligible stocks failed and are logged, never replaced: 2001–2003 in Japan and Hong Kong, 2001–2002 in Australia, and 2004–2006 in Hong Kong, where the pooled shape fit did not converge on a thin panel.

| Hypothesis | Estimate [95% interval] | Bonferroni [98.75%] | Verdict |
|---|---:|---:|---|
| A1 · M3 − M1, log score | +0.00337 [+0.00298, +0.00380] | [+0.00289, +0.00394] | Supported |
| A2 · M3 − M1, 99% FZ0 | +0.00260 [+0.00126, +0.00389] | [+0.00089, +0.00424] | Supported |
| A3 · D, log score | +0.00559 [+0.00488, +0.00645] | [+0.00468, +0.00670] | Supported |
| A4 · F, log score | +0.00312 [+0.00276, +0.00351] | [+0.00264, +0.00364] | Supported |

Joint filtering absorbs about 93% of the two-stage density gain, and the remaining pooled joint gain is +0.00025 [+0.00016, +0.00036]. Each of the three markets shows a positive density gain and a positive 99% FZ0 penalty with intervals above zero. Sweden alone (26 stocks) gives +0.00305 in log score and +0.00561 in 99% FZ0. All eleven markets pooled give +0.00395 [+0.00356, +0.00435] and +0.00317 [+0.00191, +0.00463]. These splits are descriptive. [Results and coverage](../expansion/intl-v1/extension/RESULTS-extension.md)

## Appendix G. Regulatory-style backtests and Greek stocks

### G.1 Retrospective backtests and capital proxy

Part A describes forecasts whose scores had already been inspected. The evaluation uses Kupiec and Christoffersen coverage tests for 99% VaR, Basel-style traffic-light zones adjusted for the number of sessions in each instrument-year, and the Acerbi–Szekely Z2 test for 97.5% ES. The illustrative capital proxy multiplies mean absolute 99% VaR by a base multiplier plus a surcharge derived from the same year's breaches. It is an ex post measure. Paired capital intervals resample whole test years.

All four models exceed the 1% VaR breach target in the US, pooled European and pooled ETF/crypto panels. For US M1 versus M3, the breach rate rises from 1.22% to 1.24%, and the share of red-zone stock-years rises from 1.7% to 1.8%. In Europe the breach rates are 1.18% and 1.19%. In Greece the two GJR models are below target (0.96% and 0.97%), and in the crypto-only subset both joint models are below target (0.88% each).

The retrospective capital comparison shows small differences for the two GJR forecasts. In the US, M3 − M1 is −0.0178 percentage points of position value (95% interval [−0.0356, −0.0014]), or −0.11% relative to M1 capital. In Europe it is −0.0228 percentage points [−0.0499, −0.0009], or −0.16% relative to M1 capital. These small decreases coexist with slightly higher breach rates. [Protocol](../expansion/PROTOCOL-v6.md) · [Backtests and capital tables](../expansion/v6/RESULTS-v6.md)

### G.2 Greek single stocks

Part B applies the predeclared v5 tests separately to 19 Greek stocks and 264 stock-years. The Greek universe was frozen before download, uses current constituents, and has low power for the tail comparison.

| Hypothesis | Estimate [95% interval] | Bonferroni [98.75%] | Verdict |
|---|---:|---:|---|
| G1 · M3 − M1, log score | +0.00242 [+0.00126, +0.00376] | [+0.00091, +0.00413] | Supported |
| G2 · M3 − M1, 99% FZ0 | −0.00139 [−0.00642, +0.00299] | [−0.00784, +0.00386] | Inconclusive |
| G3 · D, log score | +0.00334 [+0.00191, +0.00491] | [+0.00154, +0.00532] | Supported |
| G4 · F, log score | +0.00366 [+0.00251, +0.00498] | [+0.00224, +0.00536] | Supported |

The G2 point estimate favors GAS, and the interval admits both an improvement and a penalty. With joint filtering and pooled coefficients, the log-score difference J3P − J1 is −0.00124 [−0.00175, −0.00074]. [Greek results and coverage](../expansion/v6/RESULTS-v6-greece.md)

## Appendix H. Portfolio comparisons

### H.1 Rolling-origin portfolio

For 223 grid dates, equal-weight portfolio VaR/ES was simulated from each model under a Gaussian copula fitted on the training window, with 40,000 common draws per date in each of two banks. The predeclared rule calls a difference only when precision gates pass on at least 90% of records. That rule is not met at 99%: the VaR/ES standard-error gate fails on 108–122 of 223 records per model and bank. So no portfolio difference is claimed. Descriptively:
- before 2013, GAS minus fixed 99% FZ0 is −0.0003 and −0.0002 in the two banks (MC SE 0.0010–0.0013);
- J1 minus M1 is −0.009 and −0.011 (MC SE 0.0015);
- after 2013, the joint models are much worse (J1 minus M1 about +0.21).

Every model under-covers the portfolio, with 4–5 breaches of the 99% VaR on 223 dates and 9–10 of the 97.5% VaR. This leaves the role of the static dependence layer open.

### H.2 Discovery portfolio pilot

To check whether stock-level differences survive aggregation, we simulated an equal-weight portfolio of the ten stocks on 20 predeclared dates: the first evaluation session and every 80th thereafter. One Gaussian copula was estimated from validation-period fixed-shape PITs, shrunk 10% toward the identity, and frozen across all marginal models and dates. Draws are common across models within a date. Two independent seed banks of 32 × 10,000 draws give 320,000 draws per bank, and Monte Carlo precision gates were set in advance.

All 480 individual VaR/ES precision records passed their gates. GAS minus fixed portfolio FZ0 was −0.0054 (Monte Carlo SE 0.0039) and −0.0004 (0.0063) at 99% in the two banks. At 97.5% it was −0.0004 (0.0015) and −0.0009 (0.0017). Both are within simulation error of zero, and the 99% bank-2 comparison missed its predeclared 0.005 precision gate. One date, November 26, 2021, was a 99% VaR breach with a −2.49% portfolio return. It accounts for almost all of the 99% simulation error and the difference between banks. Gaussian (+0.39) and rolling-t (+0.15 to +0.17) were clearly worse than fixed t at 99%. Twenty dates cannot rank portfolio models. The portfolio comparison is inconclusive under this frozen dependence model.

## Appendix I. Volatility information and tail training

### I.1 Range-based volatility

The range regressor is $\mathrm{PK}_{t}=100^2\,\ln(H_t/L_t)^2/(4\ln 2)$, rescaled to the return variance of each stock on training days because it omits the overnight move. The conditional variance is $\sigma_t^2=\omega+(\alpha+\gamma\,\mathbf 1\{\varepsilon_{t-1}<0\})\varepsilon_{t-1}^2+\beta\sigma_{t-1}^2+\delta\,\mathrm{PK}_{t-1}$. Days with a missing or inconsistent quote, or with equal high and low, use separate coefficients. The share of usable days is 91% in Brazil, 83% in the United Kingdom, 82% in Australia and above 95% elsewhere. The log range is limited to between 0.1 and 10 times its trailing 250-session median, which affects at most 0.24% of stock-days in any panel. Adjusted-close returns rebuilt from the same files match the returns used elsewhere in the paper.

| 99% FZ0 difference | Range-based minus GJR scale | GAS minus fixed, GJR scale | GAS minus fixed, range-based scale |
|---|---:|---:|---:|
| United States | −0.03839 [−0.05030, −0.02902] | +0.00515 [+0.00375, +0.00675] | +0.00154 [+0.00085, +0.00233] |
| United Kingdom | −0.01745 [−0.03084, −0.00630] | +0.00218 [+0.00009, +0.00392] | +0.00222 [+0.00068, +0.00362] |
| Germany | −0.02750 [−0.04224, −0.01506] | +0.00343 [+0.00162, +0.00531] | +0.00118 [+0.00002, +0.00246] |
| France | −0.02369 [−0.03999, −0.01063] | +0.00280 [+0.00159, +0.00409] | +0.00117 [+0.00036, +0.00201] |
| Switzerland | −0.03061 [−0.04794, −0.01396] | +0.00505 [+0.00174, +0.00885] | +0.00164 [−0.00052, +0.00405] |
| Netherlands | −0.03438 [−0.04932, −0.01992] | +0.00505 [+0.00283, +0.00733] | +0.00157 [+0.00044, +0.00276] |
| Spain | +0.00291 [−0.03343, +0.04982] | +0.01720 [−0.00005, +0.04858] | +0.00246 [−0.00140, +0.00899] |
| Italy | −0.04104 [−0.05781, −0.02583] | +0.00339 [+0.00144, +0.00582] | +0.00032 [−0.00033, +0.00107] |
| Sweden | −0.03030 [−0.04838, −0.01360] | +0.00561 [+0.00262, +0.00892] | +0.00180 [+0.00020, +0.00385] |
| Japan | −0.01418 [−0.02729, −0.00078] | +0.00355 [+0.00160, +0.00514] | +0.00212 [+0.00039, +0.00357] |
| Australia | −0.03310 [−0.05467, −0.01824] | +0.00241 [+0.00080, +0.00412] | +0.00046 [−0.00046, +0.00127] |
| Hong Kong | −0.02029 [−0.03085, −0.01043] | +0.00202 [+0.00089, +0.00332] | +0.00093 [+0.00023, +0.00173] |
| Greece | −0.02039 [−0.04019, +0.00206] | −0.00139 [−0.00642, +0.00299] | −0.00011 [−0.00334, +0.00287] |
| Canada | −0.03874 [−0.05459, −0.02539] | +0.00296 [+0.00160, +0.00462] | +0.00169 [+0.00085, +0.00263] |
| India | −0.01934 [−0.03723, +0.00414] | −0.00145 [−0.00558, +0.00158] | −0.00180 [−0.00529, +0.00088] |
| South Korea | −0.03218 [−0.04320, −0.02321] | −0.00035 [−0.00132, +0.00056] | +0.00019 [−0.00026, +0.00062] |
| Brazil | −0.03171 [−0.04653, −0.02005] | −0.00442 [−0.01361, +0.00169] | −0.00634 [−0.01679, +0.00030] |

The intervals by market are descriptive. At 97.5% the range improves FZ0 by a similar amount, while the effect of GAS is small on either scale and its change is not robust to market weighting. Of 29,782 stock-year fits, 1,412 were flagged by the optimizer. A second optimizer applied to 180 of the fits improved the mean training likelihood by a median of zero among unflagged fits (largest case 0.0033 per day) and by at most 0.0007 per day among the seven flagged ones. The predeclared rule for calling the tail cost removed is met by a narrow margin, but since the remaining cost excludes zero we describe it as reduced. [Results](../expansion/range/RESULTS-range.md)

### I.2 Training shape on the tail loss

Fitting the shape parameter to FZ0 instead of the likelihood is a natural response to the conflict between the two scores. In US development data for 2013–2026 it lowered 99% FZ0 by about 0.009. The predeclared confirmation on 379 stocks in Canada, India, South Korea and Brazil gave +0.00259 [−0.00718, +0.01406] for fixed shape trained on the 99% loss and +0.00768 [−0.00115, +0.01887] for dynamic shape trained on the 97.5% loss, so neither hypothesis is supported. [Confirmatory results](../expansion/v7/v7-confirm/RESULTS.md)

A more restricted version shifts all stocks' fixed shape parameters by one common amount per market-year, chosen on the training tail loss. On the range-based scale it changes 99% FZ0 by −0.00223 [−0.00349, −0.00110] in the pooled sample. The gain comes entirely from 2011 onward and disappears when the 1% most favorable dates are removed, so we treat it as suggestive. In the 2021–2026 US sample with implied volatility, the same one-parameter shift is not distinguishable at 99% from a recurrent neural network trained on the same loss (network minus shift +0.00045 [−0.00313, +0.00465]). [Tail-training comparison](../expansion/tailfix/RESULTS-tailfix.md)

## References

- Blazsek, S., & Monteros, L. A. (2017). Dynamic conditional score models of degrees of freedom: filtering with score-driven heavy tails. *Applied Economics*, 49(53), 5426–5440. <https://doi.org/10.1080/00036846.2017.1307935>
- Bollerslev, T. (1987). A conditionally heteroskedastic time series model for speculative prices and rates of return. *Review of Economics and Statistics*, 69(3), 542–547. <https://doi.org/10.2307/1925546>
- Christoffersen, P. F. (1998). Evaluating interval forecasts. *International Economic Review*, 39(4), 841–862. <https://doi.org/10.2307/2527341>
- Creal, D., Koopman, S. J., & Lucas, A. (2013). Generalized autoregressive score models with applications. *Journal of Applied Econometrics*, 28(5), 777–795. <https://doi.org/10.1002/jae.1279>
- Diebold, F. X., Gunther, T. A., & Tay, A. S. (1998). Evaluating density forecasts with applications to financial risk management. *International Economic Review*, 39(4), 863–883. <https://doi.org/10.2307/2527342>
- Diebold, F. X., & Mariano, R. S. (1995). Comparing predictive accuracy. *Journal of Business & Economic Statistics*, 13(3), 253–263. <https://doi.org/10.1080/07350015.1995.10524599>
- Hansen, B. E. (1994). Autoregressive conditional density estimation. *International Economic Review*, 35(3), 705–730. <https://doi.org/10.2307/2527081>
- Hansen, P. R., Lunde, A., & Nason, J. M. (2011). The model confidence set. *Econometrica*, 79(2), 453–497. <https://doi.org/10.3982/ECTA5771>
- Harvey, A. C. (2013). *Dynamic models for volatility and heavy tails: With applications to financial and economic time series*. Cambridge University Press. <https://doi.org/10.1017/CBO9781139540933>
- Kupiec, P. H. (1995). Techniques for verifying the accuracy of risk measurement models. *Journal of Derivatives*, 3(2), 73–84. <https://doi.org/10.3905/jod.1995.407942>
- McNeil, A. J., & Frey, R. (2000). Estimation of tail-related risk measures for heteroscedastic financial time series: an extreme value approach. *Journal of Empirical Finance*, 7(3–4), 271–300. <https://doi.org/10.1016/S0927-5398(00)00012-8>
- Parkinson, M. (1980). The extreme value method for estimating the variance of the rate of return. *Journal of Business*, 53(1), 61–65. <https://doi.org/10.1086/296071>
- Patton, A. J., Ziegel, J. F., & Chen, R. (2019). Dynamic semiparametric models for expected shortfall (and Value-at-Risk). *Journal of Econometrics*, 211(2), 388–413. <https://doi.org/10.1016/j.jeconom.2018.10.008>
- Salinas, D., Flunkert, V., Gasthaus, J., & Januschowski, T. (2020). DeepAR: Probabilistic forecasting with autoregressive recurrent networks. *International Journal of Forecasting*, 36(3), 1181–1191. <https://doi.org/10.1016/j.ijforecast.2019.07.001>
