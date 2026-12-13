# Checks for expansion/sim_phase1.R. Run from the repository root: Rscript --vanilla tests/test_phase1.R
suppressPackageStartupMessages(library(data.table))
source("expansion/sim_phase1.R")   # no mode argument: defines functions only
set.seed(1)

# 1. single-component mix_score matches R/shape.R evaluate() on raw returns
n <- 400; v <- runif(n, 3, 20); z <- rt(n, v) * sqrt((v - 2) / v); mu <- rep(.05, n); sg <- runif(n, .5, 3)
a <- mix_score(z, mu, sg, matrix(v), matrix(1, n, 1))
b <- as.data.table(evaluate(matrix(z), matrix(mu), matrix(sg), matrix(v), seq_len(n)))
stopifnot(max(abs(a$fz99 - b$fz99)) < 1e-5, max(abs(a$fz975 - b$fz975)) < 1e-5, max(abs(a$log_density - b$log_density)) < 1e-10)

# 2. mixture quantile and ES agree with Monte Carlo
V <- matrix(c(4, 12), 1); W <- matrix(c(.3, .7), 1)
draw <- ifelse(runif(2e6) < .3, rt(2e6, 4) * sqrt(2 / 4), rt(2e6, 12) * sqrt(10 / 12))
q <- quantile(draw, .01); es <- mean(draw[draw <= q])
cc <- sqrt((V - 2) / V); f <- function(x) sum(W * pt(x / cc, V)) - .01; q0 <- uniroot(f, c(-30, 0), tol = 1e-12)$root
stopifnot(abs(q0 - q) < .02)
s1 <- mix_score(q0 - 1e-9, 0, 1, V, W)   # a hit exactly at VaR: FZ0 = (q - e)/(... ) consistency check via ES formula
a0 <- q0 / cc; e0 <- sum(W * cc * (-((V + a0^2) / (V - 1)) * dt(a0, V))) / .01
stopifnot(abs(e0 - es) < .03)

# 3. Gauss-Hermite: E[X^2] for X ~ N(0, 1)
gh <- gauss_hermite(20); stopifnot(abs(sum(gh$w) - sqrt(pi)) < 1e-10, abs(sum(gh$w * 2 * gh$x^2) / sqrt(pi) - 1) < 1e-10)

# 4. grid filter is insensitive to grid size (201 vs 401 nodes) for the most persistent, weakest-signal latent DGP
d <- DGP[fam == "L" & a == .998 & b == .25]; x <- simulate(1500, 5, d); zz <- (x$y - P$mu) / x$s; idx <- 1251:1500
o1 <- oracle_L(zz, x$st, d, idx); NG <<- 401L; o2 <- oracle_L(zz, x$st, d, idx); NG <<- 201L
s1 <- mix_score(as.vector(t(zz[idx, ])), .05, 1, o1$hist$V, o1$hist$W); s2 <- mix_score(as.vector(t(zz[idx, ])), .05, 1, o2$hist$V, o2$hist$W)
cat("grid 201 vs 401: fz99 diff", mean(s1$fz99) - mean(s2$fz99), " log diff", mean(s1$log_density) - mean(s2$log_density), "\n")
stopifnot(abs(mean(s1$fz99) - mean(s2$fz99)) < 1e-3, abs(mean(s1$log_density) - mean(s2$log_density)) < 1e-4)

# 5. information ordering on a strong latent DGP: state oracle <= history oracle <= true-sigma fixed, in log score (on average)
d <- DGP[fam == "L" & a == .99 & b == 1]; x <- simulate(3000, 20, d); zz <- (x$y - P$mu) / x$s; idx <- 501:3000
o <- oracle_L(zz, x$st, d, idx); zv <- as.vector(t(zz[idx, ]))
ls <- mean(mix_score(zv, 0, 1, o$state$V, o$state$W)$log_density); lh <- mean(mix_score(zv, 0, 1, o$hist$V, o$hist$W)$log_density)
lf0 <- mean(mix_score(zv, 0, 1, matrix(constant(matrix(zv)), length(zv)), matrix(1, length(zv), 1))$log_density)
cat("log score state", ls, "hist", lh, "fixed", lf0, "\n"); stopifnot(ls > lh, lh > lf0)

# 6. Hamilton filter: the same ordering for the regime DGP
d <- DGP[fam == "R" & a == .995]; x <- simulate(3000, 20, d); zz <- (x$y - P$mu) / x$s
o <- oracle_R(zz, x$st, d, idx); zv <- as.vector(t(zz[idx, ]))
ls <- mean(mix_score(zv, 0, 1, o$state$V, o$state$W)$log_density); lh <- mean(mix_score(zv, 0, 1, o$hist$V, o$hist$W)$log_density)
lf0 <- mean(mix_score(zv, 0, 1, matrix(constant(matrix(zv)), length(zv)), matrix(1, length(zv), 1))$log_density)
cat("regime log score state", ls, "hist", lh, "fixed", lf0, "\n"); stopifnot(ls > lh, lh > lf0)


# 7. C++ GAS path and objective equal R/shape.R gas() and fitgas's objective
z <- matrix(rt(3000, 5) * sqrt(3 / 5), 300, 10); base <- eta(runif(10, 4, 9))
stopifnot(max(abs(gas_path_cpp(z, base, .4, .9) - gas(z, base, .4, .9))) < 1e-6,
  abs(gas_nll_cpp(z, base, .4, .9) + mean(lf(z, gas(z, base, .4, .9)))) < 1e-6)
cat("test_phase1: C++ GAS matches R\n")
cat("test_phase1: all checks passed\n")
