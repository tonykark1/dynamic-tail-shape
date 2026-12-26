# Checks for expansion/range.R. Run from the repository root: Rscript --vanilla tests/test_range.R
source("R/shape.R"); source("expansion/calib.R"); source("expansion/tailfix.R"); source("expansion/ivrv.R"); source("expansion/impdens.R"); source("expansion/garchx.R"); source("expansion/range.R"); set.seed(9)
# 1. five-day mean against a direct loop, with gaps
P <- matrix(rexp(120), 40); P[sample(120, 30)] <- NA; m <- mean5(P)
for (j in 1:3) for (i in 1:40) { w <- P[max(1, i - 4):i, j]; w <- w[is.finite(w)]; r <- if (length(w) < 3) NA else mean(w); stopifnot(isTRUE(all.equal(m[i, j], r)) || (is.na(m[i, j]) && is.na(r))) }
# 2. Parkinson units: driftless Brownian day with variance s2 gives mean PK = s2
s2 <- 2.5; steps <- 4000L; pk <- replicate(1500, { w <- c(0, cumsum(rnorm(steps, 0, sqrt(s2 / steps)))); diff(range(w))^2 / (4 * log(2)) }); cat("mean PK", mean(pk), "true", s2, "\n"); stopifnot(abs(mean(pk) / s2 - 1) < .06)
# 3. simulated range-driven stock: RX recovers the path and ignores the current day's range; an uninformative range gives d near 0
n <- 6000; pk <- numeric(n); h <- numeric(n); e <- numeric(n); h[1] <- 1
for (i in 1:n) { if (i > 1) h[i] <- .03 + .02 * e[i - 1]^2 + .55 * h[i - 1] + .7 * pk[i - 1]; e[i] <- sqrt(h[i]) * rt(1, 6) * sqrt(4 / 6); pk[i] <- .55 * h[i] * rgamma(1, 4, 4) }
f <- fit_rx(e, pk, 1:n, c(.05, .05, .05, .85), 8, 1); err <- mean(abs(f$sigma / sqrt(h) - 1)); cat("mean abs sigma error", err, "d / scale", f$p1[5], f$scale, "\n"); stopifnot(err < .04, abs(f$p1[5] * f$scale - .7) < .12)
pk2 <- pk; pk2[5000] <- 50; g <- fit_rx(e, pk2, 1:4000, c(.05, .05, .05, .85), 8, 1); g0 <- fit_rx(e, pk, 1:4000, c(.05, .05, .05, .85), 8, 1)
stopifnot(all(g$sigma[1:5000] == g0$sigma[1:5000]), g$sigma[5001] > g0$sigma[5001])   # no look-ahead, test ranges do not touch the fit
f0 <- fit_rx(e, sample(pk), 1:n, c(.05, .05, .05, .85), 8, 1); cat("d for a shuffled range", f0$p1[5], "\n"); stopifnot(f0$p1[5] < .05)
# 3b. a stored persistence above the search limit still gives an admissible fit
fb <- fit_rx(e, pk, 1:n, c(.05, .0469764, .0580867, .9239004), 8, 1); stopifnot(admissible(fb$p1), abs(mean(abs(fb$sigma / f$sigma - 1))) < .01)
# 4. real data: the range matrix is aligned (contemporaneous range tracks |return| better than its neighbours do)
if (file.exists("expansion/range/data/uk.csv.gz")) for (k in c("uk", "br")) { o <- range_origin(k, 2015L, 20L); a <- log(abs(o$e) + .1); q <- log(o$PK)
  co <- vapply(-1:1, function(L) { i <- 2:(o$n - 1); mean(vapply(seq_len(o$p), function(j) cor(a[i, j], q[i + L, j], use = "complete.obs"), 0.)) }, 0.)
  cat(k, "correlation of |return| with range at lag -1, 0, 1:", round(co, 3), "\n"); stopifnot(which.max(co) == 2L) }
cat("test_range: all checks passed\n")
