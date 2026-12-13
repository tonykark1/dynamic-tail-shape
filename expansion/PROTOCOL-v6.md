# Expansion v6: regulatory backtests, a capital proxy and a Greek panel

Frozen 2026-12-03, before any Greek price was downloaded and before any backtest statistic below was computed. v6 follows advice we expect from risk-management reviewers. A risk manager judges a VaR model by breach counts and regulatory zones, not by a scoring-rule difference, and wants the economic cost. v6 therefore adds three things to the existing design; no model, estimation rule or score changes.

## Part A: regulatory backtests and capital (retrospective, descriptive)

All forecasts used in Part A already exist and their scores have been inspected. Part A is therefore **retrospective**: it describes the same forecasts with other tools and does not test new hypotheses.

**Panels.**
- US single stocks: v2, GJR set, screened, 1995–2026.
- Seven European markets: v5.
- ETFs and crypto: v4.
- Greece: Part B, once it has run.

**Models.** M1 (GJR-t, fixed ν), M3 (GJR plus pooled GAS ν), J1 (joint Beta-t-EGARCH, fixed ν) and J3P (joint, pooled GAS ν).

**Unit.** One stock-year: one test year of one stock, with its frozen forecasts.

**Tests**, all at the 5% level:
1. **Kupiec proportion-of-failures test** for 99% VaR (breach rate equal to 1%).
2. **Christoffersen conditional-coverage test** for 99% VaR: the correct rate plus no clustering of breaches (first-order Markov), 2 degrees of freedom. A stock-year with no breach, or none followed by a breach, uses the standard convention that the independence term is 0.
3. **Basel traffic light** for 99% VaR. The breach count in the stock-year is compared with the binomial(n, 0.01) distribution for that year's n sessions:
   - green if P(X ≤ breaches) < 0.95;
   - yellow if it is below 0.9999;
   - red otherwise.

   For n = 250 this reproduces the Basel thresholds (green 0–4, yellow 5–9, red 10+).
4. **Acerbi–Szekely Z2 test** for 97.5% ES:

   Z2 = 1 − Σ_t (r_t · 1[r_t < VaR_t]) / (T · 0.025 · ES_t)

   ES_t is the negative ES forecast. Z2 is rejected when Z2 < −0.70, the authors' approximate 5% critical value.

**Capital proxy (illustrative, Basel-II style).** Each stock-year's capital is

(3 + plus) × mean over the year of |VaR99_t|

The plus factor comes from that year's breach count, using the Basel scale. For years with n ≠ 250 the count is first rescaled to 250 sessions and rounded:
- 0 for green;
- 0.40, 0.50, 0.65, 0.75 and 0.85 for 5 to 9 breaches;
- 1 for red.

Because the plus factor uses breaches in the same year, the measure is ex post and illustrative. It is not a regulatory calculation.

**Reported, by panel and model:**
- the share of stock-years rejected by each test;
- the share in each traffic-light zone;
- the mean breach rate;
- the mean capital proxy;
- the paired M3 − M1 and J3P − J1 differences in mean capital, with a 95% bootstrap interval that resamples whole test years (calendar clusters, 2,000 replications, seed 20261203).

## Part B: Greek single stocks (confirmatory, low power)

**Universe.** `universe-greece.csv` lists the 25 constituents of the FTSE/Athex Large Cap shown in Wikipedia's index navigation box (dated 16 August 2025), with Yahoo `.AT` symbols. It was fixed before download.
- Several names have short histories (AIA.AT listed in 2024, OPTIMA.AT in 2023). Some may have changed symbol (for example Metlen, formerly Mytilineos). These fail intake or eligibility and are logged, never replaced.
- Survivorship bias applies, as in v2 and v5.

**Settings.** Calendar reference ETE.AT, time zone Europe/Athens, currency EUR, test years 2001–2026, and the 10% stale-price screen. Every other setting is identical to v5, run through `launch_v5.ps1` with the market code `gr`.

**Hypotheses.** G1–G4 are I1–I4 of `PROTOCOL-v5.md`, computed on the Greek panel alone with the same estimator, bootstrap and seed.

Greece will have perhaps 15–20 eligible stocks, against 278 for v5 Europe, so power is low. An interval that includes 0 is reported as inconclusive, not as evidence against the hypothesis. The Greek results are not pooled into the v5 headline.

## Not done in v6 (recorded so the omission is visible)

These were considered and deferred:
- a direct neural VaR/ES challenger (for example a quantile or expected-shortfall network);
- wavelet or multi-scale volatility models;
- 10-day horizons.

Each needs new estimation code and its own protocol.

## Execution

- **Part B** uses at most 4 workers, at BelowNormal priority. The MVSK processes are not touched.
- **Part A** is computed by `expansion/backtest_v6.R`, reading the stored stage B, J and JP forecast files. It writes `expansion/v6/backtests-v6.csv`, `capital-v6.csv` and `RESULTS-v6.md`.
- Only aggregate tables are committed.
