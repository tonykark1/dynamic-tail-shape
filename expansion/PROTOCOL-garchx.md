# Refitted GARCH-X with implied volatility, and a neural shape on that scale (protocol, frozen before any scoring)

## Status

Retrospective and short. User request (2026-12-24): use half an hour of CPU and GPU time. The option-implied density study (PROTOCOL-impdens.md) found that blending implied volatility into the scale (V2) improves every score, that the GAS density gain shrinks by about 58% on that scale, and that GAS no longer costs anything at 99%. Its stated limit is that V2 adjusts a frozen GJR forecast and is not a refitted GARCH-X. This protocol removes that limit (Part A, CPU) and asks whether the neural shape gains of v9-4 and v9-5 survive on the better scale (Part B, GPU). The test years 2021 to 2026 were all inspected before, so nothing here is confirmatory.

## Data

Identical to PROTOCOL-impdens.md: the US stage A2 bundles with the stage B screen, stocks in the option panel, 1,000 training days, parameters frozen through the test year, quotes carried forward at most 5 trading days, an option quote dated t used for t + 1. The conditional mean is the frozen GJR mean. Scores of M1, M3, V2 and V2G are read from the stored impdens stage files and are not recomputed. Scores of M4G (v9-4) and M4F (v9-5) are read from their stored score files.

## Part A models (per stock, unless stated)

Let e be the demeaned return in percent, h the variance forecast, and v_t = (100 IV_t)^2 / 252 the option-implied daily variance.

| Model | Scale | Shape |
|---|---|---|
| GX | h_{t+1} = w1 + (a1 + g1 I(e_t<0)) e_t^2 + b1 h_t + d v_t when a quote is known, and the GJR recursion with its own (w0, a0, g0, b0) otherwise | fixed ν, estimated jointly |
| V2R | GJR recursion refitted jointly with ν under the V2 blend h^(1−θ) v^θ exp(2κ) where a quote is known; (κ, θ) pooled across stocks | fixed ν, estimated jointly |
| GXG, V2RG | as GX, V2R | pooled GAS ν refitted on the new standardised residuals |

GX uses two coefficient sets because implied variance carries most of the persistence when it is present, so one β cannot serve days with and without a quote. A stock with fewer than 250 known training days keeps the refitted single-regime GJR, and the count is reported. GX nests GJR (w1 = w0 and so on, d = 0). V2R nests V2 at the frozen GJR coefficients. V2R alternates: per-stock coefficients given (κ, θ), then (κ, θ) given the coefficients, two rounds, starting at V2. Estimation is maximum likelihood on the training window with nlminb, several starts, a start at the frozen GJR coefficients, bounds a, g, a + g, b, d, w ≥ 0 and a + g/2 + b < 1 in each regime. The stored GJR coefficients can have a negative g, so g is bounded by a + g ≥ 0 rather than g ≥ 0.

## Part B models (GPU)

The v9-4 and v9-5 LSTM, unchanged in architecture, optimiser, seeds (10), early stopping and shrinkage, trained on the V2-standardised residuals with the V2G shape path as base. L_nll uses the likelihood loss and L_fz uses FZ0 at 97.5% plus 99%. Sizes are fixed to the choice M4G made for that year, so nothing is tuned here. V2 and not GX is the scale, so that Part B can start before Part A finishes and does not depend on its outcome.

## Hypotheses (all matched stock-days; supported if the 95% interval excludes 0 in the stated direction)

- G1. GX − M1 in log score > 0.
- G2. V2R − V2 in log score > 0 (joint refitting improves the blend).
- G3. GX − V2 in log score, two-sided (per-stock additive GARCH-X against the pooled blend).
- G4. (GXG − GX) − (M3 − M1) in log score < 0 (the GAS density gain shrinks under a refitted GARCH-X).
- G5. (GXG − GX) − (M3 − M1) in 99% FZ0 < 0 (the 99% tail cost of GAS shrinks under a refitted GARCH-X).
- N1. L_nll − V2G in log score > 0.
- N2. L_fz − V2 in 99% FZ0 < 0 (a tail-trained neural shape beats fixed ν once the scale uses implied volatility).
- N3. (L_fz − V2G) − (M4F − M3) in 99% FZ0 > 0 (the neural tail gain over GAS shrinks on the better scale).

Expectations for the record: G1 very likely, G2 small, G3 uncertain (per-stock estimation noise against flexibility), G4 and G5 likely, N1 small, N2 uncertain, N3 likely. The G4 and G5 contrasts are also reported for V2R. All other contrasts are reported as found. Eight hypotheses are tested without adjustment, and Bonferroni intervals (0.05/8) are reported beside the 95% ones.

## Scoring and inference

As PROTOCOL-impdens.md: log score, FZ0 at 97.5% and 99%, 99% breach rate, paired date-level means, 20-session circular block bootstrap, 2,000 replications, seed 20261201. Bonferroni quantiles use 20,000 replications. Subsets: all (primary) and 2024 to 2026.

## Sensitivity

Part A is rerun with option inputs lagged one more day (compared with the stored lag-2 impdens rows). Part B is run at lag 1 only.

## Checks before the full run

Tests in `tests/test_garchx.R`: the recursion reproduces the frozen GJR path from the stored coefficients, matches a plain R implementation, does not look ahead, recovers simulated parameters, and the blend at (κ, θ) reproduces V2. The Part B export must reproduce the stored V2G log scores. A smoke run on 20 stocks is read only for errors.

