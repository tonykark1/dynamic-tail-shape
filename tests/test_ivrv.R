# Checks for expansion/ivrv.R. Run from the repository root: Rscript --vanilla tests/test_ivrv.R
source("R/shape.R"); source("expansion/ivrv.R"); set.seed(11)
# 1. gasx with c = 0 equals gas(); with a = b = 0 the shape is base + c x_{t-1}
z <- matrix(rt(600 * 5, 6) * sqrt(4 / 6), 600, 5); base <- eta(rep(6, 5)); X <- matrix(rnorm(600 * 5, 0, .3), 600, 5)
stopifnot(max(abs(gasx(z, base, .3, .9, 0, X) - gas(z, base, .3, .9))) < 1e-12)
g <- gasx(z, base, 0, 0, .5, X); stopifnot(max(abs(g[-1, ] - shape(sweep(.5 * X[-600, ], 2, base, "+")))) < 1e-12)
# 2. no look-ahead: changing x_t changes shapes only from t+1
X2 <- X; X2[300, ] <- X2[300, ] + 1; g2 <- gasx(z, base, .3, .9, .4, X2); g1 <- gasx(z, base, .3, .9, .4, X)
stopifnot(max(abs(g2[1:300, ] - g1[1:300, ])) == 0, max(abs(g2[301, ] - g1[301, ])) > 0)
# 3. fit_gasx recovers a covariate-driven shape (a = b = 0, c = 1)
n <- 3000; p <- 8; Xs <- matrix(rnorm(n * p, 0, .8), n, p); e <- rbind(eta(rep(6, p)), sweep(Xs[-n, ], 2, eta(rep(6, p)), "+"))
v <- shape(e); zs <- matrix(rt(n * p, v) * sqrt((v - 2) / v), n, p)
cf <- fit_gasx(zs, eta(rep(6, p)), Xs, c(0, 0), fixed_ab = TRUE); cat("c-hat", cf[["c"]], "\n"); stopifnot(abs(cf[["c"]] - 1) < .25)
# 4. scale driver recovers theta
th <- .3; Xl <- rbind(0, Xs[-n, ]); zz <- matrix(rt(n * p, 6) * sqrt(4 / 6), n, p) * exp(th * Xl)
f <- fit_scale(zz, Xl); cat("theta-hat", f$theta, "\n"); stopifnot(abs(f$theta - th) < .05)
# 5. alignment: carry-forward limit and crush event window
P <- data.table(symbol = "A", date = as.IDate(c("2020-01-02", "2020-01-06", "2020-01-08")), dte = c(30, 26, 24), atm = c(.40, .42, .30))
d <- as.IDate(seq(as.Date("2020-01-01"), by = "day", length.out = 20)); A <- ivrv_align(P, d, "A")
stopifnot(is.na(A$IV[1, 1]), A$IV[2, 1] == .40, A$IV[6, 1] == .42, A$IV[8, 1] == .30, A$IV[13, 1] == .30, is.na(A$IV[14, 1]))
stopifnot(identical(which(A$EV[, 1]), 7:8))
cat("test_ivrv: all checks passed\n")
