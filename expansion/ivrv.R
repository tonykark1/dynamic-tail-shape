# Option-implied IV/RV driver of tail shape and scale (expansion/PROTOCOL-ivrv.md). Needs R/shape.R sourced first.
suppressPackageStartupMessages(library(data.table))
IVRV_PANEL <- Sys.getenv("IVRV_PANEL", "expansion/ivrv/data/implied_moments_30d.csv.gz")
CARRY <- 5L      # an IV quote is carried forward at most 5 trading days
CRUSH <- 0.80    # IV-crush event: ATM IV falls to <= 80% of the previous quote on the same or a nearer expiry

ivrv_panel <- function(path = IVRV_PANEL) {
  con <- gzfile(path); p <- fread(text = readLines(con), select = c("symbol", "date", "dte", "atm")); close(con)
  p[, symbol := gsub("/", ".", symbol, fixed = TRUE)][, date := as.IDate(date)]
  p <- p[is.finite(atm) & atm > 0 & atm < 5]
  unique(p, by = c("symbol", "date"))[order(symbol, date)]
}

# Matrices aligned to the bundle rows (dates = all n row dates): ATM IV carried forward, event-window flags.
ivrv_align <- function(P, dates, symbols) {
  n <- length(dates); p <- length(symbols); IV <- matrix(NA_real_, n, p); EV <- matrix(FALSE, n, p)
  for (j in seq_len(p)) {
    q <- P[symbol == symbols[j]]; if (!nrow(q)) next
    k <- findInterval(as.numeric(q$date), as.numeric(dates))          # row of the last trading day <= quote date
    ok <- k > 0; q <- q[ok]; k <- k[ok]; if (!length(k)) next
    last <- !duplicated(k, fromLast = TRUE); q <- q[last]; k <- k[last]
    r <- findInterval(seq_len(n), k); has <- r > 0
    age <- rep(NA_integer_, n); age[has] <- seq_len(n)[has] - k[r[has]]
    use <- has & age <= CARRY; IV[use, j] <- q$atm[r[use]]
    if (length(k) > 1) {                                                # IV crush between consecutive quotes
      i <- 2:length(k); cr <- q$atm[i] / q$atm[i - 1] <= CRUSH & q$dte[i] <= q$dte[i - 1] & (k[i] - k[i - 1]) <= CARRY
      for (m in i[cr]) EV[(k[m - 1] + 1L):k[m], j] <- TRUE               # reaction day lies in (previous quote, crush quote]
    }
  }
  list(IV = IV, EV = EV)
}

# x_t = log(ATM IV_t / RV_t), RV = annualised sd of the last 21 returns (percent units); winsorised at +-2. NA where unknown.
ivrv_x <- function(y, IV) {
  n <- nrow(y); RV <- matrix(NA_real_, n, ncol(y))
  for (t in 21:n) RV[t, ] <- apply(y[(t - 20):t, , drop = FALSE], 2, sd) * sqrt(252) / 100
  x <- log(IV / RV); x[!is.finite(x)] <- NA; pmin(pmax(x, -2), 2)
}

# GAS-X shape filter: e_{t+1} = (1-b) base + b e_t + a s_t + c x_t; x_t (known at close t) drives the shape for t+1.
gasx <- compiler::cmpfun(function(z, base, a, b, c, X) {
  out <- matrix(0, nrow(z), ncol(z)); e <- base
  for (i in seq_len(nrow(z))) {
    out[i, ] <- shape(e); x <- X[i, ]
    e <- (1 - b) * base + b * e + a * score(z[i, ], e) + c * x
  }
  out
})
fit_gasx <- function(z, base, X, ab0, fixed_ab = FALSE) {   # pooled (a, b, c); fixed_ab = TRUE fits c only with a = b = 0
  if (fixed_ab) {
    o <- optimize(function(c) -mean(lf(z, gasx(z, base, 0, 0, c, X))), c(-3, 3), tol = 1e-5)
    return(c(a = 0, b = 0, c = o$minimum))
  }
  obj <- function(p) -mean(lf(z, gasx(z, base, p[1], p[2], p[3], X)))
  starts <- list(c(ab0, 0), c(.25, .4, 0), c(.7, .85, 0))
  fits <- lapply(starts, function(s) optim(pmin(pmax(s, c(0, 0, -3)), c(5, .98, 3)), obj, method = "L-BFGS-B",
    lower = c(0, 0, -3), upper = c(5, .98, 3)))
  ok <- Filter(function(f) f$convergence == 0 && is.finite(f$value), fits)
  best <- ok[[which.min(vapply(ok, `[[`, 0., "value"))]]
  setNames(best$par, c("a", "b", "c"))
}
# Scale driver: sigma*_t = sigma_t exp(theta x_{t-1}); pooled theta, per-stock constant nu refitted given theta.
fit_scale <- function(z, Xlag) {
  prof <- function(th) { m <- exp(th * Xlag); zs <- z / m; v <- constant(zs)
    -mean(lf(zs, matrix(v, nrow(z), ncol(z), byrow = TRUE)) - log(m)) }
  th <- optimize(prof, c(-1, 1), tol = 1e-5)$minimum
  list(theta = th, nu = constant(z / exp(th * Xlag)))
}
