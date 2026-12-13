# Expansion v3: joint scale–shape estimation, skewness, model confidence sets, LSTM and portfolio

Frozen 2026-12-01, before any v3 score was computed. The user asked to go ahead with joint estimation and the natural add-ons, without dropping the items skipped earlier (the LSTM and the portfolio layer). This protocol extends `PROTOCOL.md` (v2). It reuses the same universe, data, calendar, test years 1995–2026, 1,000-session training windows, eligibility rules and degenerate-forecast screen, along with the v2 stage-A and stage-B outputs.

## Questions

1. **Mechanism.** If volatility and tail shape are estimated **jointly** and updated by the same likelihood score, does the dynamic-ν log-score gain shrink compared with the two-stage design? The paper's explanation, that omitted volatility dynamics masquerade as tail dynamics, predicts that it does.
2. **Asymmetry.** Does a skewed-t innovation absorb part of the apparent tail dynamics?
3. **Ranking.** Which forecasts survive a formal Model Confidence Set for 99% and 97.5% FZ0 and for the log score?
4. **Skipped items.** How does a pooled LSTM shape forecaster do on the wide, long panel? Do stock-level differences show up in portfolio VaR/ES?

## New models (per stock and origin, fitted on the 1,000 training sessions and frozen through the test year)

The innovation is Hansen's (1994) skewed-t, standardized to zero mean and unit variance, with ν > 2 and skew ξ ∈ (−0.9, 0.9). ξ = 0 gives the symmetric standardized t used by M1–M3. The model has three parts:

- Return equation: yₜ = μ + exp(λₜ)·εₜ.
- Scale (Beta-t-EGARCH with leverage, following Harvey 2013): λₜ₊₁ = ω(1−φ) + φλₜ + κ·sλₜ + κ*·sgn(−εₜ)(sλₜ + 1), where sλₜ = ∂ log f/∂λₜ.
- Shape: ν = 2.1 + 57.9·logit⁻¹(η), with ηₜ₊₁ = (1−B)η̄ + Bηₜ + A·sηₜ and sηₜ = ∂ log f/∂ηₜ. This is the same link and recursion as M3.
- Scores are central finite differences of the exact log density, computed in C++.
- Starting values: λ₁ = log sd(training returns) and η₁ = η̄.
- Bounds: φ ∈ [0, 0.999], κ ∈ [0, 0.5], κ* ∈ [−0.5, 0.5], A ∈ [0, 5], B ∈ [0, 0.98], ν̄ ∈ [2.1, 60].

| Label | Scale | ν | Skew |
|---|---|---|---|
| J1 | joint score-driven | fixed | none |
| J3 | joint score-driven | GAS, estimated jointly with scale | none |
| J4 | joint score-driven | fixed | static ξ |
| J5 | joint score-driven | GAS | static ξ |

**Estimation.** J1 is fitted first by maximum likelihood (L-BFGS-B, two starting points). J3 and J4 start from the J1 solution, and J5 starts from the J4 solution, each with two extra starts for the new parameters. Because the models are nested, a larger model whose likelihood falls below its nested model's is replaced by the nested solution, and this is logged. If a stock-origin fails for any J model, the failure is logged and that stock-origin is dropped from matched comparisons.

**Risk forecasts.** VaR uses the closed-form skewed-t quantile. Expected shortfall uses ES = (1/b)[(1−ξ)·√((ν−2)/ν)·ESᵗ(α/(1−ξ)) − a], valid in the left branch, where ESᵗ is the standard-t left-tail ES and a and b are Hansen's constants. Both formulas are checked against numerical integration.

**LSTM (M4).** The existing pooled one-layer, eight-unit LSTM (`R/upstream/m8_lstm.R`) is used unchanged: 20 lagged standardized residuals, shrinkage 0.01, seed 6810, at most 18 epochs, patience 4. For each origin it is trained pooled across stocks on GJR standardized residuals. Training uses the first 750 of the 1,000 training sessions, and validation uses the last 250. It runs under the GJR filter only.

**Portfolio layer.** For each origin:
- the portfolio is equally weighted across eligible stocks (GJR set, after the screen), with simple returns;
- a Gaussian copula is fitted from training-window M1 PITs, with 10% shrinkage toward the identity, and frozen through the year;
- portfolio dates are every 20th session of each test year, starting with its first;
- the models are M0, M1, M3, J1, J3 and J5, all using common uniform draws;
- there are 2 independent banks of 4 × 5,000 draws, with seed 77001 + 31·(date index) + bank;
- the precision gates are those of the v1 pilot (VaR SE ≤ 0.02 pp, ES SE ≤ 0.03 pp, paired mean FZ0 SE ≤ 0.005), and failures are reported rather than fixed by drawing more.

## Hypotheses and estimands

