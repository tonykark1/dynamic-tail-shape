# Range-based volatility and dynamic tails (protocol, 2026-12-24)

**Status.** Written and committed before any range-based model was scored. All years and markets have been inspected in earlier studies, so the results are retrospective.

## Question

In the US from 2021 to 2026, a better volatility scale (option-implied) removed the 99% FZ0 cost of dynamic tails (PROTOCOL-impdens.md, PROTOCOL-garchx.md). That is one market and six years. Does the same happen in all 17 equity panels when the better scale uses the daily high and low, which need no option data?

## Data

Panels: us, uk, de, fr, ch, nl, es, it, se, jp, au, hk, gr, ca, in, kr, br. Origins, 1,000-day training windows, frozen GJR paths, screens and returns are those of v2 to v8. Highs and lows come from the raw provider files already on disk (`expansion/range_export.py`). No new download.

- PK(i) = 100^2 (ln(H/L))^2 / (4 ln 2), the Parkinson variance in squared percent. It ignores the overnight gap, so the squared return stays in the model and PK is rescaled to the stock's return variance on training days.
- A day is unusable if any of open, high, low, close is missing or not positive, if H = L, or if H or L is inconsistent with open and close by more than 1e-4 relative.
- ln(H/L) is limited to between 0.1 and 10 times its median over the previous 250 sessions (at least 60 usable values, current day excluded). The share limited is reported.
- Date alignment check: adjusted-close returns rebuilt from the raw files must match the stored returns (UK excluded, where dividends were rebuilt; there the check uses closes on days without events).

## Models, all fitted on the training window only and frozen for the test year

- **M1, M3**: stored fixed and GAS shape on frozen GJR.
- **RX**: per-stock GJR-X. h(i) = w + (a + g 1[e<0]) e(i-1)^2 + b h(i-1) + d PK(i-1), all coefficients and nu refitted by `fit_gx` from the GARCH-X study, including its separate coefficients for days without a usable range and its 250-day minimum.
- **RXG**: RX with pooled GAS (A, B) from `fitgas`.
- **RB**: pooled blend, GJR exp(k + t D) with D = log(sqrt(mean PK of the last 5 days, at least 3 usable)) - log(sigma GJR), using `fit_v2`. **RBG**: RB with pooled GAS. These check that the finding does not depend on the RX form.
- **M1c, RXc**: M1 and RX plus one common logit offset per panel-year trained on FZ0 (`fit_offset` from PROTOCOL-tailfix.md, unchanged).

## Hypotheses

Date-level means of paired differences on identical stock-days, pooled over the 17 panels. FZ0: lower is better.

- **R1**: RX - M1 < 0 at 99% FZ0 (the range improves the scale).
- **R2**: (RXG - RX) - (M3 - M1) < 0 in log score (the density gain from GAS shrinks).
- **R3**: (RXG - RX) - (M3 - M1) < 0 at 99% FZ0 (the tail cost of GAS shrinks). This is the main hypothesis.
- **R4**: RXc - RX < 0 at 99% FZ0 (one tail-trained offset helps on the better scale).

The tail cost is called **removed** only if R3 is supported and the upper 95% bound of RXG - RX at 99% FZ0 is below half of the M3 - M1 estimate on the same sample. If R1 fails, R2 and R3 are not a test of the scale explanation, and the study says so.

## Inference

Circular block bootstrap, 20 sessions, 2,000 replications (20,000 for Bonferroni at 0.05/4), seed 20261201. Primary weighting is by stock-day within a date. A result is called **robust** only if the interval also excludes zero with equal market weights and with the crisis dates of `report_v8_inference.R` removed. Every contrast is repeated with RB in place of RX, per market, and for 97.5% FZ0 and log score. Per-market numbers are descriptive.

## Limits

Current constituents only (survivorship). The range is noisy for illiquid stocks and is discretised by tick size. A failed stock fit stops the panel-year and is not replaced.

## Deviations and outcome

1. **2026-12-24, report script fix.** The report failed on a column name when first tried on a smoke sample (12 US stocks 2009, 12 UK stocks 2005, Greece 2012). It was fixed after the freeze, and its smoke output, including contrast values, was seen while the full run was starting. Models, hypotheses, weighting and inference are unchanged. A separate pandas calculation reproduces the report's R3 estimates on that sample.
2. **2026-12-24, start value at the persistence limit (no scores read).** US 1995 stopped at BRO, whose stored GJR persistence is 0.99992, above the search limit of 0.9999, so every start was rejected. In that case the start value of beta is now lowered to give persistence 0.999. The rule applies only where the fit could not start before, so completed panel-years are unaffected.

### Outcome (2026-12-24, results in `expansion/range/RESULTS-range.md`)

17 panels, 420 panel-years, 7,413,289 stock-days, no missing panel-year. M3 - M1 reproduces the published v8 values (+0.00381 log score, +0.00337 99% FZ0). Stock-weighted values follow. R1 to R4 also keep their sign and exclude zero after Bonferroni adjustment, with equal market weights and without the crisis dates.

- **R1 supported.** RX - M1 at 99% FZ0 is -0.02948 [-0.03740, -0.02320], negative in all 32 years and in 16 of 17 markets (Spain is the exception, with a wide interval). Log score +0.00930 [+0.00836, +0.01038].
- **R2 supported.** The GAS density gain falls from +0.00381 to +0.00169, a change of -0.00211 [-0.00229, -0.00195].
- **R3 supported.** The GAS tail cost falls from +0.00337 to +0.00108, a change of -0.00229 [-0.00286, -0.00179].
- **R4 supported in the pooled sample.** RXc - RX = -0.00223 [-0.00349, -0.00110].
- **Removal rule.** It is met, but narrowly (upper bound +0.00161 against a limit of +0.00168), and the remaining cost still excludes zero (+0.00108 [+0.00057, +0.00161]). The blend RBG - RB would miss the limit (+0.00178). The accurate wording is that the better scale removes about two thirds of the tail cost, not all of it.

Post hoc checks (`posthoc-*.csv`, chosen after the results were seen): R1 and R3 hold in 1995 to 2010, from 2011, without the US, and without the 1% most favourable dates. R4 does not have this stability. It is +0.00101 [-0.00041, +0.00247] up to 2010 and -0.00546 [-0.00736, -0.00391] from 2011, and it vanishes without the 1% most favourable dates. 1,412 of 29,782 RX fits were flagged as non-converged. In a sample of 180 stock-years a second optimiser improved the training likelihood by a median of 0 for unflagged fits (largest case 0.0033 a day) and by at most 0.0007 a day for the 7 flagged ones.

Reading: across markets and years, most of the dynamic-tail effect on both scores depends on the quality of the volatility scale. A small part remains with a range-based scale. The 97.5% results do not follow the same pattern: GAS slightly helps there on both scales, and the change is not robust to market weighting.
