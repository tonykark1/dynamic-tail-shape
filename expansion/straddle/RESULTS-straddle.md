# Can we make money trading these straddles?

**Neither strategy passed.** The forecast ranking separated winners from losers at midpoint prices, but even half the quoted execution cost overwhelmed the difference. Selling every straddle showed no reliable gain even at midpoint. These results apply to the two weekly rules tested, with no evidence here supporting live deployment.

**8 February 2019 – 17 August 2026** · 392 weekly cycles · 488 US stocks · 89,498 usable positions

## What the trades earned

Average weekly profit or loss in basis points of underlying notional. One basis point equals $1 per $10,000. The ranking strategy uses $10,000 **on each side** for that conversion, twice the gross exposure of the short-only strategy. These figures are not returns on account equity or margin.

| Strategy | Midpoint | Half cost | Full cost | 95% interval at full cost |
|---|---:|---:|---:|---:|
| Sell every straddle | −2.92 | −74.98 | −147.03 | −168.27 to −129.43 |
| Buy high forecast/IV, sell low | +19.34 | −134.14 | −287.62 | −318.27 to −263.08 |

Each week we selected near-the-money calls and puts with the same strike and expiry closest to 30 days, held to the next weekly entry and rebalanced the stock hedge on quote dates. The ranking compares annualized next-day GJR volatility with average call and put implied volatility. It buys the highest fifth and sells the lowest fifth, equally weighted within each side. Full cost buys at the ask and sells at the bid at both entry and exit. Half cost is halfway between that outcome and midpoint fills.

**The execution hurdle.** The ranking earned $19.34 at midpoint per $10,000 on each side. Crossing the quotes cost $306.96 on average, leaving a $287.62 loss. Break-even would require paying at most 6.3% of that cost, before stock trading, financing or fees. This calculation assumes the same trades and no missed fills. It does not show that limit orders could achieve those prices.

Only S3 passed the frozen test. Its midpoint interval was +15.52 to +23.43 bp. S1 failed with −12.37 to +4.93 bp. Both full-cost hypotheses S2 and S4 failed. Both strategies lost on average at full cost in every calendar year, including the partial years. The worst full-cost weeks began 9 March 2020 for short-only (−1,227 bp) and 16 March 2020 for the ranking (−1,793 bp).

## How much confidence to place in the result

- **Timing matters.** Using the previous quote for the signal cut the midpoint gain to 6.51 bp and left −299.17 bp at full cost. The previous quote can be several days old. In 2024–2026 alone the ranking earned +20.02 bp at midpoint and −319.80 bp at full cost. Short-only lost 160.08 bp at full cost in that period.
- **Missing exits are the biggest limitation.** The corrected 30-stock check still lost 56.4% of positions. Across the full panel, 83,141 of 172,639 candidates were unusable (48.2%). In 78,628 cases the filtered chain had no quote at any strike for the selected expiry on the exit date. The original script ranks only completed trades, using information unavailable at entry. This makes the results conditional on coverage.
- **Additional coverage check.** Outside the frozen plan, we required at least 11 usable outcomes in the previous 12 candidate trades for that stock and ranked before checking current exits. Among 78,648 candidates across 304 stocks, only 2.43% were missing. We still omitted these missing outcomes from leg averages. Short-only averaged −148.59 bp at full cost over 380 weeks. The ranking averaged +19.32 bp at midpoint and −291.59 bp at full cost over 379 weeks. Better coverage did not change the verdict.
- **Volatility drops.** Among 3,714 positions flagged for a decline of at least 20% in quoted IV, short-only averaged +122.14 bp at midpoint and −90.86 bp at full cost. Other positions averaged −7.35 and −147.33 bp. These are position averages using future information. Four nonpositive entry IVs contaminate this flag. Excluding them gives −89.96 bp for the flagged group at full cost. This is not an earnings-calendar exclusion.

