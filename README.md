# Better densities, worse tails

[![Verify research results](https://github.com/tonykark1/dynamic-tail-shape/actions/workflows/verify.yml/badge.svg)](https://github.com/tonykark1/dynamic-tail-shape/actions/workflows/verify.yml) [![coverage](https://img.shields.io/endpoint?url=https://raw.githubusercontent.com/tonykark1/dynamic-tail-shape/main/docs/coverage.json)](scripts/coverage.R) [![licence: MIT](https://img.shields.io/badge/licence-MIT-blue.svg)](LICENSE)

Updating Student-t tail shape improved one-day density forecasts and worsened 99% joint VaR/ES loss in the main US, European and Asia-Pacific equity tests. Joint scale–shape filtering with pooled update coefficients left a much smaller density gain.

![GAS minus fixed Student-t shape by test year, and where the density gain comes from](paper/figures/hero.png)

📄 [Working paper (PDF)](paper/manuscript.pdf) · [Markdown](paper/manuscript.md) · [Frozen protocols](expansion/) · [US results tables](expansion/long-v1/)

## Model card

| | |
|---|---|
| **Purpose** | Test when updating Student-t tail shape (fixed, GAS-updated, or jointly filtered with scale) improves one-day equity VaR/ES forecasts, and where any density gain comes from. |
| **Intended use** | Research evidence and a reproducible benchmark for model validators and researchers, and reference code for GAS shape filtering and FZ0 scoring. |
| **Out of scope** | Production VaR/ES or regulatory capital (capital figures are ex post proxies), trading signals, horizons beyond one day (retrospective checks only), and portfolio aggregation (descriptive only). |
| **Data** | Daily Yahoo Finance adjusted closes, not redistributed: current constituents of US, European, Asia-Pacific and other equity indices, plus ETFs and crypto. Rolling 1,000-day training windows with yearly origins. |
| **Key assumptions** | Two-stage design: GJR-GARCH(1,1) or EWMA volatility first, then a unit-variance Student-t shape on standardized residuals. GAS coefficients (A, B) are pooled per panel-year, and parameters are frozen through each test year. |
| **Known weaknesses** | Survivorship bias (F9). Every model over-breaches at 99% (F8). Some results are retrospective (F10), and some pooled claims depend on weighting (F7). GJR estimates depend on the fitting package when the likelihood is flat (F11). |
| **Headline metrics** | US 1995–2012, GAS minus fixed: log score +0.00389 [+0.00346, +0.00431], 99% FZ0 +0.00438 [+0.00295, +0.00596] (worse). Joint filtering removes 86–94% of the density gain. [Tests](#what-the-tests-show) · [findings](#validation-findings) |

## Quick start

Fit a fixed and a GAS-updated Student-t shape on simulated returns, then score both on held-out days. Needs only base R and runs in about a second. The true shape is constant here, so GAS has nothing to find.

```r
source("R/shape.R")                                   # Student-t density, GAS shape filter, VaR/ES scoring
set.seed(1)
n <- 1500; p <- 10; train <- 1:1000; test <- 1001:n
z <- matrix(rt(n * p, df = 5) * sqrt(3 / 5), n, p)    # unit-variance t(5): the true shape is constant
nu <- constant(z[train, ])                            # fixed shape per series, by maximum likelihood
ab <- fitgas(z[train, ], eta(nu))                     # pooled GAS update coefficients (A, B)
mu <- matrix(0, n, p); sig <- matrix(1, n, p)         # mean and volatility known here
fixed <- evaluate(z, mu, sig, matrix(nu, n, p, byrow = TRUE), test)
dyn <- evaluate(z, mu, sig, gas(z, eta(nu), ab[1], ab[2]), test)
cat(sprintf("Fitted nu (median): %.2f   GAS (A, B): %.3f, %.3f\n", median(nu), ab[1], ab[2]))
cat(sprintf("Log score, GAS - fixed: %+.5f   (higher is better)\n", mean(dyn$log_density - fixed$log_density)))
cat(sprintf("99%% FZ0,   GAS - fixed: %+.5f   (lower is better)\n", mean(dyn$fz99 - fixed$fz99)))
cat(sprintf("99%% breach rate: fixed %.2f%%, GAS %.2f%%\n", 100 * mean(fixed$hit99), 100 * mean(dyn$hit99)))
```

Output of `Rscript --vanilla scripts/quickstart.R` (R 4.6.1):

```text
Fitted nu (median): 5.32   GAS (A, B): 0.493, 0.173
Log score, GAS - fixed: -0.00027   (higher is better)
99% FZ0,   GAS - fixed: +0.00073   (lower is better)
99% breach rate: fixed 1.06%, GAS 1.08%
```

## What the tests show

| Predeclared test, GAS minus fixed | Log score [95% interval] | 99% FZ0 [95% interval] |
|---|---:|---:|
| US, 1995–2012 | +0.00389 [+0.00346, +0.00431] | +0.00438 [+0.00295, +0.00596] |
| Europe, 2001–2026 | +0.00420 [+0.00375, +0.00466] | +0.00353 [+0.00191, +0.00559] |
| Asia-Pacific, 2001–2026 | +0.00337 [+0.00298, +0.00380] | +0.00260 [+0.00126, +0.00389] |

Higher log score means a better density forecast. Higher FZ0 means worse joint VaR/ES performance. The European and Asia-Pacific contrasts also retain positive intervals after the prespecified Bonferroni adjustment. [US estimates](expansion/long-v1/summary.csv) · [European estimates](expansion/intl-v1/contrasts-v5.csv) · [Asia-Pacific estimates](expansion/intl-v1/extension/RESULTS-extension.md)

- **Volatility filtering matters.** With pooled shape coefficients in both designs, joint filtering reduces the estimated density gain from dynamic shape by about 94% in the retrospective US follow-up, 86% in the predeclared European test and 93% in the predeclared Asia-Pacific test. The attenuation describes the models tested. [US pooled comparison](expansion/long-v1/v3/pooled/RESULTS-pooled.md) · [European comparison](expansion/intl-v1/RESULTS-v5.md)
- **Better volatility shrinks the tail cost.** Adding the daily high–low range to the volatility model lowers 99% FZ0 by 0.02948 across 17 markets, about nine times the shape effect. On that scale the tail cost of dynamic shape falls from +0.00337 to +0.00108. This comparison is retrospective. [Range results](expansion/range/RESULTS-range.md)
- **Training shape on the tail loss did not carry over to new markets.** It helped in US development data and failed its predeclared test in Canada, India, South Korea and Brazil. [Confirmatory results](expansion/v7/v7-confirm/RESULTS.md)
- **Calibration and capital move little when shape changes.** US GJR breaches rise from 1.22% to 1.24% against a 1% target. The illustrative ex post capital proxy falls by 0.11% relative to fixed shape. [Retrospective backtests](expansion/v6/RESULTS-v6.md)
- **The tail result has limits.** The pooled cross-asset and separate Greek tests leave the 99% effect uncertain. The Greek panel has 19 stocks and 264 stock-years. [Cross-asset results](expansion/cross-asset-v1/v4/RESULTS-v4.md) · [Greek results](expansion/v6/RESULTS-v6-greece.md)

## Results by market

Across 16 equity markets, log scores improved in all 16. The 99% VaR/ES loss rose in 13, with 95% intervals entirely above zero in 12. This descriptive comparison covers 1,602 market-specific equity symbols and 7,347,944 matched stock-days. It combines several studies and includes retrospective observations. The separate Greek test is reported above.

[Market estimates](docs/market-results.csv) · [Sample definitions and verification](docs/checks.md)

![Scorecard: GAS against fixed Student-t by market group and loss](presentation/scorecard.png)

The scorecard, a per-market forest plot, the rolling advantage over time, a loss-difference consistency table, a comparison with volatility information and the simulation decomposition are collected in [Presentation exhibits](docs/presentation.md). They use the 17-market v8 panel (1,621 symbols, 7,413,289 matched stock-days, including Greece).

## How to verify the evidence

- The [frozen protocols](expansion/) record the test criteria and deviations. The US tests use dates that were new to the project, subject to the logged smoke test. The European protocol was frozen before download. The US pooled follow-up and the regulatory-style backtests are retrospective.
- The two-stage shape comparisons share the same mean and scale forecasts. Date-block intervals preserve the dependence across stocks on each date. The [methods appendix](paper/manuscript.md#appendix-a-forecast-specifications-and-evaluation) describes the numerical checks.
- Supporting work covers simulations, volatility refitting, alternative shape rules, and portfolio precision. The [reproduction guide](docs/reproducibility.md) describes the committed summaries and local scoring archive.

## Independent cross-check

The pipeline fits GJR-GARCH(1,1) with Student-t innovations in `rugarch` and scores VaR/ES with `R/shape.R`. [`scripts/crosscheck_arch.py`](scripts/crosscheck_arch.py) refits the same model with the Python `arch` package (9.0.0) and scores fixed-shape 99% VaR/ES and FZ0 with `scipy`, sharing no code with the pipeline. It uses five US stocks, with 1,000 training days before 2023 and the 2023 test year. [`scripts/crosscheck_pipeline.R`](scripts/crosscheck_pipeline.R) produces the pipeline side. Both need the local price panel from `scripts/fetch_prices.py`. The saved result is [`crosscheck/comparison.csv`](crosscheck/comparison.csv).

| Stock | GJR β, rugarch / arch | Mean abs. σ difference | Fixed ν, rugarch / arch | 99% FZ0, pipeline / arch | Difference |
|---|---:|---:|---:|---:|---:|
| AAPL | 0.8460 / 0.8463 | 0.06% | 6.88 / 6.91 | 1.47066 / 1.47065 | −0.00001 |
| MSFT | 0.8582 / 0.8583 | 0.06% | 6.55 / 6.63 | 1.47410 / 1.47350 | −0.00060 |
| JPM | 0.8692 / 0.9035 | 3.09% | 6.91 / 7.17 | 1.36113 / 1.39150 | +0.03038 |
| XOM | 0.9034 / 0.9193 | 1.65% | 8.51 / 8.89 | 1.64125 / 1.62248 | −0.01877 |
| PFE | 0.8391 / 0.8374 | 0.11% | 5.01 / 5.03 | 1.78764 / 1.78876 | +0.00113 |
| Mean | | | | 1.54696 / 1.54938 | +0.00242 |

Given the pipeline's own mean, volatility path and ν, the `scipy` scoring reproduces the pipeline's 99% FZ0 to within 1.4 × 10⁻¹⁴, so the VaR/ES and loss code agree. The GJR fits agree for AAPL, MSFT and PFE. For JPM and XOM they do not: β differs by 0.034 and 0.016, the test-year volatility paths differ by 3.1% and 1.7% on average (15.5% at most), and 99% FZ0 differs by +0.030 and −0.019. Neither package is stuck short of an optimum. Each rates its own estimates higher under its own likelihood (rugarch: JPM −1913.59 against −1914.29 at the `arch` estimates, and `arch`: −1910.37 against −1910.91 at the `rugarch` estimates, with XOM alike). The packages compute the likelihood slightly differently, and on these two stocks it is flat enough in β for that to move the estimates. These per-stock differences are as large as the pooled GAS-minus-fixed contrasts. Both arms of every contrast share the same GJR fit, but this check does not test whether the contrasts would change under `arch` fits.

## Where it breaks

![Dynamic minus fixed shape at 99% FZ0 under EWMA volatility, across simulated tail processes and training lengths](expansion/phase1-v1/phase-DEFE-fz99-N50.png)

In the known-truth simulation, with 50 assets, dynamic shape loses to fixed shape at 99% in almost every cell once volatility comes from EWMA rather than a correct GJR filter. That includes processes whose true tail shape does move. The filter reads volatility error as shape movement. With correct volatility the same comparison favours dynamic shape wherever the signal is strong ([phase diagram](expansion/phase1-v1/phase-DTFT-fz99-N50.png)). Weak signals (s = 0.25) never pay. [Phase 1 results](expansion/phase1-v1/RESULTS-phase1.md)

## Repository map

| Path | Contents |
|---|---|
| `paper/` | Working paper (`manuscript.md`, rendered `manuscript.pdf`), headline figure |
| `expansion/` | Frozen expansion protocols, rolling-origin pipeline, joint model, cross-asset and international results, and regulatory-style backtests |
| `R/`, `python/` | Core 10-stock study: volatility filters, ν models, scoring, EVT, EGARCH, portfolio, independent validation |
| `transfer/` | Frozen 61-stock replay and monthly volatility attribution |
| `tests/` | Numerical tests: derivatives, densities, VaR/ES quadrature, parameter recovery |
| `docs/` | Model specifications, results tables, limitations, provenance, reproducibility |
| `scripts/` | Price download (`fetch_prices.py`), figures, presentation exhibits, paper build, release build, quick start, coverage, external cross-check |
| `presentation/` | Aggregates and figures for the presentation exhibits (`docs/presentation.md`) |
| `crosscheck/` | Saved result of the `rugarch` against `arch`/`scipy` cross-check (aggregates only) |

## Reproduce

```powershell
python scripts/check_results.py      # check headline tables using the Python standard library
python scripts/volatility_exhibit.py   # 61-stock exhibit from tracked summaries (byte-identical)
python scripts/hero_figure.py          # headline figure from tracked summaries
python scripts/build_paper.py          # manuscript.md -> HTML/PDF (needs Markdown, pypdf, reportlab, Edge or Chrome and KaTeX access)
Rscript --vanilla tests/test_shape.R   # numerical checks (~2 s)
Rscript --vanilla scripts/quickstart.R # quick start on simulated data (~1 s)
Rscript --vanilla scripts/coverage.R   # line coverage of the core model code (needs covr, data.table)
Rscript --vanilla scripts/crosscheck_pipeline.R; python scripts/crosscheck_arch.py   # external cross-check (needs the price panel, rugarch, arch, scipy)
```

Measured wall-clock times on a 24-thread Windows desktop with R 4.6.1 and Python 3.12, while other jobs ran (median of two runs):

| Step | Time |
|---|---:|
| `check_results.py` | 0.1 s |
| `quickstart.R` | 1.2 s |
| `tests/test_shape.R` | 2.0 s |
| `crosscheck_pipeline.R` (5 GJR fits) | 2.5 s |
| `crosscheck_arch.py` (5 GJR fits) | 2.4 s |
| `coverage.R` | 3.7 s |
| One GJR-GARCH-t fit, 1,000 days: `rugarch` solnp / `arch` | 0.30 s / 0.02 s |

Prices come from Yahoo Finance and are **not redistributed**. `scripts/fetch_prices.py` rebuilds them, and full re-estimation is described in `docs/reproducibility.md`. Tools: R 4.6 (`rugarch`, `data.table`, `Rcpp`, plus `torch` for the LSTM) and Python 3.12.

## Validation findings

Scope and intended use: this is a research study comparing one-day equity VaR/ES forecasting rules. It is not a production risk model, and its capital figures are ex post proxies. See [limitations](docs/limitations.md).

| ID | Area | Finding | Severity | Status | Evidence |
|---|---|---|---|---|---|
| F1 | Data | Yahoo applies UK (pence) dividends at 1/100 of their size, so UK adjusted closes were effectively price-only and the intake flag excluded almost every UK stock. | High | Fixed: UK adjusted closes rebuilt and the market rerun before any UK score was inspected | [PROTOCOL-v5, deviation 1](expansion/PROTOCOL-v5.md) |
| F2 | Data | Stale price histories (HUBB 1995–97, SW 2013–19) produced degenerate forecasts and absurd aggregates in the first US run. | High | Fixed: degenerate-forecast screen, unscreened values reported | [PROTOCOL, screen](expansion/PROTOCOL.md) · [unscreened results](expansion/long-v1/RESULTS-unscreened.md) |
| F3 | Code | The mechanism simulation applied `shape()` twice, pushing GAS forecasts to ν ≈ 60. | High | Fixed: all replications rerun, and the empirical pipelines were unaffected | [PROTOCOL-sim](expansion/PROTOCOL-sim.md) |
| F4 | Release | Per-date EWMA volatility forecasts with a fixed decay give back each absolute daily return, which would redistribute vendor data. | Medium | Fixed: EWMA forecasts excluded from the release archive | [reproducibility](docs/reproducibility.md) |
| F5 | Design | An EVT model (M6, fixed threshold) already existed when the EVT benchmark was planned. | Low | Fixed: protocol amended before scoring, M6 included in the comparison | [PROTOCOL-evt, amendment 1](expansion/PROTOCOL-evt.md) |
| F6 | Data timing | The intraday time of the option snapshots is undocumented, so a quote dated t could contain overnight news. | Medium | Mitigated: lagging IV one more day keeps 92% of the gain | [PROTOCOL-ivrv](expansion/PROTOCOL-ivrv.md) · [lag-2 check](expansion/ivrv/posthoc-lag2/RESULTS-ivrv.md) |
| F7 | Inference | Some pooled claims (tuned fixed beating ML fixed, and tuned dynamic against tuned fixed on 17 panels) change sign or lose significance when markets are weighted equally. | Medium | Mitigated: weighting stated with every pooled claim | [inference sweep](expansion/v8/inference-17/) |
| F8 | Calibration | Every model over-breaches at 99% in the pooled equity panels (about 1.1–1.3% against 1%). | Medium | Open, accepted: relative comparisons only, not a model-adequacy claim | [EVT results](expansion/evt/RESULTS-evt.md) · [backtests](expansion/v6/RESULTS-v6.md) |
| F9 | Sample | Universes are current index constituents from Yahoo Finance, so survivorship bias applies. Point-in-time membership is unavailable. | Medium | Open, accepted | [limitations](docs/limitations.md) |
| F10 | Inference | Many results are retrospective, with several looks at the same years. | Medium | Mitigated: protocols frozen before scoring, retrospective runs labelled, and confirmatory tests only on unseen dates or markets | [protocols](expansion/) |
| F11 | Estimation | Refitting GJR-GARCH-t with Python `arch` matches `rugarch` on three of five test stocks. On JPM and XOM the estimates differ (β by 0.034 and 0.016), because the two packages compute the likelihood differently and the likelihood is flat in β. | Low | Open, accepted: scoring code verified to 1e-14, contrasts not re-run under `arch` | [cross-check](#independent-cross-check) |

## Limitations

The stock panels use current constituents and automated intake screens. Survivorship and revised historical prices limit generalization. The predeclared tests extend coverage to previously unscored dates or instruments, subject to the logged deviations. A [forward test on 2027–2031 data](expansion/PROTOCOL-forward-2027.md) was frozen in December 2026 and has no results yet. See [the paper’s scope and conclusion](paper/manuscript.md#7-scope-and-conclusion) and [the limitations notes](docs/limitations.md).

## Related work

A companion study asks when updating *dependence* (copulas and factor models) improves portfolio VaR/ES, over 47 securities and 2,513 dates. It is outside the scope of this repository.

## Rights

Code is released under the [MIT licence](LICENSE), © 2026 Antonios Karkantzelis. Market data and other third-party materials remain subject to their providers' terms.