## Limits stated in advance

Six inspected years, US current constituents, end-of-day quotes with undocumented time stamps, sparse quotes before 2024. GX and V2 differ in functional form and in pooling, so G3 does not isolate either.

## Code and run

`expansion/garchx.R`, `expansion/worker_garchx.R`, `expansion/iv_lstm_export.R`, `expansion/lstm_v9.py` (unchanged), `expansion/report_garchx.R`, `expansion/launch_garchx.ps1`. At most 4 BelowNormal R workers and 3 BelowNormal GPU processes.

## Deviations and outcome

Deviation 1 (design fix, 2026-12-24, before any score was computed or read). The 20-stock smoke run showed the GX volatility of one stock (ADSK, 2024) falling to 2% of its GJR value. The coefficients for days without a quote had been fitted on 2 such days. The 250-day rule now applies to both regimes: a stock with fewer than 250 training days without a quote keeps the stored GJR coefficients on those days. Volatility ratios to GJR are reported for every year. The recovery test was also changed during development: an arbitrary 2% bound on the volatility path error was replaced by a likelihood-ratio bound, and the coefficient bounds are checked in a design where they are identified.

Text correction (after the run): the Status section first said one hour, and the request was for half an hour.

### Outcome (2026-12-24, results in `expansion/garchx/RESULTS-garchx.md`)

All 12 CPU jobs and 12 GPU jobs finished, with 688,322 matched stock-days. Everything is retrospective.

- G1 supported. GX − M1 log score +0.01428 [+0.01204, +0.01671].
- G2 not supported and not a clean test. V2R − V2 is −0.00020 [−0.00151, +0.00088], but between 80 and 178 V2R fits per year from 2023 did not converge. In a check of 60 stocks (2024, post hoc) 27 stopped at the persistence bound, and a second optimiser found a better likelihood for them. V2R should be refitted before G2 is read either way.
- G3. GX − V2 is −0.00107 [−0.00206, −0.00009] at lag 1, and includes 0 after Bonferroni adjustment and at lag 2. The refitted per-stock GARCH-X does not beat the pooled blend.
- G4 and G5 supported, also after Bonferroni adjustment and at lag 2. The GAS log-score gain falls from +0.00455 on GJR to +0.00148 on GX (−0.00307 [−0.00363, −0.00257]). The 99% FZ0 cost of GAS goes from +0.00391 to −0.00081 [−0.00200, +0.00040] (change −0.00471 [−0.00615, −0.00335]). Post hoc, G5 holds without 2025 and without its 15 most favourable dates.
- N1 supported at +0.00072 [+0.00031, +0.00112], but the 2024 to 2026 interval includes 0.
- N2 supported at 95% only. L_fz − V2 at 99% FZ0 is −0.00653 [−0.01339, −0.00092], and the Bonferroni interval includes 0. Post hoc it depends on a few dates: without April 2025 it is −0.00396 [−0.00788, +0.00023], and without 2025 it is −0.00255 [−0.00650, +0.00180]. It should not be quoted as a robust gain.
- N3 supported. The neural 99% gain over GAS shrinks by 0.00799 [+0.00499, +0.01100], from −0.01358 to −0.00559.

Post hoc check of GX (40 stocks in each of 2021, 2024 and 2026): a second optimiser improved the mean training likelihood by about 0.0001 a day, with a median improvement of 0 and test changes within about one standard error of 0.

Reading: with implied volatility estimated inside the variance equation, the 99% penalty of dynamic shape is no longer detectable and about two thirds of its density gain is gone. This removes the frozen-GJR caveat of PROTOCOL-impdens.md, but the sample is the same six inspected US years. N2 compares a tail-trained network with a likelihood-trained fixed shape, so it does not show that dynamics, rather than tail training, produce the gain.

### Repair 1 of V2R (2026-12-24, post hoc, written before any repaired score was computed)

The V2R optimiser stopped at a hard wall at the persistence limit (24 of 60 stocks in a 2024 check). `fit_v2r2` searches the same coefficients through persistence and shares, so no wall lies inside the search region (25 non-converged fits became 1, median likelihood change 0, best case better by 0.0044 a day). The alternation with the pooled blend coefficients now runs until the training likelihood improves by less than 1e-6, at most 15 rounds, instead of two rounds. The repaired models are called V2S (fixed) and V2SG (GAS). They are compared with V2, GX and M1 on the same stock-days with the same bootstrap. The original V2R results stay as published. This is a repair made after seeing the first results, so it is descriptive.

Outcome of repair 1 (`expansion/garchx/repair-v2r.csv`): 0 to 4 fits per year are now flagged, against 80 to 178 from 2023 before. V2S − V2 is −0.00064 [−0.00240, +0.00077] in log score and +0.00560 [−0.00146, +0.01392] in 99% FZ0, so refitting the GJR coefficients under the blend gives no detectable gain over the frozen-GJR blend. The dynamic-shape findings are unchanged: the GAS log-score gain is +0.00140 [+0.00103, +0.00178] on the repaired scale, and GAS − fixed at 99% FZ0 is −0.00115 [−0.00236, +0.00008]. Between 10 and 175 stocks a year sit at the persistence limit, now as converged solutions, which means the data favour a nearly integrated GJR once implied volatility is in the blend.
