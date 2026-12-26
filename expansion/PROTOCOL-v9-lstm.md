# Expansion v9: a converged, multi-seed, tuned LSTM shape benchmark

Frozen 2026-12-16, before any v9 test-year forecast was scored. User decision (2026-12-16): rerun the LSTM benchmark on the GPU so that it is trained properly, following common practice in published neural density and tail-risk forecasting.

## Status: retrospective, multiple looks

Every US test year 1995–2026 has already been scored with M1, M3 and the v3 LSTM (M4). The direction of those results is known: M4 is worse than GAS (M3) in log score. This is not a confirmatory test. It answers one question: **does M4 lose because it was under-trained?**

## Why

The v3 M4 (`expansion/worker_v3.R`, stage L) used one small configuration (one layer, eight units, 20 lags), one seed (6810), a fixed learning rate of 0.003, at most 18 epochs and patience 4. Its training telemetry shows two failure modes. Its validation optimum was at the 18-epoch cap in 14 of 32 years, so it was still improving. In 7 years the best epoch was the first, which suggests that a fixed learning rate overshot. Published neural density forecasters train longer and tune size and lookback (for example Michańków 2025: 300 epochs with best-weight checkpointing, tuned layers and units). Ensembles over random seeds are the standard remedy for seed noise (Gu, Kelly and Xiu 2020), and single-seed results are rarely reported with their seed spread.

## Unchanged from M4

The following are all unchanged from M4:
- the panel, the stocks and the screen: the US GJR stage-A2 bundles and the v2 degenerate-forecast screen;
- the inputs: standardized GJR residuals z, lagged, clipped at ±8;
- the output link: ν = 2.1 + 57.9·logistic(η₀ + head(h)), with η₀ the stock's M1 fixed shape and the head initialised near zero;
- the loss: the mean negative standardized-t log density plus 0.01 × mean (log(ν−2) − log(ν₀−2))²;
- the windows: training targets end at session 750, validation targets are sessions 751–1000, and test targets are the test year;
- Adam with learning rate 0.003 and gradient-norm clipping at 5;
- scoring: `evaluate()` in `R/shape.R` (log score, 97.5% and 99% FZ0).

## Changed (the treatment)

- **Training length.** At most 200 epochs. Early stopping with patience 15 on validation NLL, keeping the best-epoch weights. The learning rate is halved after 5 epochs without improvement (ReduceLROnPlateau).
- **Shuffling.** Training examples are reshuffled every epoch. M4 iterated over them in date order.
- **Batch size.** 1,024, against M4's 256. A benchmark on 2008 put batch 256 at 3.2 s per epoch and batch 1,024 at 1.2 s, with equal validation NLL after a few epochs. The larger batch is what makes the full design fit the compute budget.
- **Size and lookback grid.** Hidden units ∈ {8, 32, 64}, lookback ∈ {20, 60}, one LSTM layer: 6 configurations. With lookback 60, training targets start at session 61 instead of 21. Validation and test targets are identical across configurations. Two-layer networks were planned and dropped before any run because they do not fit the budget (see Execution).
- **Selection.** For each test year, each configuration is trained with seeds 9001 and 9002. The configuration with the lowest mean best-epoch validation NLL is chosen. Selection uses validation sessions 751–1000 only, and no test-year data.
- **Seed ensemble.** The chosen configuration is trained with seeds 9001–9010; the two tuning runs are reused. The forecast **M4E** is the mean ν across the 10 seeds for each stock-day, so it is a Student-t forecast scored exactly like M4.
- **Device.** One NVIDIA RTX 5070 Ti, PyTorch 2.11 with CUDA 12.8 (`expansion/lstm_v9.py`). The R pipeline exports the inputs (`expansion/lstm_v9_export.R`), and that export checks that its stocks match stage L in every year.

## Estimands

The setup matches v3: GJR set, matched stock-days, date-level cross-sectional means, and a 20-session circular block bootstrap with 2,000 replications and seed 20261201. Each estimand is reported for log score, 97.5% FZ0 and 99% FZ0, for all years and for pre-2013.

