# Monthly volatility attribution and reserve expansion

All results use real market returns and prior historical evaluation dates. The three-filter roster stays at 61. The separate GJR reserve cohort now covers 13 names, taking total distinct exploratory GJR coverage to 74.

## Location and volatility

On 104,666 matched stock-days, replacing only the volatility path with the monthly-refit forecasts reduced mean 99% FZ0 by 0.11002 [0.07916, 0.14548] in loss-reduction units. Original training mean and degrees of freedom were held fixed. Replacing only the mean raised FZ0 by 0.00801 [0.00552, 0.01083]. Replacing both raised the volatility-only loss by 0.00308 [0.00124, 0.00528]. These are controlled forecast-component comparisons. The monthly volatility recursion still uses the innovations from its own fitted mean.

Volatility-only 99% FZ0 improved for 42 of 61 stocks. The pooled gain retained its sign under every single-stock or contiguous 20- or 40-day exclusion. Gains appeared during COVID stress, 2022 tightening and outside those windows. The stress partitions are retrospective. The 99% VaR hit rate fell from 2.00% to 1.46%, still above the target of 1%. The ES calibration interval also continued to exclude its target of zero.

An independent scoring implementation found that the previous scale/shape attribution used the monthly degrees of freedom in one NLL density calculation. The corrected file reconciles the NLL decomposition and leaves the original evidence available for audit. The previous VaR, ES and FZ0 calculations were unaffected.

## Reserve tests

On the original nine-name reserve cohort, monthly scale and mean with frozen shape gave 99% FZ0 of −0.08950 relative to the fully frozen baseline, with interval [−0.18425, +0.01900]. The sign is consistent with the larger cohort and the interval includes zero. Every shard’s symbol label was checked against its own telemetry before scoring. The worker initially carried missing symbols in the forecast rows. The verified summary repaired them from the file name and telemetry and checked realized returns on every matched forecast.

Issuer evidence aligns with the archive for the ORLY, PPG, TECH and TJX in-panel splits. Event-date adjusted absolute log returns ranged from about 0.010 to 0.039. The 13-name reserve replay retained all four added histories and passed the GJR fit and causal date checks. It took 30.88 seconds. These names were admitted on price and event evidence before their scores were computed. Historical security lineage beyond the investigated events remains a limitation. [ORLY split](https://corporate.oreillyauto.com/wp-content/uploads/2025/07/2025-IRS-Form-8937.pdf) · [PPG split](https://www.sec.gov/Archives/edgar/data/79879/000007987915000020/april2015dividendpressrele.htm) · [TECH split](https://investors.bio-techne.com/press-releases/detail/336/bio-techne-declares-cash-dividend-and-stock-dividend) · [TJX history](https://investor.tjx.com/investors/tjx-stock/stock-split-history)
