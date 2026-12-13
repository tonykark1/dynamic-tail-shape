# Part 3 EVT benchmark (expansion/PROTOCOL-evt.md): filtered POT/GPD on GJR standardised losses (McNeil and Frey, 2000).
# Losses L = -z. Exceedances over the threshold u = empirical q-quantile of L are fitted with a GPD(xi, beta).
# VaR_L(alpha) = u + beta/xi * ((alpha n / Nu)^(-xi) - 1);  ES_L = (VaR_L + beta - xi u) / (1 - xi).  z-scale VaR = -VaR_L, ES = -ES_L.
XI_LO <- -0.5; XI_HI <- 0.9
gpd_nll <- function(xi, beta, x) {
  if (beta <= 0) return(1e300)
  if (abs(xi) < 1e-8) return(length(x) * log(beta) + sum(x) / beta)
  w <- 1 + xi * x / beta; if (any(w <= 0)) return(1e300)
  length(x) * log(beta) + (1 + 1 / xi) * sum(log(w))
}
gpd_beta <- function(xi, x) {   # profile: MLE of beta given xi
  o <- optimize(function(lb) gpd_nll(xi, exp(lb), x), log(mean(x)) + c(-4, 4), tol = 1e-8); c(beta = exp(o$minimum), nll = o$objective)
}
gpd_fit <- function(x) {   # per-series MLE (xi in [XI_LO, XI_HI]) by profiling beta
  o <- optimize(function(xi) gpd_beta(xi, x)[["nll"]], c(XI_LO, XI_HI), tol = 1e-6)
  c(xi = o$minimum, beta = gpd_beta(o$minimum, x)[["beta"]])
}
gpd_fit_pooled <- function(X) {   # common xi across series, own beta per series; X = list of exceedance vectors
  o <- optimize(function(xi) sum(vapply(X, function(x) gpd_beta(xi, x)[["nll"]], 0.)), c(XI_LO, XI_HI), tol = 1e-6)
  list(xi = o$minimum, beta = vapply(X, function(x) gpd_beta(o$minimum, x)[["beta"]], 0.))
}
exceed <- function(z, q) { L <- -z; u <- quantile(L, q, names = FALSE, type = 7); list(u = u, x = L[L > u] - u, n = length(L)) }
gpd_risk <- function(u, xi, beta, Nu, n, alpha) {   # z-scale VaR and ES at lower-tail probability alpha
  t <- alpha * n / Nu
  v <- if (abs(xi) < 1e-8) u - beta * log(t) else u + beta / xi * (t^(-xi) - 1)
  e <- (v + beta - xi * u) / (1 - xi)
  c(v = -v, e = -e)
}
fz0_z <- function(z, v, e, alpha) { x <- pmax(v - z, 0); x / (-alpha * e) + v / e + log(-e) - 1 }
QS_EVT <- c(.90, .925, .95)   # candidate thresholds: top 10%, 7.5%, 5% of losses

# Fit both EVT variants on a matrix of standardised returns Z (rows = days, cols = stocks); returns per-stock (v, e) at alpha.
evt_fit_all <- function(Z, q, alpha) {
  ex <- lapply(seq_len(ncol(Z)), function(j) exceed(Z[, j], q))
  one <- t(vapply(ex, function(e) { f <- gpd_fit(e$x); c(f, gpd_risk(e$u, f[["xi"]], f[["beta"]], length(e$x), e$n, alpha)) }, numeric(4)))
  pl <- gpd_fit_pooled(lapply(ex, `[[`, "x"))
  poo <- t(vapply(seq_along(ex), function(j) gpd_risk(ex[[j]]$u, pl$xi, pl$beta[j], length(ex[[j]]$x), ex[[j]]$n, alpha), numeric(2)))
  list(EVT1 = one[, c("v", "e"), drop = FALSE], EVTP = poo, xi1 = one[, "xi"], xiP = pl$xi)
}
# Nested validation (same split as v8): fit on rows 1..750 of training, score rows 751..1000 by FZ0 on z; pick q per model.
evt_choose_q <- function(Zt, alpha, n_in = 750L) {
  fit_rows <- seq_len(n_in); val_rows <- (n_in + 1L):nrow(Zt)
  sc <- sapply(QS_EVT, function(q) { f <- evt_fit_all(Zt[fit_rows, , drop = FALSE], q, alpha)
    zv <- Zt[val_rows, , drop = FALSE]
    c(EVT1 = mean(fz0_z(zv, matrix(f$EVT1[, "v"], nrow(zv), ncol(zv), byrow = TRUE), matrix(f$EVT1[, "e"], nrow(zv), ncol(zv), byrow = TRUE), alpha)),
      EVTP = mean(fz0_z(zv, matrix(f$EVTP[, "v"], nrow(zv), ncol(zv), byrow = TRUE), matrix(f$EVTP[, "e"], nrow(zv), ncol(zv), byrow = TRUE), alpha))) })
  colnames(sc) <- QS_EVT
  list(q = c(EVT1 = QS_EVT[which.min(sc["EVT1", ])], EVTP = QS_EVT[which.min(sc["EVTP", ])]), val = sc)
}
