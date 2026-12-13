# Expansion v4: cross-asset confirmatory test

Frozen 2026-12-01, before any price in this universe was downloaded or scored. v4 asks whether the stock-level findings carry over to other asset classes. It reuses the v2 rolling-origin design (`PROTOCOL.md`), the v3 joint models (`PROTOCOL-v3.md`) and the v3.1 pooled joint model (`PROTOCOL-v3.1.md`) unchanged, except where stated below.

## Why this test is confirmatory

No instrument in this universe has entered any analysis in this project, whether a price, a forecast or a score. All earlier panels (10, 47, 61, 111 and 483 names) are US single stocks. The hypotheses below are fixed before download.

## Universe (fixed before download; `universe-cross-asset.csv`)

67 instruments in six classes. Apart from crypto, they are US-listed, USD-denominated exchange-traded funds that launched by 2008, so that most have at least 14 test years.

| Class | Tickers |
|---|---|
| Country and regional equity (31) | EWA EWC EWD EWG EWH EWI EWJ EWK EWL EWM EWN EWO EWP EWQ EWS EWU EWW EWY EWT EWZ EZA EEM EFA FXI ILF EPP EZU VGK VWO EIS TUR |
| Bonds (10) | TLT IEF LQD TIP AGG HYG EMB MBB BWX MUB |
| Commodities (12) | GLD IAU SLV USO UNG DBC DBA DBB DBO DBE DBP GSG |
| Currencies (8) | FXE FXY FXB FXA FXC FXF UUP UDN |
| Real estate (4) | IYR RWR ICF RWX |
| Crypto (2) | BTC-USD ETH-USD |

Money-market-like funds (SHV, SHY, BIL, MINT) are excluded in advance, because their daily volatility sits near the v2 degenerate-forecast threshold by construction. Continuous futures are not used, because roll jumps would contaminate tail estimates. The commodity ETFs embed their rolls as investable returns.

## Changes from v2

- **Intake.** Instrument type may be EQUITY, ETF or CRYPTOCURRENCY. Every other screen is unchanged: currency USD, provider identity, finite positive adjusted prices, and unique, increasing dates.
- **Calendar.** As in v2, the New York trading calendar of the KO reference series. Crypto trades every day, so weekend and holiday returns accumulate into the next New York session.
- **Test years.** 2001–2026, with 1,000-session training windows. An instrument enters a year only under the v2 eligibility rules.
- **Degenerate-forecast screen.** The v2 rule is applied automatically after stage A2 and before any scoring. An instrument-year is excluded if its GJR volatility forecast anywhere in the training or test window falls below 0.05% per day.
- **Pooling.** As in v2, M3's GAS coefficients and J3P's (A, B) are pooled across all instruments eligible that year, whatever their class.

## Models

These are unchanged:
- M0, M1, M2, M3 and M6 under GJR and EWMA (stage B);
- J1, J3, J4 and J5 (stage J);
- J3P and J3PR (stage Q).

The LSTM and portfolio layers are not run.

## Hypotheses (GJR set; all test years 2001–2026; matched instrument-days; date-level means; 20-session circular block bootstrap, 2,000 replications, seed 20261201)

| | Estimand | Supported if |
|---|---|---|
| X1 | M3 − M1, log score | 95% interval above 0 |
| X2 | M3 − M1, 99% FZ0 | 95% interval above 0 (GAS worse) |
| X3 | D = (M3 − M1) − (J3 − J1), log score | 95% interval above 0 |
| X4 | F = (M3 − M1) − (J3P − J1), log score | 95% interval above 0 |

All four are reported together. A Bonferroni check (98.75% intervals) is reported next to each. The results are read as follows:
- X1 and X2 both supported: the split between density and tail scores generalizes beyond US single stocks.
- X3 and X4 both supported: the volatility mechanism generalizes.
- Anything else is reported as found, and the paper says which parts do not generalize.

**Descriptive only:**
- the same contrasts by asset class;
- 2001–2012 and 2013–2026 separately;
- the share F / (M3 − M1);
- the 90% Model Confidence Set;
- the EWMA filter;
- breach rates.

With so few instruments per class (crypto has two), the class results support no claims.

## Execution

The output folder is `expansion/cross-asset-v1/`. The drivers are `run_long.py` (stages 0, A, A2, screen, B) and `run_v3.py` (stages J, Q, R), selected with the environment variables `EXP_OUT`, `EXP_UNIVERSE`, `EXP_YEARS`, `EXP_INSTRUMENTS` and `EXP_SCREEN`. Limits as before: at most 4 BelowNormal workers, checkpoints, resume, STATUS files and local commits only. Yahoo-derived prices and returns are not committed or redistributed. Only aggregate tables are committed.

## Deviations

These are recorded with the date and reason.