- **E1 (primary):** M4E − M3. Is a properly trained LSTM better than GAS?
- **E2:** M4E − M4. What did better training buy?
- **E3:** M4E − M1, the LSTM's dynamic-shape gain over fixed shape.
- **Seed spread (descriptive).** For each of the 10 seeds alone, (seed − M3) in log score over all years. Reported as minimum, median and maximum, and as the number of seeds whose interval lies above 0.
- **Convergence (descriptive).** The share of runs whose best epoch is the 200 cap, the distribution of best epochs, and the chosen configuration by year.

## Interpretation rules (log score, all years)

- **GAS still wins.** E1's interval lies below 0. The paper's ranking of the LSTM below GAS holds against a converged, tuned, seed-averaged LSTM. The paper's caveat that the LSTM is "not fully converged" is replaced by this result.
- **LSTM catches up.** E1's interval contains 0. The ranking is reported as a tie under proper training, and the paper says so.
- **LSTM wins.** E1's interval lies above 0. The paper's statement that the LSTM is worse than GAS is withdrawn and replaced. The 99% FZ0 comparison is then reported prominently, because the paper's headline concerns the split between density and tail objectives.
- FZ0 contrasts and E3 are read as in v3: a difference is stated only if its interval excludes 0.

## Execution

- Up to 5 concurrent GPU worker processes, one per test year. Years are queued in an interleaved order (1995, 2011, 2003, 2019, …) so that a partial run still spans the sample.
- Every training run is an atomic checkpoint, so the stage resumes.
- Budget: about 8 hours of wall time. If the budget ends first, the report covers the completed years only, says so on its first line, and restricts the M1, M3 and M4 comparisons to the same years.
- **Secondary stage, only after every year has finished.** "M4C": the M4 configuration (8 units, lookback 20) with 10 seeds, to separate the effect of training from the effect of capacity. It is reported only if it completes for every year.

## Deviations

These are recorded here with the date and reason.

- **2026-12-16, v9-1: budget (recorded a few minutes into the primary run, after its first 7 training runs and before any test-year score was computed).** The first runs stop early: best epochs 2–19, 17–34 epochs and 23–54 s each with 5 concurrent workers. The primary stage will therefore take about 1.5 hours, not eight. The primary design is unchanged. Two secondary stages are added and run after it, in this order:
  1. **M4C**, as already planned.
  2. **M4E-full.** The same selection and 10-seed ensemble, but over the originally planned 12-configuration grid, which adds two-layer networks. Runs shared with the primary grid are reused.

  Both are secondary. E1 for M4E remains the only verdict. M4E-full is reported next to it, as a check on whether the smaller grid limited the LSTM. The test-year scores are first computed by `report_v9.R` after the primary stage finishes. The report script was pipeline-tested on a 2-epoch smoke run of 2009 kept outside the repository. Only its exit status, file list and matched row count (96,012) were inspected.
