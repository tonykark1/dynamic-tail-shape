# Synthetic checks for expansion/horizons.cpp (no market data).
#   Rscript --vanilla tests/test_horizons.R
# 1. The conditional-Monte-Carlo mixture VaR/ES at h = 10 agree with brute-force simulation of the h-day sum.
# 2. The GAS path inside the simulator follows R/shape.R score().
# 3. FHS: the exact last-day integration agrees with brute force.
source("R/shape.R")
Rcpp::sourceCpp("expansion/horizons.cpp", cacheDir = "expansion/long-v1/cpp-cache", env = globalenv())
g <- c(omega = .03, alpha1 = .04, gamma1 = .08, beta1 = .9); mu <- .05; h <- 10L
y <- rep(0, 40); sig <- rep(1.3, 40)
brute <- function(nu_fun, upd, N = 2e6, draw = NULL) {
  S <- 0; hh <- rep(sig[1]^2, N); e <- rep(eta(6), N)
  for (k in 1:h) { v <- nu_fun(e)
    z <- if (is.null(draw)) rt(N, v) * sqrt((v - 2) / v) else draw(N)
    eps <- sqrt(hh) * z; S <- S + mu + eps; e <- upd(e, z)
    hh <- g[["omega"]] + (g[["alpha1"]] + g[["gamma1"]] * (eps < 0)) * eps^2 + g[["beta1"]] * hh }
  q <- quantile(S, c(.025, .01), names = FALSE); c(q975 = q[1], e975 = mean(S[S <= q[1]]), q99 = q[2], e99 = mean(S[S <= q[2]]))
}
set.seed(1); f <- horizon_t(y, sig, mu, g, 1L, h, 50000L, rep(eta(6), 40), 0, 0, 0)
set.seed(2); bf <- brute(shape, function(e, z) e)
print(rbind(mix = unlist(f[c("q975", "e975", "q99", "e99")]), brute = bf))
stopifnot(max(abs(unlist(f[c("q975", "e975", "q99", "e99")]) - bf) / abs(bf)) < .015)
A <- .5; B <- .95; base <- eta(6)
set.seed(3); f3 <- horizon_t(y, sig, mu, g, 1L, h, 50000L, rep(base, 40), base, A, B)
set.seed(4); b3 <- brute(shape, function(e, z) (1 - B) * base + B * e + A * score(z, e))
print(rbind(mix = unlist(f3[c("q975", "e975", "q99", "e99")]), brute = b3))
stopifnot(max(abs(unlist(f3[c("q975", "e975", "q99", "e99")]) - b3) / abs(b3)) < .015)
set.seed(5); zs <- sort((rt(1000, 5) - 0) / sqrt(5 / 3))
set.seed(6); ff <- horizon_fhs(y, sig, mu, g, 1L, h, 200000L, zs)   # heavy empirical tails need more paths
set.seed(7); bfh <- brute(shape, function(e, z) e, draw = function(N) zs[sample.int(1000, N, TRUE)])
print(rbind(mix = unlist(ff[c("q975", "e975", "q99", "e99")]), brute = bfh))
stopifnot(max(abs(unlist(ff[c("q975", "e975", "q99", "e99")]) - bfh) / abs(bfh)) < .015)
cat("test_horizons: OK\n")
