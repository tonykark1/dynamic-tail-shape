source("R/shape.R"); source("expansion/calib.R")
# FZ0 on standardised units equals evaluate()'s FZ0 with mu = 0, sigma = 1
for (v in c(2.5, 5, 30)) for (zv in c(-4, -1, 0.5)) {
  ev <- evaluate(matrix(zv, 1), matrix(0, 1), matrix(1, 1), matrix(v, 1), 1)
  stopifnot(abs(fz0(zv, v, .01) - ev$fz99) < 1e-10, abs(fz0(zv, v, .025) - ev$fz975) < 1e-10)
}
# censored score: matches a numerical derivative of the censored log score in eta, on both sides of r
z <- c(-5, -2, -1.2, -0.5, 0, 2); e <- seq(-3, 3, length.out = 6); r <- rep(-1.3, 6); h <- 1e-4
num <- (csl(z, shape(e + h), r) - csl(z, shape(e - h), r)) / (2 * h)
stopifnot(max(abs(cens_score(z, e, r) - num)) < 1e-5)
# censored log score integrates to one over its outcome space (density below r plus mass above r)
for (v in c(3, 8)) stopifnot(abs(integrate(function(x) exp(lf(x, v)), -Inf, -1.3)$value + (1 - tcdf(-1.3, v)) - 1) < 1e-7)
# fixed shapes: L reproduces constant(); tail objectives give a finite nu in range
set.seed(7); Z <- matrix(rt(1000 * 6, 5) * sqrt(3 / 5), 1000)
r <- thresholds(Z)
stopifnot(identical(fixed_shape("L", Z, r), constant(Z)))
for (O in c("C", "F975", "F99")) { v <- fixed_shape(O, Z, r); stopifnot(all(v >= 2.1), all(v <= 60)) }
# dynamic fits: constant-nu data keeps (A, B) small under every objective and driver; full/L is fitgas exactly
base <- eta(fixed_shape("L", Z, r))
stopifnot(identical(fit_dynamic("L", Z, base, r, "full"), fitgas(Z, base)))
for (O in OBJECTIVES) for (d in c("full", "cens")) {
  ab <- fit_dynamic(O, Z, base, r, d); stopifnot(length(ab) == 2, all(ab >= 0), ab[1] <= 5, ab[2] <= .98)
  cat(O, d, "A", round(ab[1], 3), "B", round(ab[2], 3), "\n")
}
P <- gas_driver(Z, base, .3, .8, r, "cens"); stopifnot(all(P > 2), all(P <= 60), identical(gas_driver(Z, base, 0, 0, r, "cens")[500, ], shape(base)))
cat("test_calib passed\n")
