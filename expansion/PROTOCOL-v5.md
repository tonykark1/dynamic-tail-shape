# Expansion v5: international single stocks, a confirmatory test

Frozen 2026-12-02, before any price for these stocks was downloaded or scored. v5 asks whether the US single-stock findings hold for individual stocks in eleven other markets. The headline concern is the equity-specific 99% tail penalty: v4 found it in country equity ETFs but not in other asset classes. The design reuses v2 (`PROTOCOL.md`), the v3 joint models (`PROTOCOL-v3.md`), the v3.1 pooled joint model (`PROTOCOL-v3.1.md`) and the v4 hypothesis structure (`PROTOCOL-v4.md`) unchanged, except where stated below.

## Why this test is confirmatory

No stock in this universe has entered any analysis in this project, whether a price, a forecast or a score. Every earlier single-stock panel is US-listed. The hypotheses below are fixed before download. Calendar years overlap with earlier panels, but the instruments do not.

## Universe (fixed before download; `universe-international.csv`)

The universe is the current constituents of eleven large-cap indices as listed on 2026-12-02. The lists come from Wikipedia constituent tables, and for the Nikkei 225 from Nikkei's component page. In total there are 837 tickers with Yahoo exchange suffixes:

| Market | Index | Tickers | Calendar reference | Time zone | Currency |
|---|---|---:|---|---|---|
| uk | FTSE 100 | 100 | HSBA.L | Europe/London | GBp, GBP |
| de | DAX | 39 | SIE.DE | Europe/Berlin | EUR |
| fr | CAC 40 | 39 | TTE.PA | Europe/Paris | EUR |
| ch | SMI | 20 | NESN.SW | Europe/Zurich | CHF |
| nl | AEX | 25 | ASML.AS | Europe/Amsterdam | EUR |
| es | IBEX 35 | 35 | SAN.MC | Europe/Madrid | EUR |
| it | FTSE MIB | 40 | ENI.MI | Europe/Rome | EUR |
| se | OMX Stockholm 30 | 30 | VOLV-B.ST | Europe/Stockholm | SEK |
| jp | Nikkei 225 | 224 | 7203.T | Asia/Tokyo | JPY |
| au | S&P/ASX 200 | 200 | BHP.AX | Australia/Sydney | AUD |
| hk | Hang Seng | 85 | 0005.HK | Asia/Hong_Kong | HKD |

Cross-listed names are assigned to the market of their Yahoo exchange suffix, so Airbus (AIR.PA) is French and ArcelorMittal (MT.AS) is Dutch. **Survivorship bias** applies, exactly as in v2: the universe is today's constituents. A malformed ticker fails intake and is logged, never silently dropped.

## Changes from v2 and v4

- **One panel per market.** Each market is run as its own panel. It uses its local trading calendar, taken from the reference stock in the table, and a local currency screen. Eligibility, with a price on every reference session in the training window and test year, follows v2. M3's GAS coefficients and J3P's (A, B) are therefore pooled **within each market** per test year, rather than across all stocks.
- **Test years.** 2001–2026, with 1,000-session training windows (as in v4).
- **Screens before scoring.** The v2 degenerate-forecast rule is applied (GJR forecast below 0.05% per day). There is also one new rule, fixed now because Yahoo's non-US histories contain more stale quotes: a stock-origin is excluded if more than 10% of its training-window returns are exactly zero. Both rules use training-window inputs only.
- **Models.** As in v4:
  - M0, M1, M2, M3 and M6 under GJR and EWMA;
  - J1, J3, J4 and J5;
  - J3P and J3PR.

  The LSTM and portfolio layers are not run.

## Hypotheses (GJR set; all test years and markets pooled; matched stock-days; date-level means over the union of market calendars; 20-session circular block bootstrap, 2,000 replications, seed 20261201)

| | Estimand | Supported if |
|---|---|---|
| I1 | M3 − M1, log score | 95% interval above 0 |
| I2 | M3 − M1, 99% FZ0 | 95% interval above 0 (GAS worse): the equity tail penalty holds outside the US |
| I3 | D = (M3 − M1) − (J3 − J1), log score | 95% interval above 0 |
| I4 | F = (M3 − M1) − (J3P − J1), log score | 95% interval above 0 |

All four are reported together, each with its Bonferroni (98.75%) interval. The results are read as follows:
- I1 and I2 both supported: the density-versus-tail split is a property of single-stock equity returns, not of the US market.
- I2 not supported: the paper's equity-tail claim is narrowed to US stocks.
- I3 and I4 supported: the volatility mechanism holds internationally.

**Descriptive only:**
- the same contrasts by market and by region (Europe: uk, de, fr, ch, nl, es, it, se; Asia-Pacific: jp, au, hk);
- 2001–2012 and 2013–2026 separately;
- the share F / (M3 − M1) and J3P − J1;
- 97.5% FZ0.

## Execution