The source lacks verified intraday timestamps. Sparse quotes, stale hedges, approximate stock levels from put-call parity, adjusted close returns and a current-constituent universe limit interpretation. Exercise, borrowing, capacity and margin are unmodeled. The intervals measure variation across weeks and cannot correct selection or timing bias. The next useful evidence would be synchronized two-sided quotes and actual fills for liquid contracts with continuous expiry coverage.

## Statistical appendix

The run used protocol 202cbb9 with the wider delta filter in 7aa23a3. Stocks were processed in batches of 35 on a common quote calendar. The ranking required 50 available signals per week. Of the usable positions, 88,668 had a valid current signal. Confidence intervals use 2,000 circular four-week block resamples. Newey–West statistics use four lags. Drawdowns use additive weekly P&L in bp at constant notional, without compounding. The lag has no effect on short-only.

P0 denotes short-only and P1 denotes the ranking. An asterisk marks an interval excluding zero. Sharpe ratios are annualized.

| Variant | Portfolio | Cost | Weeks | Mean bp/week [95% CI] | NW t | Sharpe (ann.) | Worst week bp | Max drawdown bp |
|---|---|---|---:|---:|---:|---:|---:|---:|
| main | P0 | mid | 392 | -2.92 [-12.37, +4.93] | -0.64 | -0.27 | -553.2 | 2377.4 |
| main | P0 | half | 392 | -74.98 [-89.55, -62.88]\* | -10.18 | -5.67 | -889.9 | 29358.1 |
| main | P0 | full | 392 | -147.03 [-168.27, -129.43]\* | -13.36 | -8.55 | -1226.6 | 57560.9 |
| main | P1 | mid | 392 | +19.34 [+15.52, +23.43]\* | +9.31 | +3.33 | -192.4 | 192.4 |
| main | P1 | half | 392 | -134.14 [-148.25, -122.18]\* | -18.15 | -11.95 | -992.6 | 52469.7 |
| main | P1 | full | 392 | -287.62 [-318.27, -263.08]\* | -18.49 | -13.19 | -1792.8 | 112544.0 |
| lag | P0 | mid | 392 | -2.92 [-12.37, +4.93] | -0.64 | -0.27 | -553.2 | 2377.4 |
| lag | P0 | half | 392 | -74.98 [-89.55, -62.88]\* | -10.18 | -5.67 | -889.9 | 29358.1 |
| lag | P0 | full | 392 | -147.03 [-168.27, -129.43]\* | -13.36 | -8.55 | -1226.6 | 57560.9 |
| lag | P1 | mid | 391 | +6.51 [+3.12, +10.52]\* | +3.42 | +1.29 | -94.3 | 320.5 |
| lag | P1 | half | 391 | -146.33 [-160.03, -134.18]\* | -19.87 | -13.65 | -818.3 | 57145.8 |
| lag | P1 | full | 391 | -299.17 [-327.52, -274.76]\* | -19.70 | -14.34 | -1565.4 | 116832.5 |
| 2024-2026 | P0 | mid | 136 | -3.12 [-12.30, +4.97] | -0.69 | -0.38 | -497.2 | 825.7 |
| 2024-2026 | P0 | half | 136 | -81.60 [-94.13, -70.86]\* | -12.92 | -9.10 | -598.8 | 11022.7 |
| 2024-2026 | P0 | full | 136 | -160.08 [-178.83, -143.37]\* | -16.02 | -14.55 | -700.4 | 21651.4 |
| 2024-2026 | P1 | mid | 136 | +20.02 [+14.32, +25.98]\* | +6.46 | +4.33 | -70.3 | 90.3 |
| 2024-2026 | P1 | half | 136 | -149.89 [-164.32, -135.73]\* | -17.95 | -18.56 | -265.0 | 20286.1 |
| 2024-2026 | P1 | full | 136 | -319.80 [-349.29, -291.77]\* | -19.06 | -21.81 | -518.2 | 43297.1 |
