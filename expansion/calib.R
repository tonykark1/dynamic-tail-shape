# Expansion v7 (PROTOCOL-v7.md): shape layers trained on different objectives, and a censored-score GAS driver.
# Works on standardised residuals z (sessions x stocks). Requires R/shape.R (lf, shape, eta, score, gas, constant, fitgas).
OBJECTIVES <- c("L", "C", "F975", "F99")

tq <- function(alpha, v) {   # VaR and ES of the unit-variance Student-t
  k <- sqrt((v - 2) / v); t <- qt(alpha, v)
  list(q = t * k, e = -((v + t * t) / (v - 1)) * dt(t, v) / alpha * k)
}
fz0 <- function(z, v, alpha) {   # FZ0 on standardised units (differs from raw FZ0 by log sigma only)
  m <- tq(alpha, v); x <- pmax(m$q - z, 0)
  x / (-alpha * m$e) + m$q / m$e + log(-m$e) - 1
}
tcdf <- function(r, v) pt(r / sqrt((v - 2) / v), v)
csl <- function(z, v, r) ifelse(z < r, lf(z, v), log1p(-tcdf(r, v)))   # censored log score, left tail below r
loss <- function(O, z, v, r) switch(O,   # lower is better; z, v, r conformable
  L = -lf(z, v), C = -csl(z, v, r), F975 = fz0(z, v, .025), F99 = fz0(z, v, .01))

thresholds <- function(ztrain) apply(ztrain, 2, quantile, probs = .10, names = FALSE)
rmat <- function(r, n) matrix(r, n, length(r), byrow = TRUE)

fixed_shape <- function(O, ztrain, r) {   # per-stock constant nu minimising O
  if (O == "L") return(constant(ztrain))
  grid <- seq(-7, 7, length.out = 61)
  vapply(seq_len(ncol(ztrain)), function(j) {
    f <- function(e) mean(loss(O, ztrain[, j], shape(e), r[j]))
    val <- vapply(grid, f, 0.); i <- which.min(val)
    lo <- grid[max(1, i - 1)]; hi <- grid[min(61, i + 1)]
    o <- optimize(f, c(lo, hi), tol = 1e-6)
    shape(if (o$objective <= val[i]) o$minimum else grid[i])
  }, 0.)
}

cens_score <- function(z, e, r, h = 1e-5) {   # d/d eta of the censored log score
  s <- score(z, e); up <- z >= r
  if (any(up)) s[up] <- (log1p(-tcdf(r[up], shape(e[up] + h))) - log1p(-tcdf(r[up], shape(e[up] - h)))) / (2 * h)
  s
}
gas_driver <- compiler::cmpfun(function(z, base, a, b, r, driver = "full") {
  if (driver == "full") return(gas(z, base, a, b))
  out <- matrix(0, nrow(z), ncol(z)); e <- base
  for (i in seq_len(nrow(z))) {
    out[i, ] <- shape(e)
    e <- (1 - b) * base + b * e + a * cens_score(z[i, ], e, r)
  }
  out
})

fit_dynamic <- function(O, ztrain, base, r, driver) {   # one pooled (A, B) per year
  if (O == "L" && driver == "full") return(fitgas(ztrain, base))
  R <- rmat(r, nrow(ztrain)); lower <- c(0, 0); upper <- c(5, .98)
  f <- function(ab) { v <- gas_driver(ztrain, base, ab[1], ab[2], r, driver); x <- mean(loss(O, ztrain, v, R)); if (is.finite(x)) x else 1e10 }
  g <- expand.grid(a = c(0, .05, .1, .2, .35, .5, .75, 1, 1.5, 2.5), b = c(0, .3, .6, .8, .9, .95, .98))
  val <- apply(g, 1, f); start <- unlist(g[which.min(val), ])
  clamp <- function(p) pmin(pmax(p, lower), upper)
  o <- optim(start, function(p) f(clamp(p)) + 1e3 * sum((p - clamp(p))^2), method = "Nelder-Mead", control = list(maxit = 150))
  best <- if (o$value < min(val)) clamp(o$par) else start
  if (f(c(0, 0)) <= f(best)) c(0, 0) else unname(best)
}

calibrate <- function(z, train) {   # all 12 v7 shape paths over every row of z
  zt <- z[train, , drop = FALSE]; r <- thresholds(zt); models <- list(); par <- list()
  for (O in OBJECTIVES) {
    v <- fixed_shape(O, zt, r); base <- eta(v)
    models[[paste0("M1_", O)]] <- matrix(v, nrow(z), ncol(z), byrow = TRUE); par[[paste0("M1_", O)]] <- c(NA, NA)
    for (d in c("full", "cens")) {
      ab <- fit_dynamic(O, zt, base, r, d); k <- paste0(if (d == "full") "M3_" else "G_", O)
      models[[k]] <- gas_driver(z, base, ab[1], ab[2], r, d); par[[k]] <- ab
    }
  }
  list(models = models, ab = par, r = r)
}