- Outputs go to `expansion/intl-v1/<market>/`, and the combined report to `expansion/intl-v1/RESULTS-v5.md`.
- Markets run one after another in the table's order. Each uses `run_long.py` (download, A, A2, screen, B) and then `run_v3.py` stages J and Q, with at most 4 BelowNormal workers.
- No new market starts more than 12 hours after launch. A market not started by then is reported as "not run", and the hypotheses use the markets that finished.
- The MVSK processes are not touched. Yahoo-derived prices and returns are not committed or redistributed; only aggregate tables are committed.

## Deviations

These are recorded with the date and reason.

- **2026-12-02, deviation 1: UK dividend units (found from intake diagnostics; no UK score was inspected).** The UK panel produced only 11 eligible stocks and 58 stock-origins, against 736 for Germany. The cause was the v2 adjustment-residual flag, which fired on a median of 63 sessions per UK stock. Yahoo applies London Stock Exchange dividends, which it reports in pence, to the adjusted close at 1/100 of their size. For BATS.L on 2026-10-01, the dividend implies an adjustment of 0.0149 in log terms, but Yahoo's adjusted close moves by 0.000148. As a result, the UK adjusted series are effectively price-only, and the flag rule excludes almost every UK stock-origin.
  - **Fix (GBp-quoted stocks only).** The adjusted close is rebuilt from the close and the dividends using Yahoo's own convention: before each ex-date, prices are multiplied by 1 − dividend / previous close.
  - **Mis-scaled records.** A dividend of at least 50% of the previous close is treated as a mis-scaled record. It is not applied, and its session is flagged, so the eligibility rule excludes the affected stock-origins. This hits BATS.L 1995–1998 (seven records) and DGE.L 1998 (one record).
  - **Check.** Offline, on the cached raw data, the median number of flagged sessions per UK stock falls from 63 to 0, with a maximum of 7 (BATS.L).
  - **Rerun.** The UK market is rerun from the cached raw files after the other markets have finished. The first UK run is kept as `intl-v1/uk-run1-dividend-bug/`. Other markets quote in whole currency units, and their flag counts were ordinary.


- **2026-12-03, Deviation 2 (retrospective record).** The early runs for France (fr) and Spain (es) in 2001–2003 and for the Netherlands (nl) in 2001–2002 failed because the Stage A2 origin bundles were missing. The B-score, J-joint and Q-pooled logs report failed reads of those bundles. No 2003 failure is recorded for the Netherlands. Separately, France's EWMA B-score jobs for 2019–2021 stopped in `fitgas` with `L-BFGS-B needs finite values of 'fn'`.
  - **Failed tasks by stage (`STATUS.json` / `STATUS-v3.json`).** France: 9 B-score (6 early, 3 EWMA), 3 J-joint and 3 Q-pooled. Spain: 6 B-score, 3 J-joint and 3 Q-pooled. Netherlands: 4 B-score, 2 J-joint and 2 Q-pooled. B-score counts are by filter and year. J-joint and Q-pooled counts are by year.
  - **Matched sample.** Stock-years affected by the early missing inputs are absent from the matched GJR sample. The later French failures remove the affected stock-years from EWMA-based comparisons only. No score from an affected task was inspected before the failure was logged. This entry formalizes failures recorded in the run logs.

- **2026-12-04, deviation 3: late markets (decided before any se, jp, au or hk price was downloaded).** The 12-hour cutoff stopped the original launch after Italy, so Sweden, Japan, Australia and Hong Kong were reported as "not run". By user decision on 2026-12-04, these four markets now run with the unchanged v5 pipeline and settings, using at most 4 BelowNormal workers. The new-market cutoff is extended to 48 hours.
  - **Primary record unchanged.** The seven-market European result already reported (commit 187605f, `RESULTS-v5.md`, `contrasts-v5.csv`) remains the v5 headline. The launcher's automatic report is switched off so those files are not overwritten.
  - **Asia-Pacific test (confirmatory).** No Asia-Pacific stock has been scored in this project. A1–A4 are I1–I4 computed on the jp, au and hk panels pooled. They use the same estimator, union calendar, bootstrap and seed. Each is supported if its 95% interval is above 0, with the Bonferroni interval reported alongside.
  - **Descriptive only.** The following are reported but not tested:
    - Sweden on its own;
    - eight-market Europe (with Sweden);
    - all eleven markets pooled;
    - each Asia-Pacific market separately.
  - **Outputs.** All of these go to `intl-v1/extension/`.
  - **Missing markets.** A market that fails intake entirely is reported as "not run", never replaced.
  - **Execution record (2026-12-04, logged after the run, before the extension report was read).** Intake: se 30/30, jp 224/224, au 194/200, hk 85/85 tickers downloaded. Failed GJR years, which drop out of every model and are never replaced:
    - se, jp and hk 2001–2003: Stage A2 origin bundles missing (too few stocks with a full training window), the same pattern as deviation 2.
    - au 2001–2002 and hk 2004–2006: stage B stopped in `fitgas` with `L-BFGS-B needs finite values of 'fn'` on thin early panels.
    - Stages J and Q fail in exactly the years whose GJR score file is missing.
    - EWMA only (not used by A1–A4): au 2009–2010 and 2013–2016 stopped with the same `fitgas` error.
