# Cboe input for PROTOCOL-oi.md

- File: `../cboe_data/cboe_vol_panel.csv` (not in the repo; Cboe data are not redistributed). Override the path with the env var `CBOE_PANEL`.
- Rebuild: `Rscript scripts/get_cboe_vol_data.R ../cboe_data`. The script reads `https://cdn-api.cboe.com/api/global/us_indices/daily_prices/<SYM>_History.csv`.
- Downloaded: 2026-12-11. The panel has 9,341 rows, 1990-01-02 to 2026-12-10.
- SHA-256: `fd72bd08cf9f7e7e7daf5f9bf2529fbbd3e7a8627057960c5f86d6b38b116718`
- Gates passed at download: sorted dates, no duplicates, positive values.
- Bad prints found after download (not removed):
  - VVIX 2006-03-15 to 2006-03-21 (15.71–37.93) and 2006-11-13 (36.14). They are outside every VVIX window used here (test years 2011 onwards).
  - VIX9D on 2019-09-23 (9.83 against a VIX of 14.91). VIX9D is not used.
