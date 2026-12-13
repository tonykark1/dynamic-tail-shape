# How to check the results

Run `python scripts/check_results.py` from the root. It uses only tracked tables and the Python standard library. It checks the six headline estimates and 95% intervals at the precision shown, the two international Bonferroni results for each region, the rounded attenuation percentages and the descriptive market comparison. It does not refit models.

## Sample definitions

The main table uses 1995–2012 for the US, seven European markets and three Asia-Pacific markets. The US protocol records a limited smoke test and a screen added after the initial results. The [unscreened estimates](../expansion/long-v1/RESULTS-unscreened.md) have the same signs. The pooled joint US comparison was retrospective.

The [market comparison](market-results.csv) uses all available US years (1995–2026), 11 international markets including Sweden and four later markets (Canada, India, South Korea and Brazil). Greece was a separate study. Adding its 65,345 observations yields 7,413,289 for the broader 17-market comparison. The 16-market summary is descriptive. Its 95% intervals are pointwise, without an adjustment across markets.

- US results come from long-v1/summary.csv, GJR, M3 minus M1, all years and 20-session blocks.
- The seven European markets use intl-v1/contrasts-v5.csv. Sweden, Japan, Australia and Hong Kong use intl-v1/extension/contrasts-extension.csv. Each comparison matches all five models on stock and date.
- Canada, India, South Korea and Brazil use v7/v7-confirm-XX/contrasts.csv, M3_L minus M1_L, with all 12 forecasts required. These comparisons use a different matching set. Paths in this list are relative to expansion/.
- Counts refer to distinct symbols within each market after matching. The South Korean panel has 187 matched symbols, compared with 188 in the diagnostics before matching. The check script verifies the sum of symbol counts. Recounting symbols requires the local scoring archive.
- Log_gain is the dynamic minus fixed log score. Positive FZ99_change indicates a worse joint VaR/ES forecast. Lower95 and Upper95 refer to FZ99_change.

## Verification scope

All nine R tests passed on Windows with R 4.6.1, data.table, Rcpp and Rtools45. Run each tests/test_*.R file from the project root using Rscript --vanilla. The regional point estimates and intervals were recalculated from local saved scores using date means and 2,000 circular bootstrap draws of 20-session blocks with seed 20261201. The paper uses matched forecasts from surviving constituents. These checks do not address survivorship bias or provide a prospective test.

The original run manifests refer to historical files before local paths were removed. The source snapshot excludes Git history, raw panels and the separate forecast archive. The paper's evidence index lists repository paths. The Markdown manuscript links directly to the files.
