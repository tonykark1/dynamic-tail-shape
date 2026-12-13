# Option-implied tails vs realised tails (quick study, 11 Dec 2026)

## Data
- Options: DoltHub `post-no-preference/options`, table `option_chain`. 115.8M rows from Feb 2019 to Aug 2026.
- Returns: `dynamic-tail-shape/expansion/long-v1/returns-wide.csv`, 489 US large caps.
- `build_panel.py` makes `out/implied_moments_30d.csv.gz` in one streaming pass:
  - 924,181 stock-days, 2,089 stocks.
  - For each stock-day it keeps the expiry closest to 30 days (14–60 days allowed).
  - From that expiry it records the at-the-money IV and the IVs at the 25-delta put and call. It then computes the risk reversal (`rr25`, a skew measure) and the butterfly (`bf25`, a measure of smile curvature, used here as a proxy for tail thickness).
  - Filters: bid > 0, ask ≥ bid, 0 < IV < 5, quote before expiry, relative spread ≤ 1. Weekend dates are moved back to Friday.

## Design
The hypotheses were written into `tail_study.py` before anything was run.
- **Sampling:** once a month, using the last options date of each month. 90 months (Feb 2019 – Jul 2026), 482 stocks, 29,623 stock-months.
- **Tail day:** a day in the next 63 trading days where |r| / σ > 3. σ is the trailing 63-day volatility, so the count measures tail shape rather than the level of volatility.
- **Left-tail day:** r / σ < −3.
- **Tests:** Fama–MacBeth regressions on cross-sectional ranks, and monthly Spearman correlations. All t-statistics use Newey–West with 3 lags.

## Results
| Question | Evidence | Verdict |
|---|---|---|
| H1: smile curvature (`bf25/ATM`) predicts tail days beyond historical kurtosis | Spearman 0.009 (t 1.1). Fama–MacBeth t 1.1. With ATM IV and realised vol as controls, t 2.2. | Not supported. Only marginal once vol is controlled. |
| H2: a more negative skew (`rr25/ATM`) predicts left-tail days | Spearman −0.032 (t −3.1); negative in 67% of months. With ATM IV and realised vol as controls, t −0.2. | Supported on its own, but no information beyond the level of vol. |
| Not hypothesised in advance: ATM IV relative to trailing realised vol | ATM slope +0.45 tail days per 1 SD of rank (t 10.9); realised vol −0.70 (t −6.4). Left tails: +0.24 (t 9.1). | Very strong. |

The average stock has 1.56 tail days per 63 days. A normal distribution would give 0.17.

## Interpretation
- **The useful information in options is the IV level, not the shape of the smile.** When implied vol is high relative to recent realised vol, the stock has many more "3σ" days in the next quarter. Most likely the market is pricing in events it already knows are coming, such as earnings. A model that only sees past returns counts those days as fat tails.
- **This matters for dynamic-ν.** Some of the tail dynamics that a returns-only GJR-t/GAS model estimates may really be scheduled jumps that option prices already anticipate. That is the "information returns cannot reveal" part of the Phase 1 split, measured here on real data.
- **Next checks:**
  1. Control for earnings dates. If the IV/RV effect disappears, it is the earnings calendar.
  2. Feed log(IV/RV) into the GAS ν update as an extra input, and score it with FZ0 at 99%.

## Caveats
- **The IV/RV result was not pre-registered**, so treat it as a discovery to confirm.
- **The sample is 2019–2026**, and up to 2024 the options data covers about 3 days a week.
- **The universe is today's large caps**, so it has survivorship bias.
- **Contracts are picked by nearest delta** rather than interpolated.
