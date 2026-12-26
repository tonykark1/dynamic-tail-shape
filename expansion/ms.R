# Two-regime GJR-t benchmark (expansion/PROTOCOL-msgarch.md), estimated with the MSGARCH package. Source R/shape.R first.
suppressPackageStartupMessages(library(MSGARCH))
ms_spec <- function(k, common) { g <- function(x) rep(x, k)
  if (k > 1 && common) CreateSpec(list(model = g("gjrGARCH")), list(distribution = g("std")), constraint.spec = list(regime.const = "nu"))
  else CreateSpec(list(model = g("gjrGARCH")), list(distribution = g("std"))) }
MS_SPEC <- list(SR = ms_spec(1L), MS = ms_spec(2L, TRUE), MSN = ms_spec(2L, FALSE))
MS_OPT <- function(vPw, f_nll, spec, data, do.plm) optim(vPw, f_nll, spec = spec, data = data, do.plm = do.plm, method = "BFGS")
ms_ml <- function(name, e, starts) {   # best of several starts; a failed start is counted, never hidden
  L <- lapply(starts, function(s) tryCatch(suppressWarnings({ ctr <- list(do.se = FALSE, OptimFUN = MS_OPT); if (!is.null(s)) ctr$par0 <- s
    f <- FitML(MS_SPEC[[name]], e, ctr = ctr); if (!is.finite(f$loglik)) stop("likelihood"); f }), error = function(err) NULL))
  ok <- !vapply(L, is.null, TRUE); if (!any(ok)) return(NULL)
  ll <- vapply(L, function(f) if (is.null(f)) -Inf else f$loglik, 0.); b <- which.max(ll)
  list(par = L[[b]]$par, ll = ll[b], start = b, failed = sum(!ok))
}
ms_fit <- function(e) {   # e: training residuals of one stock
  sr <- ms_ml("SR", e, list(NULL)); if (is.null(sr)) return(NULL)
  p <- sr$par; two <- c(setNames(p, paste0(sub("_1$", "", names(p)), "_1")), setNames(p, paste0(sub("_1$", "", names(p)), "_2")), P_1_1 = .95, P_2_1 = .05)
  two[["alpha0_1"]] <- .7 * two[["alpha0_1"]]; two[["alpha0_2"]] <- 1.5 * two[["alpha0_2"]]   # identical regimes are a saddle point
  ms <- ms_ml("MS", e, list(NULL, two)); if (is.null(ms)) return(NULL)
  msn <- ms_ml("MSN", e, list(NULL, ms$par)); if (is.null(msn)) return(NULL)
  list(SR = sr, MS = ms, MSN = msn)
}
ms_path <- function(name, par, e) {   # predicted regime probabilities, regime sd and nu for every day of e
  s <- MS_SPEC[[name]]; n <- length(e); k <- if (name == "SR") 1L else 2L; pm <- matrix(par, 1, dimnames = list(NULL, names(par)))
  P <- if (k == 1L) matrix(1, n, 1) else matrix(State(s, par = par, data = e)$PredProb[seq_len(n), 1, ], n, k)
  h <- s$rcpp.func$calc_ht(pm, e); H <- matrix(if (k == 1L) h[seq_len(n), 1] else h[seq_len(n), 1, 1:2], n, k)
  list(P = P, S = sqrt(H), nu = matrix(par[paste0("nu_", seq_len(k))], n, k, byrow = TRUE))
}
mix_cdf <- function(x, m) rowSums(m$P * pt(x / (m$S * sqrt((m$nu - 2) / m$nu)), m$nu))
mix_pdf <- function(x, m) { s <- m$S * sqrt((m$nu - 2) / m$nu); rowSums(m$P * dt(x / s, m$nu) / s) }
mix_var <- function(alpha, m) {   # bisection inside the regime quantiles, which bracket the mixture quantile
  Q <- m$S * sqrt((m$nu - 2) / m$nu) * qt(alpha, m$nu); lo <- do.call(pmin, as.data.frame(Q)); hi <- do.call(pmax, as.data.frame(Q))
  for (i in 1:60) { mid <- (lo + hi) / 2; up <- mix_cdf(mid, m) < alpha; lo[up] <- mid[up]; hi[!up] <- mid[!up] }
  (lo + hi) / 2 }
mix_es <- function(q, alpha, m) { s <- m$S * sqrt((m$nu - 2) / m$nu); x <- q / s; -rowSums(m$P * s * (m$nu + x^2) / (m$nu - 1) * dt(x, m$nu)) / alpha }
fz0 <- function(q, e, r, alpha) { stopifnot(all(e < 0)); -(r <= q) * (q - r) / (alpha * e) + q / e + log(-e) - 1 }
ms_score <- function(e, mu, m, i) {   # e residuals, mu mean, m path, i target rows
  m <- lapply(m, function(x) x[i, , drop = FALSE]); x <- e[i]; q9 <- mix_var(.01, m); q7 <- mix_var(.025, m)
  data.table(log_density = log(mix_pdf(x, m)), fz975 = fz0(mu + q7, mu + mix_es(q7, .025, m), mu + x, .025), fz99 = fz0(mu + q9, mu + mix_es(q9, .01, m), mu + x, .01), hit99 = x <= q9)
}
