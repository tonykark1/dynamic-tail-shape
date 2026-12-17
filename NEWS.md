# dynamic-tail-shape news

## Unreleased

- Presentation exhibits (`docs/presentation.md`): scorecard, per-market forest plot, rolling advantage with crisis periods shaded, loss-difference consistency table, shape choices against volatility information, and the Phase 1 oracle decomposition. Built from tracked aggregates by `scripts/presentation_figures.py`.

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
