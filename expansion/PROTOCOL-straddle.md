# Delta-hedged straddle backtest (protocol, frozen before any P&L is computed)

## Status

Exploratory and retrospective. User question (2026-12-17): "can we make money trading options?", followed by a request to go ahead and report. The option-implied density study (PROTOCOL-impdens.md) showed that implied volatility is a strong input to the one-day density, while the GJR forecast still adds information beyond it. This protocol asks whether that, or the variance risk premium alone, turns into money on single-stock options after bid-ask costs. Research on historical data only, not a trading recommendation.

## Data

- Option chain: `Downloads/post-no-preference_options_master_option_chain.csv` (DoltHub post-no-preference/options, 9.9 GB, 2019-02-09 to 2026-08-20; columns date, symbol, expiration, strike, call/put, bid, ask, vol, delta and other Greeks). Not copied into the repo. A filtered extract (near-ATM rows, DTE 5 to 70) is written to `expansion/straddle/data/` (gitignored). Quote dates labelled Saturday or Sunday are moved to the previous Friday, as in `expansion/ivrv/build_panel.py`.
- Stock returns: `expansion/long-v1/returns-wide.csv` (Yahoo adjusted closes, daily log returns in percent). Not committed.
- Volatility forecast: the frozen GJR one-day σ for each test year from `expansion/long-v1/stageA2/origin-YEAR-gjr.rds`, with the stage B screen.
- Universe: stocks present in both the option chain and the US panel (current S&P 500 constituents, so survivorship applies).

## Trades

- Calendar: one trade cycle per ISO week. Entry is the first quote date of the week, exit the first quote date of the next week. Positions whose exit falls after 2026-08-20 are not opened.
- Contract: at entry, the expiry with DTE nearest 30 within [14, 60] (ties to the shorter), and the strike whose call delta is nearest 0.5 among strikes with both a call and a put quote that pass the entry filter (bid > 0, ask ≥ bid, relative spread ≤ 1 on each leg).
- Valuation: the same two contracts are valued at every quote date up to exit. If either is missing at exit, the position is dropped and the drop rate is reported. At exit a zero bid is allowed.
- Underlying level: S_k = C_mid − P_mid + K at each quote date k (put-call parity with zero rates and dividends, used only to scale the hedge).
- Hedge: the long straddle holds −Δ_k shares, Δ_k = call delta + put delta at quote date k (carried forward if the contract is not quoted that day), rebalanced at every quote date. Hedge P&L from k to k+1 is −Δ_k · S_k · (exp(R) − 1), where R is the stock's log return over the trading days in (k, k+1]. Stock trading costs, financing and margin are ignored.
- P&L per position, divided by S at entry (a return per dollar of underlying notional per week):
  - long at mid: (straddle mid at exit − straddle mid at entry + hedge) / S_0;
  - long at full spread: (sum of exit bids − sum of entry asks + hedge) / S_0;
  - short at full spread: (sum of entry bids − sum of exit asks − hedge) / S_0, and short at mid is minus long at mid;
  - half spread: the average of the mid and full-spread figures.

## Signal and portfolios

- Signal: s = log(σ_GJR / IV), with σ_GJR = √252 · GJR one-day σ for the day after entry (percent units converted), and IV the average quoted vol of the two legs at entry. A positive s means the model expects more volatility than the option price implies.
- P0 (variance risk premium): short every straddle, equal weight.
- P1 (signal long-short): each week, rank stocks by s into quintiles, long the straddles of the top quintile and short those of the bottom quintile, equal weight within each leg. The weekly return is the mean of the long leg plus the mean of the short leg, each at its own costs.
- Cost scenarios: mid, half spread, full spread.

## Inference

The unit is the week. For each portfolio and cost scenario: mean weekly return, annualised Sharpe ratio (√52), Newey–West t-statistic with 4 lags, a 95% interval for the mean from a circular block bootstrap over weeks (4-week blocks, 2,000 replications, seed 20261201), the worst week and the maximum drawdown of the cumulative return.

## Hypotheses (supported if the 95% interval excludes zero in the stated direction)

- S1. P0 at mid has a positive mean (the variance risk premium exists in this panel).
- S2. P0 at full spread has a positive mean.
- S3. P1 at mid has a positive mean (the GJR-minus-IV signal predicts hedged straddle returns).
- S4. P1 at full spread has a positive mean.

The answer to "can we make money" is "yes, on paper" only if S2 or S4 is supported and the result keeps its sign in both predeclared sensitivities. If only S1 or S3 holds, the answer is that the edge exists before costs but not after crossing the spread. The half-spread scenario is reported as an optimistic execution case and does not decide the answer.

## Sensitivities (predeclared)

- Lag: the signal is computed from the previous quote date before entry, with the fill still at the entry quotes.
- Period: 2024 to 2026 only, when quotes are daily.
- Descriptive only: P&L split by whether the stock had an IV crush (exit ATM vol at most 80% of entry vol) during the holding week. This split uses ex post information and only shows where the P&L comes from.

## Limits stated in advance

The quote snapshot time is undocumented, so a fill at the quoted bid or ask may not have been achievable. American exercise, dividends, borrow, margin and capacity are ignored. Parity-implied S is approximate. Weekly entry ignores intraday execution. Survivorship bias applies. The study is short (about 7.5 years of weeks) and every comparison is retrospective.

## Code

`expansion/straddle_extract.py` (one pass over the chain, writes the extract), `expansion/straddle_signal.R` (GJR σ for each stock-date, aggregates only), `expansion/straddle_backtest.py` (positions, portfolios, inference, `expansion/straddle/RESULTS-straddle.md` and aggregate CSVs). At most 4 BelowNormal processes, no GPU. Position-level files stay gitignored. Only weekly portfolio aggregates are committed.

## Deviations

Deviation 1 (code fix, 2026-12-17, before any portfolio P&L was computed or looked at). A 30-stock smoke run dropped 63% of positions because the extract kept only rows with 0.2 ≤ |delta| ≤ 0.8, so the entry strike disappeared once the stock moved during the week. The extract now keeps 0.02 ≤ |delta| ≤ 0.98. The design is unchanged.
