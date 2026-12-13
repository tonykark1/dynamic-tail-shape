# Numerical checks for the expansion v3 joint skewed-t model. Run from the repository root.
source("R/shape.R"); source("expansion/joint.R"); joint_load(tempfile("cpp"))
for (nu in c(2.5, 4, 8, 40)) for (xi in c(-.6, -.2, 0, .3)) {
  f <- function(z) exp(skt_logpdf_vec(z, nu, xi))
  m0 <- integrate(f, -Inf, Inf, rel.tol = 1e-9)$value
  m1 <- integrate(function(z) z * f(z), -Inf, Inf, rel.tol = 1e-9)$value
  m2 <- if (nu > 3) integrate(function(z) z^2 * f(z), -Inf, Inf, rel.tol = 1e-9)$value else 1
  stopifnot(abs(m0 - 1) < 1e-6, abs(m1) < 1e-5, abs(m2 - 1) < 1e-4)
  for (alpha in c(.025, .01)) {
    v <- skt_var_es(alpha, nu, xi)
    stopifnot(abs(integrate(f, -Inf, v$q, rel.tol = 1e-10)$value - alpha) < 1e-8)
    es <- integrate(function(z) z * f(z), -Inf, v$q, rel.tol = 1e-10)$value / alpha
    stopifnot(abs(es - v$e) < 1e-6 * max(1, abs(v$e)))
  }
}
z <- seq(-8, 8, by = .37)
for (nu in c(3, 7, 30)) stopifnot(max(abs(skt_logpdf_vec(z, nu, 0) - lf(z, nu))) < 1e-12)
# Fixed-nu symmetric J1 with kappa = kstar = 0 and phi = 0 must reproduce a constant-scale t likelihood.
set.seed(5); y <- rt(1500, 6) * sqrt(4 / 6) * 1.3 + .05
p <- c(.05, log(1.3), 0, 0, 0, eta(6), 0, 0, 0); r <- joint_path(y, p, 1500)
stopifnot(abs(r$logf[1] - (lf((y[1] - .05) / exp(r$lam[1]), 6) - r$lam[1])) < 1e-12)
# Score check: analytic s_lam implied by one recursion step equals a finite difference.
k <- .1; p2 <- c(.05, 0, 0, k, 0, eta(6), 0, 0, 0); yy <- c(.7, .2); r2 <- joint_path(yy, p2, 2)
l0 <- r2$lam[1]; ell <- function(l) lf((yy[1] - .05) / exp(l), 6) - l
fd <- (ell(l0 + 1e-6) - ell(l0 - 1e-6)) / 2e-6
stopifnot(abs(r2$lam[2] - k * fd) < 1e-6)
# Recovery: simulate the symmetric joint model with dynamic nu and refit J1/J3 by maximum likelihood.
set.seed(11); true <- c(.03, .1, .98, .06, .03, eta(6), .7, .95, 0)
sim <- joint_sim(true, 4000, .1); fit <- fit_joint_all(sim$y)
est <- fit$J3$par; path <- joint_path(sim$y, est, 4000)
cat("J3 true A,B,phi,kappa", true[c(7, 8, 3, 4)], "est", round(est[c(7, 8, 3, 4)], 3),
    "nu-path corr", round(cor(shape(path$eta), sim$nu), 3), "lam corr", round(cor(path$lam, sim$lam), 3),
    "LR J3 vs J1", round(2 * 4000 * (fit$J1$value - fit$J3$value), 1), "\n")
stopifnot(cor(path$lam, sim$lam) > .95, fit$J3$value <= fit$J1$value, fit$J5$value <= fit$J4$value)
# v3.1 pooled (A, B): common shape dynamics across stocks with different scale parameters, fitted at true per-stock values.
set.seed(21); pool_true <- c(.7, .95); Ys <- list(); Ps <- list(); Ys0 <- list(); Ps0 <- list()
for (k in 1:8) {
  pk <- c(.02 * k, runif(1, -.2, .4), runif(1, .95, .99), runif(1, .03, .08), runif(1, 0, .04), eta(runif(1, 4, 9)), pool_true, 0)
  Ys[[k]] <- joint_sim(pk, 1000, pk[2])$y; Ps[[k]] <- pk
  p0 <- pk; p0[7:8] <- 0; Ys0[[k]] <- joint_sim(p0, 1000, p0[2])$y; Ps0[[k]] <- p0
}
pf <- fit_pooled_ab(Ys, Ps); pf0 <- fit_pooled_ab(Ys0, Ps0)
lr0 <- 2 * 8000 * (pf0$zero - pf0$value); lr1 <- 2 * 8000 * (pf$zero - pf$value)
cat("pooled A,B true", pool_true, "est", round(pf$par, 3), "LR vs zero", round(lr1, 1),
    "| constant-nu est", round(pf0$par, 3), "LR vs zero", round(lr0, 2), pf0$fallback, "\n")
# Under constant nu the pooled gain over (0, 0) must be insignificant (chi-square, 2 df, 1%); under dynamic nu it must be large.
stopifnot(abs(pf$par[1] - .7) < .35, abs(pf$par[2] - .95) < .05, pf$value <= pf$zero, lr0 < qchisq(.99, 2), lr1 > qchisq(.99, 2))
cat("joint skewed-t density, moments, VaR/ES, nesting and score checks passed\n")
