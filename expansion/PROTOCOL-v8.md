# Expansion v8: tuned shape layers with nested time-series validation

Draft written 2026-12-05 before any v8 forecast was computed. User decision (2026-12-05): "do these correctly. It's okay do it on all the data but note that it's not a oneshot".

## Status: retrospective, multiple looks

**This is not a one-shot test.** Every panel and year used here has already been scored in v2–v7. The v7 confirmatory result, among others, is known. That knowledge shaped which tuning choices were added.

v8 therefore gives no confirmatory evidence. Its question is whether conclusions drawn from untuned estimators survive properly tuned ones. The expectations below are written down before scoring so that the direction of each surprise can be read. They are not tests in the v2–v7 sense.

All tuned candidates and all validation losses are reported, including those that lose.

## Why

The v2–v7 shape layers fixed several choices by convention rather than by validation:
- the censoring threshold (10%);
- no shrinkage of tail-trained shapes;
- pooled-only (A, B);
- a coarse (A, B) search with a silent (0, 0) fallback.

v7's tail objectives use about 10 tail days per stock per training window and no regularisation, so they are dominated by estimation noise. v3.1 showed that a single untested choice, pooled against per-stock (A, B), can change the sign of a conclusion.

## Fixed inputs (unchanged)

The inputs are each existing Stage A2 GJR bundle and its degenerate-forecast screen. Standardised residuals are z = (y − μ)/σ. The training window is the 1,000 sessions before the test year, and the scale model is untouched.

The GJR window length is **not** tuned, because that needs a GJR refit and is out of scope; this is stated as a limit.

## Nested validation (inside each training window only)

- Inner fit: training sessions 1–750.
- Inner validation: sessions 751–1000. Paths are filtered through sessions 1–1000 with parameters from 1–750, and losses are scored on 751–1000.
- Hyperparameters are **pooled per panel-year**. One choice is made for all stocks, by the mean validation loss over all validation stock-days. With 250 days × many stocks, even the 99% choice sees hundreds of exceedances.
- After selection, every parameter is refitted on sessions 1–1000 with the chosen hyperparameters and frozen through the test year.
- No test-year information enters selection.

## Selection targets (T)

| T | Validation loss |
|---|---|
| log | negative log density |
| f975 | FZ0 at 97.5% |
| f99 | FZ0 at 99% |

## Tuned fixed shape: M1*_T

Per stock, the candidate is

η = (1 − s)·η̃ + s·median_j(η̃),  with  η̃ = η_L + w·(η_O − η_L).

The parts are:
- η_L is the ML fit.
- η_O is the per-stock fit under objective O ∈ {C05, C10, C20, F975, F99}. Cq is the censored likelihood at the stock's q-quantile threshold.
- w ∈ {0.25, 0.5, 0.75, 1} is the shrinkage toward ML.
- s ∈ {0, 0.5, 1} is the shrinkage toward the cross-sectional median.

ML itself is a candidate (w = 0), with s ∈ {0, 0.5, 1}. That gives 63 candidates in total.

## Tuned dynamic shape: M3*_T

The base is the per-stock η chosen for M1*_T. The candidates are:

| Candidate | (A, B) | Fitted by | Driver |
|---|---|---|---|
| D0 | none (A = 0) | – | M1*_T itself, so the tuned dynamic model nests the tuned fixed model |
| D1 | pooled | log likelihood | full-likelihood score |
| D2 | pooled | target T (FZ0 for f975 and f99; not separate for log) | full-likelihood score |
| D3, D4, D5 | pooled | censored likelihood at q ∈ {0.05, 0.10, 0.20} | censored score at the same q |
| D6 | per stock | log likelihood | full-likelihood score |
| D7 | half pooled: ½ per-stock + ½ pooled D1 | log likelihood | full-likelihood score |

**Robust optimisation (all pooled fits):**
- a 6 × 6 start grid, A ∈ {0, 0.1, 0.3, 0.7, 1.5, 3} and B ∈ {0, 0.5, 0.8, 0.9, 0.95, 0.99};
- bounded Nelder–Mead (maxit 120) from the two best grid points;
- bounds A ∈ [0, 5] and B ∈ [0, 0.995].

(0, 0) is chosen only when its loss is lowest, and any optimiser failure is logged rather than silently replaced.

**Per-stock fits:** L-BFGS-B from the best of a 3 × 3 grid. A stock whose fit fails keeps the pooled D1 value, and the failure is logged.

## Reference models

M1_L and M3_L are recomputed exactly as in stage B and v7. The sanity gate requires them to reproduce stage B to 1e-8.

## Panels (all existing GJR bundles)

| Panel | Folder | Group |
|---|---|---|
| US | `long-v1`, 1995–2026 | US |
| Europe | `intl-v1/{uk, de, fr, ch, nl, es, it, se}` | Europe |
| Asia-Pacific | `intl-v1/{jp, au, hk}` | Asia-Pacific |
| v7 markets | `v7-markets/{ca, in, kr, br}` | New |
| Greece | `intl-v1/gr` | Greece |
| ETFs and crypto | `cross-asset-v1` | Cross-asset |

`uk-run1-dividend-bug` is excluded.

## Evaluation

The measures, on matched stock-days per group and for all equities pooled, are:
- log score;
- censored log score (10%, as in v7);
- FZ0 at 97.5% and 99%;
- the 99% breach rate.

The v5 estimator is used: union-calendar date means, a 20-session circular block bootstrap, 2,000 replications and seed 20261201. As a sensitivity check, intervals are repeated with an automatic (Politis–White) block length.

Contrasts for each T:
1. M3*_T − M1*_T: tuned dynamic against tuned fixed, the fair version of the main question.
2. M1*_T − M1_L.
3. M3*_T − M1_L.
4. M3*_T − M3_L.

Also reported:
- the chosen hyperparameters by panel-year;
- the full validation-loss table;
- the optimiser failure log.

## Expectations written before scoring (not confirmatory)

- **E1.** At T = f99, M3*_f99 − M1*_f99 at 99% FZ0 is close to 0: tuning picks D0 or small (A, B) when the tail is the target.
- **E2.** Tuned tail training beats ML fixed-t at its own target. M1*_f99 − M1_L at 99% FZ0 is below 0 in all equities pooled, because shrinkage removes the noise that sank v7.
- **E3.** At T = log, M3*_log − M1_L in log score is positive and at least as large as M3_L − M1_L.

## Execution

- At most 4 workers at BelowNormal priority. The MVSK and DWT processes are not touched. No GPU.
- Only aggregate tables are committed. Prices and returns are never committed.
