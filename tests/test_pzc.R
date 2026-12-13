source("expansion/pzc.R"); pzc_load(); source("R/shape.R"); source("expansion/calib.R")
set.seed(5); n <- 1250; s <- numeric(n); y <- numeric(n); s[1] <- 1
for (t in 2:n) s[t] <- sqrt(.05 + .9 * s[t - 1]^2 + .05 * y[t - 1]^2); y <- s * rt(n, 5) * sqrt(3 / 5)
y[1] <- 0; for (t in 2:n) y[t] <- s[t] * rt(1, 5) * sqrt(3 / 5)
# 1. C++ loss and path agree with a plain R recursion
rl <- function(y, nfit, al, be, ga, de, a, b) { k <- 0; L <- 0; for (t in 1:nfit) { v <- a * exp(k); e <- b * exp(k)
  L <- L + fz0_raw(y[t], v, e, al); H <- (if (y[t] <= v) y[t] / al else 0) - e; k <- be * k + ga * H / e + de * max(log(abs(y[t])), LFLOOR) }; L / nfit }
for (de in c(0, .04)) stopifnot(abs(pzc_loss(y, 1000L, .01, .97, .004, de, -2.3, -3, LFLOOR) - rl(y, 1000, .01, .97, .004, de, -2.3, -3)) < 1e-10)
P <- pzc_path(y, .01, .97, .004, 0, -2.3, -3, LFLOOR); stopifnot(abs(mean(fz0_raw(y[1:1000], P$v[1:1000], P$e[1:1000], .01)) - pzc_loss(y, 1000L, .01, .97, .004, 0, -2.3, -3, LFLOOR)) < 1e-10)
# 2. fz0_raw equals calib.R fz0 on standardised units plus log sigma
v <- 5; sg <- 1.7; z <- c(-4, -1, .3); m <- tq(.01, v)
stopifnot(max(abs(fz0_raw(z * sg, m$q * sg, m$e * sg, .01) - (fz0(z, v, .01) + log(sg)))) < 1e-12)
# 3. FHS constants are the FZ0 minimisers of a constant forecast
zz <- y[1:1000] / s[1:1000]; ab <- fhs_ab(zz, .025)
o <- optim(c(ab[["a"]] * .9, ab[["b"]] * 1.1), function(p) if (p[2] < p[1] && p[1] < 0) mean(fz0_raw(zz, p[1], p[2], .025)) else 1e9)
stopifnot(mean(fz0_raw(zz, ab[["a"]], ab[["b"]], .025)) <= o$value + 1e-6)
# 4. fits are finite, ordered, and the dynamic model beats a constant on GARCH data in-sample
for (al in c(.01, .025)) { f1 <- NULL; for (h in c(FALSE, TRUE)) { f <- pzc_fit(y, 1000L, al, h, f1); if (!h) f1 <- f; stopifnot(f$ok, f$par$b < f$par$a, f$par$a < 0)
  const <- { q <- quantile(y[1:1000], al); mean(fz0_raw(y[1:1000], q, mean(y[1:1000][y[1:1000] <= q]), al)) }
  cat(al, h, "beta", round(f$par$beta, 3), "gamma", round(f$par$gamma, 4), "delta", round(f$par$delta, 3), "loss", round(f$loss, 4), "const", round(const, 4), "\n")
  stopifnot(f$loss < const); if (h) stopifnot(f$loss <= f1$loss + 1e-12) } }
cat("test_pzc passed\n")
