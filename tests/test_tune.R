source("R/shape.R"); source("expansion/calib.R"); source("expansion/tune.R")
set.seed(11); n <- 1250; p <- 8
Z <- matrix(rt(n * p, 5) * sqrt(3 / 5), n)
# per-stock compass search agrees with a direct optim on one stock
base <- eta(constant(Z[1:750, ])); ps <- perstock_fit(Z[1:750, ], base)
j <- 3; f <- function(ab) -mean(lf(Z[1:750, j, drop = FALSE], gas(Z[1:750, j, drop = FALSE], base[j], ab[1], ab[2])))
o <- optim(c(.3, .8), f, method = "L-BFGS-B", lower = c(0, 0), upper = c(5, .995))
stopifnot(f(c(ps$A[j], ps$B[j])) <= min(o$value, f(c(0, 0))) + 1e-5)
# fixed candidates: L row with s = 0 is ML exactly
bk <- fixed_bank(Z[1:750, ]); stopifnot(identical(fixed_eta(bk, 1), bk$L), nrow(FIX) == 63)
t0 <- proc.time()[3]; tu <- tune(Z, 1000L, 750L); cat("tune sec", proc.time()[3] - t0, "\n")
print(tu$chosen); print(round(tu$VD, 5)); print(tu$fails)
stopifnot(all(vapply(tu$models, function(m) all(is.finite(m)) && all(m > 2) && all(m <= 60), TRUE)))
cat("test_tune passed\n")