- **2026-12-16, v9-2: non-US markets (recorded during the US primary run, before any v9 test-year score was computed).** The user asked that leftover GPU time be used. No LSTM has been run outside the US. After the US stages, the primary v9 design (6-configuration grid, 2 tuning seeds, 10-seed M4E) runs unchanged on each of the 16 other markets of the v8 panel. It uses each market's stage-A2 GJR bundles, its screen and its stage-B years. Markets run in this order: UK, DE, FR, JP, CH, SE, IT, NL, ES, GR, AU, HK, CA, IN, KR, BR. There is no M4 outside the US, so the estimands there are E1 (M4E − M3) and E3 (M4E − M1). They are reported per market and pooled across markets with each market's date-level means, using the v8 union calendar convention. Markets that do not finish within the session are reported as not run.
- **2026-12-16, v9-3: run time and order (recorded when the US primary stage ended, before any v9 test-year score was computed).** The US primary stage took 3 h 23 min, not about 1.5 h: later years and the 64-unit, lookback-60 configurations ran longer than the first runs. Two years (2010, 2022) failed with GPU out-of-memory errors under 5 concurrent workers. They are resumed from their checkpoints with 2 workers; the design is unchanged. About 4.5 h of the budget remain, which does not cover all three later stages. They therefore run in this order: the 16 non-US markets (v9-2) with 4 workers, then M4C, then M4E-full. Any stage that does not finish is reported as not run or partial.
- **2026-12-16, v9-4: LSTM on top of GAS, "M4G" (exploratory; recorded after the US and non-US v9 results were seen).** The user asked for the most informative use of further GPU time. This stage is chosen *because* M4E lost to GAS everywhere while beating it at 99% FZ0 in four markets, so it is exploratory and cannot be read as a confirmatory test. Question: does the LSTM add information that GAS misses? Design: the US primary v9 design, unchanged except for the base. The base offset and the shrinkage target are the GAS (M3) shape path for each stock-day (rebuilt from the stage-B pooled (a, b), and matching the stage-B M3 test-year shapes to within 1e-6 for all 32 years) instead of the per-stock M1 constant. Because the head starts near zero, an untrained M4G equals M3. Output root `expansion/v9-lstm/gas`; there, the report's "M4E" column is M4G. Estimands: G1 = M4G − M3 (primary for this stage) and G2 = M4G − M4E (whether a GAS base helps the LSTM), read on log score and on 97.5% and 99% FZ0. Run with 4 workers. The non-US markets are run only if time allows after the US stage.

### v9-4 run note and outcome (2026-12-16)

Run note: after 52 of 640 runs the M4G run was restarted with 2 workers and 2 CPU threads each at below-normal priority (to lower machine load), not the 4 workers stated above. Runs resume from checkpoints, so this changes speed only, not results. All 32 years completed with no failures.

Outcome (US, 2,965,358 matched stock-days; exploratory, chosen after seeing v9 results, so not confirmatory):
- G1 M4G - M3, log score: +0.00072 [+0.00055, +0.00089]* (first LSTM variant above GAS); 97.5% FZ0 -0.00024 (n.s.); 99% FZ0 +0.00144 [+0.00038, +0.00284]* (worse than GAS).
- G2 M4G - M4E, log score: +0.00238 [+0.00217, +0.00259]*; 97.5% FZ0 -0.00090*; 99% FZ0 +0.00107 (n.s.).
Detail: `v9-lstm/gas/RESULTS.md`, `v9-lstm/gas/g2-contrasts.csv`, figures in `v9-lstm/gas/figures/`.

## v9-5 (2026-12-16): LSTM on GAS base trained on FZ0 (M4F), exploratory

Written before any M4F training. Motivation: M4G beat GAS on log score but was worse at 99% FZ0, and its training loss (likelihood) puts little weight on the far tail. Prior evidence against: v7 trained GAS and fixed shapes on FZ0 and found no out-of-sample 99% FZ0 gain and large log-score losses.

- Model: identical to M4G (v9-4), same inputs (`v9-lstm/gas/inputs`), same GAS base offset and shrinkage (0.01 toward the GAS log(nu - 2)), same optimiser, schedule, early-stopping rule and 10 seeds.
- Only change: training and validation loss = FZ0 at 97.5% + FZ0 at 99% on standardised residuals (unit-variance Student-t VaR/ES, as `tq()` in `calib.R`). VaR/ES are taken from a 4,001-point grid in log(nu - 2) with linear interpolation so the loss is differentiable; checked against R to 1e-6.
- No size tuning: each year uses the hidden x lookback that M4G chose (`--config-from v9-lstm/gas`). This halves compute and isolates the loss change.
- Root `expansion/v9-lstm/gas-fz`; the report's "M4E" column is M4F.
- Estimands: F1 = M4F - M4G on 99% FZ0 (primary; negative = tail improved), F2 = M4F - M3 on 99% FZ0; log score and 97.5% FZ0 reported for both.
- Pilot: years 1996, 2000, 2004, 2008, 2012, 2016, 2020, 2024 first. Continue to all 32 years only if the pilot F1 point estimate on 99% FZ0 is below 0. Pilot years are reused in the full run (same seeds, same runs).
- Load: 2 workers, 2 CPU threads each, below-normal priority.

