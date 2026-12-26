# dynamic-tail-shape news

## Unreleased

- Presentation exhibits (`docs/presentation.md`): scorecard, per-market forest plot, rolling advantage with crisis periods shaded, loss-difference consistency table, shape choices against volatility information, and the Phase 1 oracle decomposition. Built from tracked aggregates by `scripts/presentation_figures.py`.
- **Range-based volatility** (17 equity markets, retrospective). Adding the lagged daily high–low range to GJR lowers 99% FZ0 by 0.02948 and cuts the 99% cost of dynamic shape from +0.00337 to +0.00108. The paper has a new Section 5 and Appendix I. [Results](expansion/range/RESULTS-range.md)
- **Option-implied volatility** (US, 2021–2026, retrospective): a pooled blend, a refitted GARCH-X, tail-trained shape and an LSTM shape on that scale. [Blend](expansion/impdens/RESULTS-impdens.md) · [GARCH-X](expansion/garchx/RESULTS-garchx.md) · [Tail training](expansion/tailfix/RESULTS-tailfix.md)
- **Forward test 2027–2031.** Protocol, stock list and code are frozen before any 2027 data exist. No results yet. [Protocol](expansion/PROTOCOL-forward-2027.md)
- **Retrained LSTM shape benchmark** (v9, exploratory in part). Retraining narrows the density gap to GAS without closing it. An LSTM on a GAS base trained on FZ0 beats GAS at 99% in US data, but the 16-market follow-up does not confirm that. [Results](expansion/v9-lstm/RESULTS.md) · [Markets](expansion/v9-lstm/markets-v9-6/RESULTS.md)
- **Horizons of 5, 10 and 22 days** (retrospective), with a post hoc regulatory add-on. [Results](expansion/horizons/RESULTS-horizons.md)
- **Hedged weekly straddles** (exploratory). Neither strategy is profitable after quoted spreads. [Results](expansion/straddle/RESULTS-straddle.md)
- **Shape filter checked against the CRAN `GAS` package.** The two agree to rounding error on 51 market-years. The same check found 13 of 420 yearly fits at a local optimum and nine vendor price errors on scored days. Neither changes a conclusion. [Results](docs/crosscheck-gas.md)
- **Forward test addenda, before any 2027 data exist.** Addendum 1 records the software versions. Addendum 2 fixes a price-error rule for test days. [Protocol](expansion/PROTOCOL-forward-2027.md)
- The paper build now waits for a fresh PDF and stops if none is produced.

## 0.1.0 (2026-12-15)

First tagged release of the working paper, code and aggregate evidence.

- **Core study.** Fixed against GAS-updated Student-t shape for one-day VaR/ES, scored by log score and FZ0 at 97.5% and 99%.
- **Predeclared tests.**
  - US: 483 stocks, 1995–2012 confirmatory years.
  - Europe and Asia-Pacific: 11 markets.
  - ETFs and crypto.
  - Greece.
- **Joint scale–shape filtering** with pooled update coefficients (v3.1), and the attenuation of the density gain.
- **Further work on the panels.**
  - Tuned shape layers with nested validation (v8, 17 equity panels plus ETF/crypto).
  - An inference sweep over block lengths, crisis exclusion and weighting.
  - The market-years where tuning kept dynamics.
- **Benchmarks.**
  - Patton–Ziegel–Chen semiparametric VaR/ES.
  - Filtered POT/GPD EVT with a pooled tail index.
  - Option-implied IV/RV as a scale or shape driver (US, 2021–2026).
- **Phase 1 simulation.** A known-truth simulation with exact oracles splits the gap into captured gain, estimation loss and specification loss, with phase diagrams of when dynamic tails pay at 99%.
- **Presentation.**
  - Added a quick start (`scripts/quickstart.R`) and a validation findings table.
  - Added a line-coverage check (`scripts/coverage.R`, badge from `docs/coverage.json`).
  - Added the MIT licence.
  - Added a model card, an independent cross-check of the GJR fit and 99% FZ0 against Python `arch` and `scipy` (`scripts/crosscheck_arch.py`), a "where it breaks" figure and a timing table.
