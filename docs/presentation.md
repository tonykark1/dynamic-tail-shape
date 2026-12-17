# Presentation exhibits

This page collects the headline evidence in the forms used by recent professional forecast-evaluation reports. The scorecard and the per-market forest plot follow the relative-accuracy tables of the Bank of England's forecast evaluation (Macro Technical Paper No. 6, January 2026). The decomposition follows that paper's model-based accounting of forecast error. The consistency table borrows the loss-difference statistics of Goulet Coulombe (2026, arXiv 2605.09712). Every exhibit is retrospective and is rebuilt from tracked aggregates:

```
Rscript --vanilla scripts/presentation_data.R      # needs the local v8 stage D files and writes presentation/*.csv
python scripts/presentation_figures.py              # figures and the consistency table
```

## 1. Scorecard

![Scorecard](../presentation/scorecard.png)

Each cell compares the untuned pooled GAS shape (M3_L) with maximum-likelihood fixed Student-t (M1_L) under the same GJR volatility forecast. Blue cells favour the dynamic shape, orange cells favour the fixed shape, and grey cells have an interval that includes zero. The density gain appears in every group. The 99% penalty appears in the US, Europe, Asia-Pacific and the pooled equity panel, but not in the four markets added in v7, Greece or the ETF and crypto panel.

## 2. Per market

![Forest plot](../presentation/forest.png)

The log-score interval excludes zero in all 17 equity markets. At 99%, 12 markets have an interval above zero, and none has an interval below zero. The five inconclusive markets are Korea, Brazil, India, Spain and Greece. Spain's interval is very wide, so the arrow marks where it is cut off.

## 3. Over time

![Rolling advantage](../presentation/rolling.png)

The one-year rolling mean of the log-score advantage stays positive over the whole sample. The 99% advantage is negative for most of the sample, and its two deepest troughs are 2008–09 and 2020. Dropping those periods reduces the 99% penalty but does not remove it (`expansion/v8/inference-17/sensitivity.csv`).

## 4. Consistency of the loss difference

All 17 equity markets are pooled by date and weighted equally per stock-day. The advantage is signed so that a positive value favours the dynamic shape. The annualised ratio is the mean daily advantage divided by its standard deviation, times √252. It describes how steady the advantage is and is not a test. ρ(1) is the first-order autocorrelation of the daily advantage, which bears on the bootstrap block length.

| Comparison | Mean advantage ×10⁻³ [95% CI] | Days GAS ahead | Years GAS ahead | Annualised ratio | Longest stretch behind its best (sessions) | ρ(1) |
|---|---|---|---|---|---|---|
| Log score, GAS vs fixed | +3.81 [+3.54, +4.10] | 79% | 32 of 32 | +10.38 | 48 | +0.32 |
| 97.5% FZ0, GAS vs fixed | +0.53 [+0.24, +0.77] | 69% | 22 of 32 | +0.79 | 1,319 | +0.03 |
| 99% FZ0, GAS vs fixed | -3.37 [-4.36, -2.48] | 42% | 3 of 32 | -1.67 | 8,263 | +0.10 |
| 99% FZ0, tuned GAS vs tuned fixed | -1.29 [-2.14, -0.40] | 41% | 7 of 32 | -0.61 | 8,260 | +0.07 |

At 99%, the dynamic shape is ahead on 42% of days and in 3 of 32 years. Its cumulative advantage never regains its early peak. The density gain, by contrast, falls behind its best for at most 48 sessions.

## 5. What moves the 99% forecast

![Levers](../presentation/levers.png)

The exhibit places the shape choices next to the one volatility change studied, on a common scale. The baselines and samples differ, as the labels show, so the figure compares magnitudes only. Adding implied volatility to the scale lowers 99% loss by about ten times as much as any tail-shape choice. Note that this comparison covers US stocks only, from 2021 to 2026.

## 6. Where the oracle gain is lost (known-truth simulation)

![Decomposition](../presentation/decomposition.png)

In the Phase 1 simulation, an oracle that sees only past returns sets the gain that is available over fixed ν. That gain is split into the part an estimated GAS model captures, an estimation loss and a specification loss. With 250 training days, estimation loss exceeds the available gain in most designs, so the estimated dynamic model does worse than fixed ν. With 2,500 days, GAS captures most of the gain whenever the signal is strong. The specification loss of the GAS class is largest for persistent latent and regime dynamics. With constant ν or a weak signal there is almost nothing to capture.