v9-5 pilot (2026-12-16): 2004 and 2008 first crashed on an out-of-range table index when nu sat at its 60 ceiling (float32 rounding put the interpolation index on the last grid point). Fixed by clamping the index; it fails loudly on the GPU, so the six years that completed were unaffected. Pilot F1 (99% FZ0, M4F - M4G) = -0.01706 [-0.02863, -0.00868]*, below 0, so per the rule the full 32-year run started. Pilot log-score F1 = -0.00520*.

### v9-5 outcome (2026-12-16)

All 32 years completed, no failures; 0 of 320 runs at the epoch cap; median best epoch 6.75. US, 2,965,358 matched stock-days. Exploratory.
- F1 M4F - M4G: 99% FZ0 -0.00899 [-0.01252, -0.00596]*; 97.5% FZ0 -0.00082*; log score -0.00360*.
- F2 M4F - M3 (vs GAS): 99% FZ0 -0.00755 [-0.01038, -0.00505]*; 97.5% FZ0 -0.00106*; log score -0.00288*.
- Robustness of F2 99% FZ0: excluding 2008 and 2020 -0.00528 [-0.00760, -0.00320]; pre-2013 -0.00261 [-0.00550, -0.00004]; post-2013 -0.01397 [-0.01957, -0.00949]; better than GAS in 23 of 32 years; 2008 + 2020 give 34% of the total gain. 99% breach rate 1.22% (GAS 1.24%).
Detail: `v9-lstm/gas-fz/RESULTS.md`, `v9-lstm/gas-fz/fz-contrasts.csv`, `v9-lstm/gas-fz/yearly-fz99.csv`, figures in `v9-lstm/gas-fz/figures/`.

## v9-6 (2026-12-17): M4G and M4F in the 16 non-US markets, exploratory

Written before any non-US M4G or M4F training. Tests whether the US v9-4 and v9-5 results carry over.
- M4G: the v9-4 design (GAS base, likelihood loss, 6-config size grid, 2 tuning seeds, 10 final seeds) per market, roots `expansion/v9-lstm/markets-gas/<code>`. Export with `V9_BASE=gas` (each year checked against stage B M3 nu to 1e-6).
- M4F: the v9-5 design (FZ0 at 97.5% + 99%, sizes fixed to that market-year's M4G choice) per market, roots `expansion/v9-lstm/markets-fz/<code>`, inputs from markets-gas.
- Order: all M4G markets, then all M4F markets. 2 workers, 2 CPU threads each, below-normal priority.
- Estimands, pooled over markets on the union calendar with the 20-session circular block bootstrap (as v9-2): G1 = M4G - M3 (log score primary), F2 = M4F - M3 (99% FZ0 primary), F1 = M4F - M4G; all three scores reported, plus per-market estimates.
- Markets that fail or do not finish are reported as such, not dropped silently.

### v9-6 outcome (2026-12-17)

Both variants completed in all 16 markets (388 of 388 market-years each, no failures; run 01:46-09:28). Pooled, 4,447,931 matched stock-days, 6,748 dates:
- G1 M4G - M3: log score +0.00045 [+0.00030, +0.00058]* (8 markets significantly better, 0 worse); 99% FZ0 +0.00227* (worse). Replicates the US v9-4 pattern.
- F2 M4F - M3: 99% FZ0 -0.00105 [-0.00335, +0.00165], not significant (4 markets significantly better: UK, SE, NL, KR; 0 worse; 13 of 16 point estimates better); log score -0.00403* (worse in 15 of 16 markets significantly).
- F1 M4F - M4G: 99% FZ0 -0.00332 [-0.00538, -0.00118]*; log score -0.00448*.
The US v9-5 tail gain over GAS (-0.00755*) does not replicate at significance in the pooled non-US panel; FZ0 training still improves the tail relative to likelihood training. Detail: `v9-lstm/markets-v9-6/RESULTS.md`, figure `markets-forest.png`.
