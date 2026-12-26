# Cross-check of the dynamic-shape filter against the GAS package

Date: 2026-12-26. Retrospective, on inspected data. Code: `scripts/crosscheck_gas.R` and `scripts/crosscheck_optimum.R`. Results: `crosscheck/gas.csv` and `crosscheck/optimum.csv` (aggregates per market-year). Software: R 4.6.1, `GAS` 0.4.3 (Ardia, Boudt and Catania, 2019, doi:10.18637/jss.v088.i06).

## What is comparable

The `sstd` distribution of `GAS` with location 0, scale 1 and skewness 1 is the unit-variance Student-t of `R/shape.R`. The two differ in the range allowed for the degrees of freedom, [2, 50] in `GAS` and [2.1, 60] here, so the package cannot run our filter unchanged. Two comparisons are made. On our range, the recursion is rebuilt from the package's compiled score and our link. On the package's range, `GAS` runs entirely on its own, and `R/shape.R` runs with only the range constants replaced.

## Result

17 markets, test years 2008, 2015 and 2022: 51 market-years, 3,616 stock-years, 905,282 test stock-days.

| Quantity | Largest difference |
|---|---:|
| Score | 2.5e-15 |
| Degrees of freedom, our range | 2.6e-13 |
| Degrees of freedom, range of `GAS` | 2.4e-13 |

The check fails when it should. A score without the unit-variance term changes the degrees of freedom by up to 2.3, and an error of 0.001 in B by 0.011.

The range matters little for the log score (GAS minus fixed +0.003604 with ours, +0.003795 with the package's). It matters more for 99% FZ0 (+0.007128 and +0.008634), because a few stock-days dominate that average. Without the single most divergent stock-day of each market-year the values are +0.007306 and +0.006457.

## Finding 1: some yearly fits stopped at a local optimum

`fitgas()` starts its search from two points. A second search with another optimiser and more starts was run on all 420 stored market-years. It found a better (A, B) in 13, of which 3 are negligible (gain below 3e-7 per observation). Rescoring those 13 changes the pooled GAS-minus-fixed difference by +0.0000145 in log score and +0.0000170 in 99% FZ0, against published values of +0.00381 and +0.00337. The conclusions do not change. Fitted (A, B) of single years should be read with care. Published results are left as they are, and `fitgas()` is also unchanged because the 2027 forward test froze it.

## Finding 2: vendor price errors in the test data

The intake screen looks for adjustment problems in the training window, not for errors on test days. Nine scored stock-days have a log return beyond 150% in absolute value: CMIG4.SA 2006-05-09, LOGN.SW 2001-01-08, CIPLA.NS 2003-11-26 and 2003-12-25, PCT.L 2011-04-29 and 2013-01-02, BKT.MC 2004-03-02 and 2005-03-31, FER.MC 2004-10-27. Raw records were opened for CMIG4.SA, PCT.L (2011) and BKT.MC (2005), and show unit or scale errors. The other six are inferred from the size of the move. HOLN.SW on 2025-06-16 is an unadjusted spin-off, below that threshold.

99% FZ0 differences with and without the nine days (20-session block bootstrap, 2,000 replications):

| Markets | Contrast | Published | Without the nine days |
|---|---|---|---|
| All 17 | GAS minus fixed | +0.00337 [+0.00248, +0.00436] | +0.00333 [+0.00247, +0.00428] |
| All 17 | Range-based minus GJR | -0.02948 [-0.03740, -0.02320] | -0.02991 [-0.03775, -0.02358] |
| Seven European | GAS minus fixed | +0.00353 [+0.00191, +0.00559] | +0.00296 [+0.00195, +0.00414] |
| Canada, India, Korea, Brazil | GAS minus fixed | -0.00110 [-0.00333, +0.00079] | -0.00025 [-0.00132, +0.00079] |

The effect on the pooled log score is about 1e-6. This removes only the scored days. The errors also enter later volatility states and training windows, and smaller errors remain, so it is a sensitivity check and not a repair of the data. The 2027 forward test has a fixed rule for such days (Addendum 2 of `expansion/PROTOCOL-forward-2027.md`).
