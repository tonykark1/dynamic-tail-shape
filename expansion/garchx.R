# Refitted GARCH-X and refitted implied-volatility blend (expansion/PROTOCOL-garchx.md).
# Source R/shape.R, expansion/ivrv.R and expansion/impdens.R first.
suppressPackageStartupMessages(library(data.table))
# h[i] uses e, h and the quote of day i-1 only: v[i], known[i] are already aligned to the target day i.
# p0, p1 = (w, a, g, b, d) for days without and with a quote. h[0] = h1.
Rcpp::cppFunction(plugins = "cpp11", code = '
NumericVector gx_path(NumericVector e, NumericVector v, LogicalVector known, NumericVector p0, NumericVector p1, double h1) {
  int n = e.size(); NumericVector h(n); h[0] = h1;
  for (int i = 1; i < n; i++) {
    const NumericVector& p = known[i] ? p1 : p0;
    double e2 = e[i-1] * e[i-1];
    h[i] = p[0] + (p[1] + (e[i-1] < 0 ? p[2] : 0.0)) * e2 + p[3] * h[i-1] + (known[i] ? p[4] * v[i] : 0.0);
  }
  return h;
}')
# mean negative log-likelihood of the standardized Student-t, log variance = (1 - th) log h + th log v + 2 k on known days
Rcpp::cppFunction(plugins = "cpp11", code = '
double gx_nll(NumericVector e, NumericVector h, NumericVector v, LogicalVector known, double nu, double k, double th) {
  int n = e.size(); double hh = nu - 2, s = 0;
  double c = R::lgammafn((nu + 1) / 2) - R::lgammafn(nu / 2) - 0.5 * std::log(M_PI * hh);
  for (int i = 0; i < n; i++) {
    if (!(h[i] > 0)) return 1e10;
    double lv = std::log(h[i]);
    if (known[i]) lv = (1 - th) * lv + th * std::log(v[i]) + 2 * k;
    s += c - (nu + 1) / 2 * std::log1p(e[i] * e[i] * std::exp(-lv) / hh) - 0.5 * lv;
  }
  return R_finite(s) ? -s / n : 1e10;
}')

GX_MIN_KNOWN <- 250L
persist <- function(p) p[2] + p[3] / 2 + p[4]
admissible <- function(p) p[2] + p[3] >= 0 && persist(p) < .9999

# One stock. e: demeaned training returns, v: implied daily variance for the target day (any value where !known).
# start: stored GJR (omega, alpha, gamma, beta), nu0, h1 = variance on day 1. Works in units of the training variance.
fit_gx <- function(e, v, known, start, nu0, h1, min_known = GX_MIN_KNOWN) {
  s2 <- mean(e^2); e <- e / sqrt(s2); v <- ifelse(known, v / s2, 1); h1 <- h1 / s2; g0 <- c(start[1] / s2, start[2:4])
  two <- sum(known) >= min_known; free0 <- !two || sum(!known) >= min_known   # deviation 1: a regime needs min_known days of its own
  if (two && free0 && !admissible(g0)) g0[4] <- g0[4] - (persist(g0) - .999)   # stored persistence at the limit: every start was rejected before (PROTOCOL-range.md, deviation 2)
  unpack <- function(x) { if (!free0) return(list(p0 = c(g0, 0), p1 = x[1:5], nu = x[6]))
    p0 <- c(x[1:4], 0); list(p0 = p0, p1 = if (two) x[5:9] else p0, nu = x[length(x)]) }
  obj <- function(x) { if (anyNA(x)) return(1e10); q <- unpack(x); if ((free0 && !admissible(q$p0)) || !admissible(q$p1)) return(1e10)
    gx_nll(e, gx_path(e, v, known, q$p0, q$p1, h1), v, known, q$nu, 0, 0) }
  nu0 <- min(max(nu0, 2.2), 59); g0[1] <- max(g0[1], 1e-6)
  if (two) {
    st <- list(c(g0, g0, 0, nu0), c(g0, g0[1], g0[2:3] / 2, g0[4] * .5, .4, nu0), c(g0, .01, .02, .03, .1, .75, nu0))
    lo <- c(0, 0, -.5, 0, 0, 0, -.5, 0, 0, 2.1); up <- c(5, 1, 1, .9999, 5, 1, 1, .9999, 5, 60)
  } else {
    st <- list(c(g0, nu0), c(.05, .03, .06, .88, nu0)); lo <- c(0, 0, -.5, 0, 2.1); up <- c(5, 1, 1, .9999, 60)
  }
  if (!free0) { st <- lapply(st, `[`, 5:10); lo <- lo[5:10]; up <- up[5:10] }
  fits <- lapply(st, function(x) nlminb(pmin(pmax(x, lo), up), obj, lower = lo, upper = up, control = list(iter.max = 500, eval.max = 2000)))
  start_nll <- obj(pmin(pmax(st[[1]], lo), up)); val <- vapply(fits, `[[`, 0., "objective"); best <- fits[[which.min(val)]]
  if (!is.finite(best$objective) || best$objective >= 1e9) stop("GX fit failed")
  if (start_nll < best$objective) best <- list(par = pmin(pmax(st[[1]], lo), up), objective = start_nll, convergence = 99L)
  q <- unpack(best$par); q$p0[1] <- q$p0[1] * s2; q$p1[1] <- q$p1[1] * s2
  list(p0 = q$p0, p1 = q$p1, nu = q$nu, two = two, free0 = free0, conv = best$convergence, gain = start_nll - best$objective,
       spread = diff(range(val)))
}

# One stock, blend: GJR coefficients and nu refitted given pooled (k, th).
fit_v2r1 <- function(e, v, known, start, nu0, h1, k, th) {
  s2 <- mean(e^2); e <- e / sqrt(s2); v <- ifelse(known, v / s2, 1); h1 <- h1 / s2; g0 <- c(max(start[1] / s2, 1e-6), start[2:4])
  obj <- function(x) { if (anyNA(x)) return(1e10); p <- c(x[1:4], 0); if (!admissible(p)) return(1e10)
    gx_nll(e, gx_path(e, v, known, p, p, h1), v, known, x[5], k, th) }
  lo <- c(0, 0, -.5, 0, 2.1); up <- c(5, 1, 1, .9999, 60); st <- list(c(g0, min(max(nu0, 2.2), 59)), c(.05, .03, .06, .88, 6))
  fits <- lapply(st, function(x) nlminb(pmin(pmax(x, lo), up), obj, lower = lo, upper = up, control = list(iter.max = 500, eval.max = 2000)))
  s0 <- obj(pmin(pmax(st[[1]], lo), up)); best <- fits[[which.min(vapply(fits, `[[`, 0., "objective"))]]
  if (!is.finite(best$objective) || best$objective >= 1e9) stop("V2R fit failed")
  if (s0 < best$objective) best <- list(par = pmin(pmax(st[[1]], lo), up), objective = s0, convergence = 99L)
  list(p = c(best$par[1] * s2, best$par[2:4], 0), nu = best$par[5], conv = best$convergence, gain = s0 - best$objective)
}

# Test-year inputs shared by the CPU worker and the GPU export. Same construction as worker_impdens.R.
iv_origin <- function(year, lag = 1L, nsym = 0L, out = Sys.getenv("EXP_OUT", "expansion/long-v1"), n_train = 1000L) {
  b <- readRDS(file.path(out, "stageA2", sprintf("origin-%d-gjr.rds", year)))
  ex <- fread(file.path(out, "excluded-stock-origins.csv")); drop <- b$symbols %in% ex$symbol[ex$year == year]
  P <- impdens_panel(); keep <- !drop & b$symbols %in% unique(P$symbol); if (nsym > 0) keep <- keep & cumsum(keep) <= nsym
  y <- b$y[, keep, drop = FALSE]; sig <- b$sigma[, keep, drop = FALSE]; mu <- b$mu[keep]; symbols <- b$symbols[keep]
  w <- fread(file.path(out, "returns-wide.csv"), select = 1L); k0 <- match(as.IDate(b$dates[1]), as.IDate(w[[1]]))
  dates <- as.IDate(w[[1]])[(k0 - n_train):(k0 + length(b$dates) - 1L)]; n <- nrow(y); p <- ncol(y)
  stopifnot(length(dates) == n, !anyNA(dates))
  IV <- ivrv_align(P, dates, symbols)$IV
  IVl <- rbind(matrix(NA, lag, p), IV[seq_len(n - lag), , drop = FALSE])   # row i: quote usable for target day i
  D <- log(100 * IVl / sqrt(252)) - log(sig); known <- is.finite(D); D[!known] <- 0
  v <- (100 * IVl)^2 / 252; v[!known] <- 1
  M <- matrix(mu, n, p, byrow = TRUE)
  list(year = year, y = y, mu = M, e = y - M, sig = sig, z = (y - M) / sig, D = D, known = known, v = v, symbols = symbols,
       test_dates = b$dates, n = n, p = p, train = seq_len(n_train), targets = (n_train + 1L):n)
}
gjr_coef <- function(symbols, year, out = Sys.getenv("EXP_OUT", "expansion/long-v1")) t(vapply(symbols, function(s) {
  o <- Filter(function(x) x$year == year, readRDS(file.path(out, "stageA", paste0(s, ".rds")))$origins); stopifnot(length(o) == 1L)
  o[[1]]$gjr$coef[c("omega", "alpha1", "gamma1", "beta1")] }, numeric(4)))

# Post hoc repair of the V2R fits (PROTOCOL-garchx.md, repair 1). Same admissible set as fit_v2r1 without a wall inside the search region:
# persistence P = b + up/2 + down/2 < .9999 with up = alpha >= 0 and down = alpha + gamma >= 0, split by softmax. x = (log w, logit P, two log shares, logit nu).
v2r_unpack <- function(x) { P <- .9999 * plogis(x[2]); s <- exp(c(0, x[3:4])); s <- P * s / sum(s)
  list(p = unname(c(exp(x[1]), 2 * s[2], 2 * (s[3] - s[2]), s[1], 0)), nu = unname(2.1 + 57.9 * plogis(x[5]))) }
v2r_pack <- function(g, nu) { up <- max(g[2], 1e-4) / 2; down <- max(g[2] + g[3], 1e-4) / 2; b <- max(g[4], 1e-3); P <- min(b + up + down, .9995)
  unname(c(log(max(g[1], 1e-6)), qlogis(P / .9999), log(up / b), log(down / b), qlogis((min(max(nu, 2.2), 59) - 2.1) / 57.9))) }
fit_v2r2 <- function(e, v, known, start, nu0, h1, k, th) {
  s2 <- mean(e^2); e <- e / sqrt(s2); v <- ifelse(known, v / s2, 1); h1 <- h1 / s2; g0 <- c(start[1] / s2, start[2:4])
  obj <- function(x) { if (anyNA(x)) return(1e10); q <- v2r_unpack(x); gx_nll(e, gx_path(e, v, known, q$p, q$p, h1), v, known, q$nu, k, th) }
  lo <- c(-14, -6, -12, -12, -9); up <- c(3, 12, 6, 6, 9)
  st <- list(v2r_pack(g0, nu0), v2r_pack(c(.05, .03, .06, .88), 6), v2r_pack(c(.2, .1, .1, .5), 6))
  fits <- lapply(st, function(x) nlminb(pmin(pmax(x, lo), up), obj, lower = lo, upper = up, control = list(iter.max = 500, eval.max = 2000)))
  val <- vapply(fits, `[[`, 0., "objective"); best <- fits[[which.min(val)]]; if (!is.finite(best$objective) || best$objective >= 1e9) stop("V2R fit failed")
  q <- v2r_unpack(best$par); q$p[1] <- q$p[1] * s2
  list(p = q$p, nu = q$nu, conv = best$convergence, spread = diff(sort(val))[1], objective = best$objective)
}
