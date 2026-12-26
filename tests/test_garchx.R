# Checks for expansion/garchx.R. Run from the repository root: Rscript --vanilla tests/test_garchx.R
source("R/shape.R"); source("expansion/ivrv.R"); source("expansion/impdens.R"); source("expansion/garchx.R"); set.seed(5)
rpath <- function(e, v, known, p0, p1, h1) { h <- numeric(length(e)); h[1] <- h1   # independent plain R version
  for (i in 2:length(e)) { p <- if (known[i]) p1 else p0
    h[i] <- p[1] + p[2] * e[i - 1]^2 + p[3] * e[i - 1]^2 * (e[i - 1] < 0) + p[4] * h[i - 1] + if (known[i]) p[5] * v[i] else 0 }
  h }
n <- 800; e <- rnorm(n); v <- exp(rnorm(n, 0, .3)); known <- runif(n) < .6
p0 <- c(.05, .04, .08, .85, 0); p1 <- c(.02, .02, .05, .4, .5); h <- gx_path(e, v, known, p0, p1, 1.3)
# 1. recursion and likelihood against independent R code
stopifnot(max(abs(h - rpath(e, v, known, p0, p1, 1.3))) < 1e-12)
lv <- log(h); lv[known] <- .7 * log(h[known]) + .3 * log(v[known]) + 2 * .1; z <- e / exp(lv / 2)
dstd <- dt(z / sqrt(4 / 6), 6, log = TRUE) - .5 * log(4 / 6)
stopifnot(abs(gx_nll(e, h, v, known, 6, .1, .3) + mean(dstd - lv / 2)) < 1e-12)
# 2. no look-ahead: h[i] depends on e only up to i - 1
e2 <- e; e2[400] <- 9; h2 <- gx_path(e2, v, known, p0, p1, 1.3); stopifnot(all(h2[1:400] == h[1:400]), h2[401] != h[401])
# 3. parameter recovery on a long two-regime simulation. The implied variance has AR 0.6: at 0.97 b and d are only
#    weakly separable (d / (1 - b) is identified), so there the check is the likelihood ratio.
for (ar in c(.6, .97)) {
N <- 20000; kn <- rep(c(FALSE, TRUE), each = N / 2); vv <- exp(as.numeric(arima.sim(list(ar = ar), N, sd = if (ar < .9) .4 else .1))); hh <- numeric(N); ee <- numeric(N); hh[1] <- 1
inn <- rt(N, 6) * sqrt(4 / 6); ee[1] <- inn[1]
for (i in 2:N) { p <- if (kn[i]) p1 else p0; hh[i] <- p[1] + (p[2] + p[3] * (ee[i - 1] < 0)) * ee[i - 1]^2 + p[4] * hh[i - 1] + if (kn[i]) p[5] * vv[i] else 0; ee[i] <- sqrt(hh[i]) * inn[i] }
f <- fit_gx(ee, vv, kn, c(.05, .05, .05, .85), 8, 1); print(rbind(f$p0, f$p1)); cat("nu", f$nu, "\n")
hf <- gx_path(ee, vv, kn, f$p0, f$p1, 1); ll <- function(h, nu) gx_nll(ee, h, vv, kn, nu, 0, 0)
cat("ar", ar, "nll fit", ll(hf, f$nu), "truth", ll(hh, 6), "mean abs sd error", mean(abs(sqrt(hf / hh) - 1)), "\n")
stopifnot(f$two, abs(f$p0[4] - .85) < .05, abs(f$nu - 6) < 1, ll(hf, f$nu) <= ll(hh, 6), 2 * N * (ll(hh, 6) - ll(hf, f$nu)) < qchisq(.999, 10))   # LR against the truth, 10 parameters
if (ar < .9) stopifnot(abs(f$p1[5] - .5) < .12, abs(f$p1[4] - .4) < .12)
}
# 4. sparse quotes fall back to one regime
f1 <- fit_gx(e, v, seq_len(n) > n - 100, c(.05, .05, .05, .85), 8, 1); stopifnot(!f1$two, identical(f1$p0, f1$p1))
# 4b. too few days without a quote: that regime keeps the stored coefficients
f2 <- fit_gx(e, v, seq_len(n) > 5, c(.05, .05, .05, .85), 8, 1); stopifnot(f2$two, !f2$free0, max(abs(f2$p0 - c(.05, .05, .05, .85, 0))) < 1e-12)
# 5. real data (skipped without the local archive): stored coefficients reproduce the frozen GJR path; the blend reproduces V2
if (file.exists("expansion/long-v1/stageA2/origin-2024-gjr.rds")) {
  o <- iv_origin(2024L, 1L, 12L); C <- gjr_coef(o$symbols, 2024L); s <- readRDS("expansion/impdens/stage/impdens-2024.rds")
  dev <- max(vapply(seq_len(o$p), function(j) { q <- c(C[j, ], 0)
    max(abs(sqrt(gx_path(o$e[, j], o$v[, j], o$known[, j], q, q, o$sig[1, j]^2)) / o$sig[, j] - 1)) }, 0.))
  cat("GJR path max relative deviation", dev, "\n"); stopifnot(dev < 1e-6)
  k <- s$fits$kappa_v2; th <- s$fits$theta_v2; m <- v2_mult(o$D, o$known, k, th); z2 <- o$z / m; nu <- constant(z2[o$train, ])
  a <- gx_nll(o$e[o$train, 1], o$sig[o$train, 1]^2, o$v[o$train, 1], o$known[o$train, 1], nu[1], k, th)
  stopifnot(abs(a + mean(lf(z2[o$train, 1], nu[1]) - log(o$sig[o$train, 1] * m[o$train, 1]))) < 1e-10)
  r <- as.data.table(evaluate(z2, o$mu, o$sig * m, matrix(nu, o$n, o$p, byrow = TRUE), o$targets))
  r[, `:=`(date = o$test_dates[i - 1000L], symbol = o$symbols[asset])]
  x <- merge(r[, .(date, symbol, a = log_density)], s$rows[model == "V2", .(date, symbol, b = log_density)], by = c("date", "symbol"))
  cat("V2 rows", nrow(x), "max log-score deviation", max(abs(x$a - x$b)), "\n"); stopifnot(nrow(x) == nrow(r), max(abs(x$a - x$b)) < 1e-6)
}
cat("test_garchx: all checks passed\n")