- **K1 (primary, pre-2013 years, GJR set).** The attenuation of the dynamic-shape log-score gain is D = (M3 − M1) − (J3 − J1), computed on matched stock-days. It is averaged across stocks within each date, then across dates, with a 20-session circular block bootstrap (2,000 replications, seed 20261201). K1 holds if the 95% interval for D lies above 0.
- **K2 (secondary).** J3 − J1 for the 99% and 97.5% FZ0 and the log score. J4 − J1 (the value of static skew). (J5 − J4) − (J3 − J1) (whether skew changes the gain from dynamic shape). Reported for pre-2013, post-2013 and all years.
- **Model Confidence Set.** Following Hansen, Lunde and Nason (2011), the set uses the T_max statistic on date-level cross-sectional mean losses. The bootstrap is a 20-session circular block bootstrap with 2,000 replications, at levels 90% and 75%. The losses are 99% FZ0, 97.5% FZ0 and the negative log score (M6 is excluded from the log score). The candidate models are M0, M1, M2, M3, M6, J1, J3, J4 and J5, plus M4 where available, on matched stock-days. Results are given for pre-2013 and all years. Diebold–Mariano style paired intervals against M1 come from the same bootstrap.
- **LSTM and portfolio.** These are descriptive. Portfolio score gaps are interpreted only alongside their Monte Carlo standard errors, and 400 grid dates support no formal ranking.

## Execution

Stages: J (joint fits and scoring, one task per origin), L (LSTM, one task per origin), P (portfolio, one task per origin), M (Model Confidence Set and report).

Execution limits are the same as v2: at most 4 BelowNormal workers, atomic checkpoints, resume, `STATUS.json`, and an 18-hour budget. The code reuses `R/shape.R` and the v2 outputs. The new C++ code is in `expansion/joint.cpp`.

## Deviations

Any change made after v3 scoring begins is recorded here with its date and reason.

- **2026-12-01, v3 smoke test.** Before the full run, stage J was timed on the 7-stock scratch panel for the 2008 origin. Its mean scores per model were visible: log density J1 −2.545, J3 −2.553, J4 −2.552, J5 −2.559, which is the opposite direction to K1's mechanism in that tiny sample. Pipeline tests of stages L, P and M then ran on the same 7-stock 2008 slice. That made its contrasts visible, including K1 = +0.018 [+0.011, +0.026] and a 99% FZ0 MCS ordering. The full-panel K1 outcome was not known when the design was fixed. Apart from deviation v3-2, the design was not changed afterwards. The only code change was compiling the C++ code into a separate folder for each worker process, to avoid build races.
- **2026-12-01, v3-2: portfolio precision (before any full-panel portfolio scoring).** A 7-stock smoke test of stage P for 2008 gave VaR and ES Monte Carlo standard errors of about 0.10–0.17 percentage points. A normal approximation implies about 0.026 points for the diversified 450-stock portfolio in calm years at 20,000 draws, so the predeclared gates (0.02 and 0.03) would fail almost everywhere. Within the same compute budget, the design now uses 2 banks of 8 × 5,000 = 40,000 draws, with the standard error taken across 8 chunks. Dates are every 40th session of each test year instead of every 20th, giving about 210 dates. The gates themselves are unchanged, and gates are still expected to fail in high-volatility years. Those failures will be reported.

## Interpretation rules (fixed 2026-12-01, after stage J finished and before any v3 score was computed)

These rules were written while stages L, P and M were still running. The only v3 output seen before writing them is the stage-J fitting telemetry: all 11,852 GJR stock-origins fitted every J model, about 98–99% converged, and the nested fallback was used for 16.3% of J3 fits and 12.1% of J5 fits. No v3 log score, FZ0, MCS result or portfolio number had been computed on the full panel.

**K1 verdicts.** These are mechanical, taken from the 95% interval for D on pre-2013 years.
- *Supported* (interval above 0). Joint estimation absorbs part of the dynamic-shape density gain, which is consistent with the paper's explanation that omitted volatility dynamics show up as tail dynamics. The share D / (M3 − M1) is also reported. If the J3 − J1 interval contains 0 or lies below 0, the result is described as "the gain disappears under joint estimation". Otherwise it is described as "partly absorbed".
- *Contradicted* (interval below 0). The dynamic-shape gain is larger under joint estimation. The paper's explanation is then not supported on this panel, and the discussion section is revised to say so.
- *Inconclusive* (interval contains 0). This is reported as inconclusive and is never described as support.

**Secondary readings.** These are descriptive, interval-based statements and not new hypotheses.
- *Objectives disagree.* This is stated for a contrast only if its log-score and 99% FZ0 intervals both exclude 0 and favour different models.
- *Skew absorbs tail dynamics.* This is stated only if the `skew_change_in_shape_gain` log-score interval lies below 0. *Static skew helps* is stated only if the J4 − J1 log-score interval lies above 0.
- *Model Confidence Set.* Only membership at 90% (and 75%) is reported. Models inside the set are not ranked against each other.
- *LSTM (M4).* Descriptive only.
- *Portfolio.* A model difference is called a difference only if |mean_diff| > 2 × mc_se and the precision gates pass on at least 90% of records. Otherwise it is reported as "within Monte Carlo error". Date-sampling uncertainty is not estimated on about 210 grid dates, so no portfolio ranking is claimed.

**Predeclared sensitivity checks** (`expansion/report_v3_sens.R`). These do not change the K1 verdict.
1. *Nested fallbacks.* When J3 falls back to J1, J3 − J1 is exactly 0 for that stock-origin, which mechanically raises D. K1 is therefore recomputed on stock-origins where J3 was not replaced by its nested solution. M3 and M1 are restricted to the same stock-origins, and results are reported next to the primary estimate.
2. *Bootstrap block length.* D is recomputed with 60-session blocks.
3. *Subperiods.* D is computed for each predeclared subperiod (1995–1999, 2000–2002, 2003–2007, 2008–2009).
