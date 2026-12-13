# Better densities, worse tails

Updating Student-t tail shape improved one-day density forecasts and worsened 99% joint VaR/ES loss in the main US, European and Asia-Pacific equity tests. Joint scale–shape filtering with pooled update coefficients left a much smaller density gain.

![GAS minus fixed Student-t shape by test year, and where the density gain comes from](paper/figures/hero.png)

📄 [Working paper (PDF)](paper/manuscript.pdf) · [Markdown](paper/manuscript.md) · [Frozen protocols](expansion/) · [US results tables](expansion/long-v1/)

## What the tests show

| Predeclared test, GAS minus fixed | Log score [95% interval] | 99% FZ0 [95% interval] |
|---|---:|---:|
| US, 1995–2012 | +0.00389 [+0.00346, +0.00431] | +0.00438 [+0.00295, +0.00596] |
| Europe, 2001–2026 | +0.00420 [+0.00375, +0.00466] | +0.00353 [+0.00191, +0.00559] |
| Asia-Pacific, 2001–2026 | +0.00337 [+0.00298, +0.00380] | +0.00260 [+0.00126, +0.00389] |

Higher log score means a better density forecast. Higher FZ0 means worse joint VaR/ES performance. The European and Asia-Pacific contrasts also retain positive intervals after the prespecified Bonferroni adjustment. [US estimates](expansion/long-v1/summary.csv) · [European estimates](expansion/intl-v1/contrasts-v5.csv) · [Asia-Pacific estimates](expansion/intl-v1/extension/RESULTS-extension.md)

- **Volatility filtering matters.** With pooled shape coefficients in both designs, joint filtering reduces the estimated density gain from dynamic shape by about 94% in the retrospective US follow-up, 86% in the predeclared European test and 93% in the predeclared Asia-Pacific test. The attenuation describes the models tested. [US pooled comparison](expansion/long-v1/v3/pooled/RESULTS-pooled.md) · [European comparison](expansion/intl-v1/RESULTS-v5.md)
- **Calibration and capital move little when shape changes.** US GJR breaches rise from 1.22% to 1.24% against a 1% target. The illustrative ex post capital proxy falls by 0.11% relative to fixed shape. [Retrospective backtests](expansion/v6/RESULTS-v6.md)
- **The tail result has limits.** The pooled cross-asset and separate Greek tests leave the 99% effect uncertain. The Greek panel has 19 stocks and 264 stock-years. [Cross-asset results](expansion/cross-asset-v1/v4/RESULTS-v4.md) · [Greek results](expansion/v6/RESULTS-v6-greece.md)

## Results by market

Across 16 equity markets, log scores improved in all 16. The 99% VaR/ES loss rose in 13, with 95% intervals entirely above zero in 12. This descriptive comparison covers 1,602 market-specific equity symbols and 7,347,944 matched stock-days. It combines several studies and includes retrospective observations. The separate Greek test is reported above.

[Market estimates](docs/market-results.csv) · [Sample definitions and verification](docs/checks.md)

## How to verify the evidence

- The [frozen protocols](expansion/) record the test criteria and deviations. The US tests use dates that were new to the project, subject to the logged smoke test. The European protocol was frozen before download. The US pooled follow-up and the regulatory-style backtests are retrospective.
- The two-stage shape comparisons share the same mean and scale forecasts. Date-block intervals preserve the dependence across stocks on each date. The [methods appendix](paper/manuscript.md#appendix-a-forecast-specifications-and-evaluation) describes the numerical checks.
- Supporting work covers simulations, volatility refitting, alternative shape rules, and portfolio precision. The [reproduction guide](docs/reproducibility.md) describes the committed summaries and local scoring archive.

## Repository map

| Path | Contents |
|---|---|
| `paper/` | Working paper (`manuscript.md`, rendered `manuscript.pdf`), headline figure |
| `expansion/` | Frozen expansion protocols, rolling-origin pipeline, joint model, cross-asset and international results, and regulatory-style backtests |
| `R/`, `python/` | Core 10-stock study: volatility filters, ν models, scoring, EVT, EGARCH, portfolio; independent validation |
| `transfer/` | Frozen 61-stock replay and monthly volatility attribution |
| `tests/` | Numerical tests: derivatives, densities, VaR/ES quadrature, parameter recovery |
| `docs/` | Model specifications, results tables, limitations, provenance, reproducibility |
| `scripts/` | Price download (`fetch_prices.py`), figures, paper build, release build |

## Reproduce

```powershell
python scripts/check_results.py      # check headline tables using the Python standard library
python scripts/volatility_exhibit.py   # 61-stock exhibit from tracked summaries (byte-identical)
python scripts/hero_figure.py          # headline figure from tracked summaries
python scripts/build_paper.py          # manuscript.md -> HTML/PDF (needs Markdown, pypdf, reportlab, Edge or Chrome and KaTeX access)
Rscript --vanilla tests/test_shape.R   # numerical checks (~2 s)
```

Prices come from Yahoo Finance and are **not redistributed**. `scripts/fetch_prices.py` rebuilds them, and full re-estimation is described in `docs/reproducibility.md`. Tools: R 4.6 (`rugarch`, `data.table`, `Rcpp`; `torch` for the LSTM) and Python 3.12.

## Limitations

The stock panels use current constituents and automated intake screens. Survivorship and revised historical prices limit generalization. The predeclared tests extend coverage to previously unscored dates or instruments, subject to the logged deviations. A prospective test remains open. See [the paper’s scope and conclusion](paper/manuscript.md#6-scope-and-conclusion) and [the limitations notes](docs/limitations.md).

## Related work

A companion study asks when updating *dependence* (copulas and factor models) improves portfolio VaR/ES, over 47 securities and 2,513 dates. It is outside the scope of this repository.

## Rights

Code is released under the [MIT licence](LICENSE), © 2026 Antonios Karkantzelis. Market data and other third-party materials remain subject to their providers' terms.
