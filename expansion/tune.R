# Expansion v8 (PROTOCOL-v8.md): tuned shape layers chosen by nested time-series validation inside the training window.
# Requires R/shape.R and expansion/calib.R. Works on standardised residuals z (sessions x stocks).
QS <- c(C05 = .05, C10 = .10, C20 = .20)
TGT <- c(log = "L", f975 = "F975", f99 = "F99")
tloss <- function(T, z, v) switch(T, L = -lf(z, v), F975 = fz0(z, v, .025), F99 = fz0(z, v, .01))
thr <- function(zt, q) apply(zt, 2, quantile, probs = q, names = FALSE)
clamp <- function(p) pmin(pmax(p, c(0, 0)), c(5, .995))

fixed_bank <- function(zt) {   # per-stock eta under each training objective
  p <- ncol(zt); b <- list(L = eta(constant(zt)))
  for (k in names(QS)) b[[k]] <- eta(fixed_shape("C", zt, thr(zt, QS[[k]])))
  b$F975 <- eta(fixed_shape("F975", zt, rep(0, p))); b$F99 <- eta(fixed_shape("F99", zt, rep(0, p)))
  b
}
FIX <- rbind(data.frame(O = "L", w = 0, s = c(0, .5, 1), stringsAsFactors = FALSE),
             expand.grid(O = c(names(QS), "F975", "F99"), w = c(.25, .5, .75, 1), s = c(0, .5, 1), stringsAsFactors = FALSE))
fixed_eta <- function(bank, k) { e <- bank$L + FIX$w[k] * (bank[[FIX$O[k]]] - bank$L); (1 - FIX$s[k]) * e + FIX$s[k] * median(e) }

pooled_fit <- function(O, zt, base, r, driver) {   # one (A, B) for all stocks; robust multi-start
  R <- rmat(r, nrow(zt))
  f <- function(ab) { x <- mean(loss(O, zt, gas_driver(zt, base, ab[1], ab[2], r, driver), R)); if (is.finite(x)) x else Inf }
  g <- expand.grid(a = c(0, .1, .3, .7, 1.5, 3), b = c(0, .5, .8, .9, .95, .99))
  val <- apply(g, 1, f); ord <- order(val)[1:2]
  best <- list(par = unlist(g[ord[1], ]), value = val[ord[1]]); fails <- 0L
  for (i in ord) {
    o <- tryCatch(optim(unlist(g[i, ]), function(p) { q <- clamp(p); f(q) + 1e3 * sum((p - q)^2) },
                        method = "Nelder-Mead", control = list(maxit = 120)), error = function(e) NULL)
    if (is.null(o) || !is.finite(o$value)) { fails <- fails + 1L; next }
    p <- clamp(o$par); v <- f(p); if (v < best$value) best <- list(par = p, value = v)
  }
  list(A = unname(best$par[1]), B = unname(best$par[2]), fails = fails)
}

perstock_fit <- function(zt, base) {   # per-stock (A, B) by log likelihood: vectorised grid + compass search
  p <- ncol(zt)
  f <- function(a, b) { x <- colMeans(-lf(zt, gas(zt, base, a, b))); x[!is.finite(x)] <- Inf; x }
  g <- expand.grid(a = c(0, .1, .3, .7, 1.5), b = c(0, .5, .8, .9, .95, .99))
  V <- vapply(seq_len(nrow(g)), function(i) f(rep(g$a[i], p), rep(g$b[i], p)), numeric(p))
  k <- max.col(-V, ties.method = "first"); a <- g$a[k]; b <- g$b[k]; best <- V[cbind(seq_len(p), k)]
  sa <- rep(.2, p); sb <- rep(.05, p)
  for (it in 1:40) {
    imp <- rep(FALSE, p)
    for (d in list(c(1, 0), c(-1, 0), c(0, 1), c(0, -1))) {
      na <- pmin(pmax(a + d[1] * sa, 0), 5); nb <- pmin(pmax(b + d[2] * sb, 0), .995)
      v <- f(na, nb); up <- v < best - 1e-12
      a[up] <- na[up]; b[up] <- nb[up]; best[up] <- v[up]; imp <- imp | up
    }
    sa[!imp] <- sa[!imp] / 2; sb[!imp] <- sb[!imp] / 2
    if (all(sa < 1e-3 & sb < 1e-4)) break
  }
  list(A = a, B = b, fails = sum(!is.finite(best)))
}

