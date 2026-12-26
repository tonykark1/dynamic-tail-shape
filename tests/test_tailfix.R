# Checks for expansion/tailfix.R. Run from the repository root: Rscript --vanilla tests/test_tailfix.R
source("R/shape.R"); source("expansion/calib.R"); source("expansion/tailfix.R"); set.seed(3)
# 1. fz0 against numerical VaR and ES (uniroot and integration, no qt/closed-form ES)
for (v in c(3, 6, 25)) for (a in c(.025, .01)) { s <- sqrt((v - 2) / v); f <- function(x) dt(x / s, v) / s
  q <- uniroot(function(x) integrate(f, -Inf, x, rel.tol = 1e-10)$value - a, c(-30, 0), tol = 1e-11)$root
  e <- integrate(function(x) x * f(x), -Inf, q, rel.tol = 1e-10)$value / a
  for (z in c(-6, -1, 2)) stopifnot(abs(fz0(z, v, a) - (max(q - z, 0) / (-a * e) + q / e + log(-e) - 1)) < 1e-6) }
# 2. misplaced base (truth: nu = 4, base one logit unit too high): the estimate must match the population minimiser of the
#    penalised loss, computed here with t quantiles as a quadrature rule instead of simulated data
n <- 2500; p <- 200; b0 <- eta(4) + 1; z <- matrix(rt(n * p, 4) * sqrt(.5), n, p); B <- matrix(b0, n, p)
u <- (seq_len(4e5) - .5) / 4e5; zq <- matrix(qt(u, 4) * sqrt(.5), ncol = 1); pop <- optimize(offset_loss, c(-3, 2), z = zq, base = matrix(b0, length(u), 1), tol = 1e-6)$minimum
r <- fit_offset(z, B); cat("offset estimate", r[["offset"]], "population", pop, "\n")
stopifnot(abs(r[["offset"]] - pop) < .1, r[["edge"]] == 0, pop < 0, pop > -1)
stopifnot(abs(offset_loss(0, z, B) - mean(fz0(z, shape(B), .025) + fz0(z, shape(B), .01))) < 1e-12)
cat("test_tailfix: all checks passed\n")
