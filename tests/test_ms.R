# The package uses the first observation neither in the likelihood nor to update the regime probabilities. The check does the same.
# Independent checks of expansion/ms.R: a plain-R Hamilton filter, numerical integration, nesting and timing.
suppressPackageStartupMessages(library(data.table)); source("R/shape.R"); source("expansion/ms.R"); set.seed(7)
n <- 1100L; s <- numeric(n); st <- 1L; h <- c(1, 6); e <- numeric(n)
for (t in seq_len(n)) { if (runif(1) > .97) st <- 3L - st; e[t] <- sqrt(h[st]) * rt(1, 6) * sqrt(4 / 6); lev <- (e[t] < 0); h <- c(.05, .5) + c(.03, .05) * e[t]^2 + c(.05, .05) * lev * e[t]^2 + c(.9, .85) * h }
f <- ms_fit(e[1:1000]); stopifnot(f$MS$ll >= f$SR$ll - 1e-3, f$MSN$ll >= f$MS$ll - 1e-3, f$MS$ll > f$SR$ll + 3)
for (k in c("SR", "MS", "MSN")) { p <- f[[k]]$par; K <- if (k == "SR") 1L else 2L; m <- ms_path(k, p, e); g <- function(x) p[paste0(x, "_", 1:K)]
  H <- matrix(0, n, K); H[1, ] <- g("alpha0") / (1 - g("alpha1") - g("alpha2") / 2 - g("beta"))
  for (t in 2:n) H[t, ] <- g("alpha0") + (g("alpha1") + g("alpha2") * (e[t - 1] < 0)) * e[t - 1]^2 + g("beta") * H[t - 1, ]
  G <- if (K == 1L) matrix(1) else rbind(c(p[["P_1_1"]], 1 - p[["P_1_1"]]), c(p[["P_2_1"]], 1 - p[["P_2_1"]])); pr <- if (K == 1L) 1 else c(G[2, 1], G[1, 2]) / (G[2, 1] + G[1, 2])
  P <- matrix(0, n, K); ll <- 0; for (t in 1:n) { P[t, ] <- pr; d <- exp(lf(e[t] / sqrt(H[t, ]), g("nu"))) / sqrt(H[t, ]); w <- pr * d; if (t > 1 && t <= 1000) ll <- ll + log(sum(w)); if (t > 1) pr <- as.vector(w / sum(w)) %*% G }
  cat(k, "sd error", max(abs(m$S / sqrt(H) - 1)), "prob error", max(abs(m$P - P)), "loglik error", ll - f[[k]]$ll, "\n")
  stopifnot(max(abs(m$S / sqrt(H) - 1)[-1, ]) < 1e-6, max(abs(m$P - P)[-(1:2), ]) < 1e-4, abs(ll - f[[k]]$ll) < .05)
  i <- c(1001L, 1050L, 1100L); mi <- lapply(m, function(x) x[i, , drop = FALSE])
  for (al in c(.01, .025)) { q <- mix_var(al, mi); es <- mix_es(q, al, mi); for (r in 1:3) { one <- lapply(mi, function(x) x[rep(r, 1), , drop = FALSE]); pdf <- function(x) vapply(x, function(u) mix_pdf(u, one), 0.)
    stopifnot(abs(integrate(pdf, -Inf, q[r], rel.tol = 1e-9)$value - al) < 1e-7, abs(integrate(function(x) x * pdf(x), -Inf, q[r], rel.tol = 1e-9)$value / al - es[r]) < 1e-5 * abs(es[r])) } }
  e2 <- e; e2[1060:1100] <- e2[1060:1100] * 5; m2 <- ms_path(k, p, e2); stopifnot(max(abs(m2$S[1:1060, ] - m$S[1:1060, ])) < 1e-12, max(abs(m2$P[1:1060, ] - m$P[1:1060, ])) < 1e-12) }   # no look-ahead
# one regime must reproduce evaluate() of R/shape.R
m <- ms_path("SR", f$SR$par, e); i <- 1001:1100; a <- ms_score(e, .05, m, i); b <- evaluate(matrix(e / m$S[, 1]), matrix(.05, n, 1), m$S, m$nu, i)
stopifnot(max(abs(a$log_density - b$log_density)) < 1e-8, max(abs(a$fz99 - b$fz99)) < 1e-8, max(abs(a$fz975 - b$fz975)) < 1e-8, all(a$hit99 == b$hit99)); cat("Markov-switching filter, mixture VaR/ES and timing checks passed\n")