DYN <- c("D0", "D1", "D2", "D3", "D4", "D5", "D6", "D7")
dyn_fit <- function(k, T, zt, base, memo) {   # parameters of dynamic candidate k on window zt; returns A, B, r, driver
  r0 <- rep(0, ncol(zt))
  switch(k,
    D0 = list(A = 0, B = 0, r = r0, driver = "full", fails = 0L),
    D1 = c(memo$D1, list(r = r0, driver = "full")),
    D2 = c(pooled_fit(T, zt, base, r0, "full"), list(r = r0, driver = "full")),
    D3 = , D4 = , D5 = { q <- QS[[match(k, c("D3", "D4", "D5"))]]; r <- thr(zt, q)
                         c(pooled_fit("C", zt, base, r, "cens"), list(r = r, driver = "cens")) },
    D6 = c(memo$D6[c("A", "B", "fails")], list(r = r0, driver = "full")),
    D7 = list(A = .5 * memo$D6$A + .5 * memo$D1$A, B = .5 * memo$D6$B + .5 * memo$D1$B, r = r0, driver = "full", fails = 0L))
}
dyn_all <- function(T, zt, base, cands = DYN) {
  memo <- list()
  if (any(c("D1", "D7") %in% cands)) memo$D1 <- pooled_fit("L", zt, base, rep(0, ncol(zt)), "full")
  if (any(c("D6", "D7") %in% cands)) memo$D6 <- perstock_fit(zt, base)
  setNames(lapply(cands, function(k) if (k == "D2" && T == "L") NULL else dyn_fit(k, T, zt, base, memo)), cands)
}

tune <- function(z, n_train = 1000L, n_in = 750L) {
  win <- seq_len(n_train); inn <- seq_len(n_in); val <- (n_in + 1L):n_train
  zi <- z[inn, , drop = FALSE]; zw <- z[win, , drop = FALSE]; zv <- z[val, , drop = FALSE]; p <- ncol(z)
  # 1. fixed candidates on the inner window, scored on validation
  bank_in <- fixed_bank(zi)
  VF <- t(vapply(seq_len(nrow(FIX)), function(k) { v <- rmat(shape(fixed_eta(bank_in, k)), length(val))
    vapply(TGT, function(T) mean(tloss(T, zv, v)), 0.) }, numeric(3)))
  fsel <- apply(VF, 2, which.min)
  # 2. dynamic candidates on top of each target's fixed choice
  VD <- list(); dsel <- c(); fails <- list()
  for (t in names(TGT)) {
    T <- TGT[[t]]; base <- fixed_eta(bank_in, fsel[[t]]); fits <- dyn_all(T, zi, base)
    vl <- vapply(DYN, function(k) { x <- fits[[k]]; if (is.null(x)) return(NA_real_)
      v <- gas_driver(zw, base, x$A, x$B, x$r, x$driver)[val, , drop = FALSE]; mean(tloss(T, zv, v)) }, 0.)
    VD[[t]] <- vl; dsel[t] <- DYN[which.min(vl)]
    fails[[t]] <- vapply(fits, function(x) if (is.null(x)) NA_real_ else sum(x$fails), 0.)
  }
  # 3. refit the chosen settings on the full window; paths over every row of z
  bank <- fixed_bank(zw); models <- list(); chosen <- list()
  for (t in names(TGT)) {
    T <- TGT[[t]]; base <- fixed_eta(bank, fsel[[t]])
    models[[paste0("M1S_", t)]] <- rmat(shape(base), nrow(z))
    x <- dyn_all(T, zw, base, dsel[[t]])[[1]]
    models[[paste0("M3S_", t)]] <- gas_driver(z, base, x$A, x$B, x$r, x$driver)
    chosen[[t]] <- data.table::data.table(target = t, O = FIX$O[fsel[[t]]], w = FIX$w[fsel[[t]]], s = FIX$s[fsel[[t]]],
      dyn = dsel[[t]], A_med = median(x$A), B_med = median(x$B), A_mean = mean(x$A), refit_fails = sum(x$fails))
  }
  list(models = models, chosen = data.table::rbindlist(chosen), VF = cbind(FIX, VF), VD = do.call(rbind, VD), fails = do.call(rbind, fails))
}
