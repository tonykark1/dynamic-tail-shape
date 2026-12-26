# Checks for the V2R repair in expansion/garchx.R: Rscript --vanilla tests/test_v2r.R
source("R/shape.R"); source("expansion/ivrv.R"); source("expansion/impdens.R"); source("expansion/garchx.R"); set.seed(3)
# 1. pack / unpack round trip, including negative leverage
for (g in list(c(.05, .03, .06, .88), c(.1, .2, -.15, .7))) { q <- v2r_unpack(v2r_pack(g, 7)); stopifnot(max(abs(q$p[1:4] - g)) < 1e-10, abs(q$nu - 7) < 1e-10) }
# 2. every point of the search box is admissible
for (i in 1:5000) { q <- v2r_unpack(c(runif(1, -14, 3), runif(1, -6, 12), runif(2, -12, 6), runif(1, -9, 9))); stopifnot(q$p[1] > 0, q$p[2] >= 0, q$p[2] + q$p[3] >= -1e-12, q$p[4] >= 0, persist(q$p) < .9999, q$nu > 2.1, q$nu < 60) }
# 3. recovery at true (k, th), and never worse than the old fitter
n <- 8000; v <- exp(as.numeric(arima.sim(list(ar = .9), n, sd = .2))); kn <- runif(n) < .8; p <- c(.05, .04, .08, .87, 0); h <- numeric(n); e <- numeric(n); h[1] <- 1.4; k <- .05; th <- .4
for (i in 1:n) { if (i > 1) h[i] <- p[1] + (p[2] + p[3] * (e[i - 1] < 0)) * e[i - 1]^2 + p[4] * h[i - 1]; s <- if (kn[i]) exp((1 - th) * log(h[i]) / 2 + th * log(v[i]) / 2 + k) else sqrt(h[i]); e[i] <- s * rt(1, 6) * sqrt(4 / 6) }
a <- fit_v2r2(e, v, kn, c(.1, .05, .05, .8), 8, 1.4, k, th); b <- fit_v2r1(e, v, kn, c(.1, .05, .05, .8), 8, 1.4, k, th); print(a$p); nll <- function(f) gx_nll(e, gx_path(e, v, kn, f$p, f$p, 1.4), v, kn, f$nu, k, th)
cat("nll new - old", nll(a) - nll(b), "nu", a$nu, "\n"); stopifnot(a$conv == 0, nll(a) <= nll(b) + 1e-7, abs(a$p[4] - .87) < .03, abs(a$nu - 6) < .8)
cat("test_v2r: all checks passed\n")
