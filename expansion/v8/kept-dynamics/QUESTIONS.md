# A5: the v8 panel-years where tuning kept dynamics at the 99% target

Written on 2026-12-11, before any of the statistics below were computed. The inputs already exist: the v8 stage D files, `chosen.csv` and `validation-dynamic.csv`. This is retrospective and descriptive. v8 itself has had multiple looks (PROTOCOL-v8.md), so nothing here is confirmatory.

**Unit:** equity panel-year at target f99, 17 panels and 420 panel-years. ETF/crypto is reported separately.
- **Kept:** tuning chose D1–D7.
- **Static:** tuning chose D0. In those years M3S_f99 equals M1S_f99 by construction.

**Questions:**

1. **Payoff.** In kept panel-years, is the test-year 99% FZ0 of M3S_f99 below M1S_f99?
   - Statistic: the mean of panel-year means, with a 95% bootstrap interval over panel-years (2,000 reps, seed 20261211, resampling panel-years).
   - Also the share of kept panel-years where dynamics helped.
2. **Validation signal.** Does the validation margin VD[D0] − VD[chosen] predict the test-year gain?
   - Spearman correlation and terciles of the margin.
3. **Who keeps dynamics?** The share kept, by market, region and era (1995–2007, 2008–09, 2010–19, 2020, 2021–26), and by panel size (N stocks).
   - Also, by kept vs static: the untuned pooled (A, B) from `ab_ref`, and the untuned test-year contrast M3_L − M1_L at 99%.
4. **Persistence.** The chosen B in kept years, compared with the Phase 1 finding that the B ≤ 0.98 cap binds for persistent tails.
   - v8's search allows B ≤ 0.995, so: the share of kept years at B ≥ 0.98.
   - Does payoff differ between B ≥ 0.98 and B < 0.98?
5. **Which design.** Payoff by chosen design: D1–D7, i.e. pooled, target-trained, censored driver, per-stock and half-pooled.

**Expectation, written before computing.** Keeping dynamics does not pay on average: the mean payoff is ≥ 0, or its interval includes 0. The validation margin is at best weakly related to the test gain (Spearman < 0.2).
