# Tests for expansion/oi.R (PROTOCOL-oi.md). Run from the repository root: Rscript --vanilla tests/test_oi.R
source("R/shape.R"); source("expansion/oi.R")
# 1. lag_align uses strictly earlier dates, carries forward over gaps, and drops stale values
p <- data.frame(date = as.Date(c("2020-01-02", "2020-01-03", "2020-01-06", "2020-01-20")), X = c(10, NA, 12, 13))
d <- as.Date(c("2020-01-02", "2020-01-03", "2020-01-06", "2020-01-07", "2020-01-17", "2020-01-21"))
stopifnot(identical(lag_align(p, "X", d), c(NA, 10, 10, 12, NA, 13)))   # 01-17 is 11 days after 01-06
# 2. gs_vec finds per-component minima
m <- c(-.3, .2, .7); stopifnot(max(abs(gs_vec(function(x) (x - m)^2, -1, 1, 3) - m)) < 1e-6)
# 2b. the per-stock fast path of nll_cols equals the matrix path
set.seed(10); zz <- matrix(rt(300, 5), 100); lmx <- matrix(rnorm(300, 0, .1), 100); ee <- c(-1, 0, 1)
stopifnot(max(abs(nll_cols(zz, lmx, ee) - nll_cols(zz, lmx, matrix(ee, 100, 3, byrow = TRUE)))) < 1e-12,
          max(abs(nll_cols(zz, 0, ee) - nll_cols(zz, 0, matrix(ee, 100, 3, byrow = TRUE)))) < 1e-12)
# 3. with no dynamics, the shape fit reproduces the per-stock ML nu of constant()
set.seed(11); n <- 1000; p <- 6; nu <- c(3.5, 4, 5, 6, 8, 12)
z <- sapply(nu, function(v) rt(n, v) * sqrt((v - 2) / v)); v1 <- constant(z)
f <- inner_fit(z, matrix(0, n, p), rep(0, n), 0, 0, eta(v1), scale = FALSE, shape_dyn = FALSE)
stopifnot(max(abs(shape(f$et) - v1) / v1) < 1e-4)
# 4. scale model recovers a true pooled slope; shape model recovers the sign of a true shape driver
set.seed(12); n <- 1000; p <- 40; U <- matrix(0, n, p)
for (j in 1:p) U[, j] <- as.vector(arima.sim(list(ar = .97), n)) * .2
z <- matrix(rt(n * p, 6) * sqrt(4 / 6), n) * exp(.6 * U); U <- sweep(U, 2, colMeans(U))
v1 <- constant(z); fV <- oi_fit(z, U, rep(0, n), eta(v1), "V"); stopifnot(abs(fV$th1 - .6) < .15)
S <- as.vector(scale(arima.sim(list(ar = .98), n))); nut <- shape(eta(6) - 1.2 * S)
z2 <- matrix(rt(n * p, rep(nut, p)), n) * sqrt((nut - 2) / nut)
fS <- oi_fit(z2, matrix(0, n, p), S, eta(constant(z2)), "S"); stopifnot(fS$ka < -.4)
# 5. nesting: fitted V, S and VS never have higher training loss than the per-stock ML fixed t (B0)
b0 <- sum(nll_cols(z2, 0, matrix(eta(constant(z2)), n, p, byrow = TRUE)))
fVS <- oi_fit(z2, matrix(0, n, p), S, eta(constant(z2)), "VS", c(0, fS$ka))
stopifnot(fS$loss <= b0 + 1e-6, fVS$loss <= fS$loss + 1e-6)
# 6. scoring through evaluate() with (z/m, sigma*m) leaves the realised return unchanged
P <- oi_paths(fV, U, rep(0, n)); m <- exp(P$lm); mu <- matrix(.05, n, p); sg <- matrix(1.3, n, p)
e1 <- evaluate(z / m, mu, sg * m, P$nu, 901:1000); stopifnot(max(abs(e1$realized - as.vector(mu[901:1000, ] + sg[901:1000, ] * z[901:1000, ]))) < 1e-12)
cat("test_oi: all passed\n")
