# Option-implied drivers of scale and tail shape (expansion/PROTOCOL-oi.md).
# Needs R/shape.R (lf, shape, eta, constant, evaluate) sourced first.

oi_panel <- function(path = Sys.getenv("CBOE_PANEL", "../cboe_data/cboe_vol_panel.csv")) {
  p <- read.csv(path, stringsAsFactors = FALSE); p$date <- as.Date(p$date); p[order(p$date), ]
}

# Value of a Cboe series known before date d: the last non-missing observation dated strictly before d.
# Returns NA where none exists or where it is more than max_gap calendar days old.
lag_align <- function(p, col, d, max_gap = 7) {
  ok <- !is.na(p[[col]]); pd <- as.numeric(p$date[ok]); pv <- p[[col]][ok]; d <- as.numeric(d)
  k <- findInterval(d - 0.5, pd); out <- rep(NA_real_, length(d))
  hit <- k > 0; out[hit] <- pv[k[hit]]; out[hit & (d - pd[pmax(k, 1)]) > max_gap] <- NA_real_
  out
}

# Vectorised golden-section search: minimises each component of f over [lo, hi]; f maps a p-vector to p losses.
gs_vec <- function(f, lo, hi, p, iter = 40L) {
  g <- (sqrt(5) - 1) / 2; a <- rep(lo, p); b <- rep(hi, p)
  c <- b - g * (b - a); d <- a + g * (b - a); fc <- f(c); fd <- f(d)
  for (k in seq_len(iter)) {
    L <- fc < fd
    b[L] <- d[L]; d[L] <- c[L]; fd[L] <- fc[L]; c[L] <- b[L] - g * (b[L] - a[L])
    a[!L] <- c[!L]; c[!L] <- d[!L]; fc[!L] <- fd[!L]; d[!L] <- a[!L] + g * (b[!L] - a[!L])
    x <- ifelse(L, c, d); fx <- f(x); fc[L] <- fx[L]; fd[!L] <- fx[!L]
  }
  (a + b) / 2
}

# Per-stock mean negative log-likelihood of z under scale exp(lm) and shape(e); lm and e are n x p or recyclable.
nll_cols <- function(z, lm, e) {
  if (!is.null(dim(e))) return(-colMeans(lf(z / exp(lm), shape(e)) - lm))
  # e is per stock (constant shape): same value, with lgamma evaluated once per column
  v <- shape(e); h <- v - 2; x <- z / exp(lm); lmm <- if (is.null(dim(lm))) lm else colMeans(lm)
  q <- colMeans(log1p(sweep(x * x, 2, h, "/")))
  -(lgamma((v + 1) / 2) - lgamma(v / 2) - .5 * log(pi * h) - (v + 1) / 2 * q - lmm)
}

# Model: log m_{t,j} = th0_j + th1 * U_{t,j};  eta_{t,j} = et_j + ka * S_t.  U is n x p, S an n-vector (or NULL).
# Given pooled (th1, ka), fit per-stock (th0_j, et_j) on the training rows by coordinate golden section.
inner_fit <- function(zt, Ut, St, th1, ka, et0, scale = TRUE, shape_dyn = TRUE, rounds = 3L, iter = 30L) {
  p <- ncol(zt); n <- nrow(zt); th0 <- rep(0, p); et <- et0
  LM <- function(th0) if (scale) sweep(th1 * Ut, 2, th0, "+") else matrix(0, n, p)
  EM <- function(et) if (shape_dyn) outer(ka * St, et, "+") else et   # vector: constant shape per stock
  for (r in seq_len(if (scale) rounds else 1L)) {
    if (scale) { em <- EM(et)
      if (shape_dyn) {   # shape fixed during the scale search: evaluate its lgamma terms once
        v <- shape(em); h <- v - 2; K <- lgamma((v + 1) / 2) - lgamma(v / 2) - .5 * log(pi * h); w <- (v + 1) / 2
        f0 <- function(x) { lm <- LM(x); xx <- zt / exp(lm); -colMeans(K - w * log1p(xx * xx / h) - lm) }
      } else f0 <- function(x) nll_cols(zt, LM(x), em)
      th0 <- gs_vec(f0, -1, 1, p, iter) }
    lm <- LM(th0); et <- gs_vec(function(x) nll_cols(zt, lm, EM(x)), -8, 8, p, iter)
  }
  list(th0 = th0, et = et, loss = sum(nll_cols(zt, LM(th0), EM(et))))
}

# Fit one model on the training rows. kind: "V" (scale), "S" (shape), "VS" (both). Returns pooled and per-stock params.
oi_fit <- function(zt, Ut, St, et0, kind, start = c(0, 0)) {
  sc <- kind %in% c("V", "VS"); sh <- kind %in% c("S", "VS")
  obj <- function(th1, ka) inner_fit(zt, Ut, St, th1, ka, et0, sc, sh)$loss
  if (kind == "V") { o <- optimize(function(x) obj(x, 0), c(-1.5, 1.5), tol = 1e-4); par <- c(o$minimum, 0) }
  else if (kind == "S") { o <- optimize(function(x) obj(0, x), c(-3, 3), tol = 1e-4); par <- c(0, o$minimum) }
  else { o <- optim(start, function(q) obj(q[1], q[2]), method = "Nelder-Mead", control = list(maxit = 60, reltol = 1e-8))
         par <- o$par }
  best <- inner_fit(zt, Ut, St, par[1], par[2], et0, sc, sh)
  zero <- inner_fit(zt, Ut, St, 0, 0, et0, sc, sh)      # nesting guard: pooled slopes at 0
  if (zero$loss <= best$loss) { best <- zero; par <- c(0, 0) }
  c(list(th1 = par[1], ka = par[2], kind = kind), best)
}

# Full-sample scale-multiplier log and shape paths implied by a fit.
oi_paths <- function(fit, U, S) {
  n <- nrow(U); p <- ncol(U)
  lm <- if (fit$kind %in% c("V", "VS")) sweep(fit$th1 * U, 2, fit$th0, "+") else matrix(0, n, p)
  e  <- if (fit$kind %in% c("S", "VS")) outer(fit$ka * S, fit$et, "+") else matrix(fit$et, n, p, byrow = TRUE)
  list(lm = lm, nu = shape(e))
}
