# Range-based volatility models (expansion/PROTOCOL-range.md).
# Source R/shape.R, expansion/ivrv.R, expansion/impdens.R, expansion/garchx.R first.
RANGE_PANELS <- c(us = "long-v1", setNames(paste0("intl-v1/", c("uk", "de", "fr", "ch", "nl", "es", "it", "se", "jp", "au", "hk", "gr")),
  c("uk", "de", "fr", "ch", "nl", "es", "it", "se", "jp", "au", "hk", "gr")), setNames(paste0("v7-markets/", c("ca", "in", "kr", "br")), c("ca", "in", "kr", "br")))

lag_rows <- function(X) rbind(NA, X[-nrow(X), , drop = FALSE])   # row i holds day i - 1
mean5 <- function(PK, k = 5L, need = 3L) {   # mean of the usable values in rows i-k+1..i, NA if fewer than `need`
  ok <- is.finite(PK); P0 <- PK; P0[!ok] <- 0
  roll <- function(X) { C <- rbind(0, apply(X, 2, cumsum)); i <- seq_len(nrow(X)); C[i + 1L, , drop = FALSE] - C[pmax(i - k, 0L) + 1L, , drop = FALSE] }
  n <- roll(ok * 1); m <- roll(P0) / n; m[n < need] <- NA; m
}
range_origin <- function(panel, year, nsym = 0L, n_train = 1000L) {
  out <- file.path("expansion", RANGE_PANELS[[panel]]); b <- readRDS(file.path(out, "stageA2", sprintf("origin-%d-gjr.rds", year)))
  ex <- fread(file.path(out, "excluded-stock-origins.csv")); keep <- !(b$symbols %in% ex$symbol[ex$year == year])
  if (nsym > 0) keep <- keep & cumsum(keep) <= nsym
  y <- b$y[, keep, drop = FALSE]; sig <- b$sigma[, keep, drop = FALSE]; mu <- b$mu[keep]; symbols <- b$symbols[keep]; n <- nrow(y); p <- ncol(y)
  d <- fread(cmd = NULL, file = file.path("expansion/range/data", paste0(basename(out), ".csv.gz"))); all_dates <- as.IDate(d$date)
  k0 <- match(as.IDate(b$dates[1]), all_dates); rows <- (k0 - n_train):(k0 + length(b$dates) - 1L)
  stopifnot(identical(as.integer(all_dates[rows[-seq_len(n_train)]]), as.integer(as.IDate(b$dates))), length(rows) == n, all(symbols %in% names(d)))
  PK <- as.matrix(d[rows, symbols, with = FALSE]); M <- matrix(mu, n, p, byrow = TRUE)
  list(panel = panel, year = year, out = out, y = y, mu = M, e = y - M, sig = sig, z = (y - M) / sig, PK = unname(PK), symbols = symbols,
       test_dates = b$dates, n = n, p = p, train = seq_len(n_train), targets = (n_train + 1L):n)
}
gjr_start <- function(o) t(vapply(o$symbols, function(s) {
  x <- Filter(function(x) x$year == o$year, readRDS(file.path(o$out, "stageA", paste0(s, ".rds")))$origins); stopifnot(length(x) == 1L)
  x[[1]]$gjr$coef[c("omega", "alpha1", "gamma1", "beta1")] }, numeric(4)))

# RX for one stock. pk: PK aligned to its own day. Returns the full path of sigma and the fit.
fit_rx <- function(e, pk, tr, start, nu0, h1) {
  v <- c(NA, pk[-length(pk)]); known <- is.finite(v); kt <- known[tr]
  c0 <- if (any(kt)) mean(e[tr]^2) / mean(v[tr][kt]) else 1; v[!known] <- 1; v <- v * c0   # PK misses the overnight gap: rescale to the return variance
  f <- fit_gx(e[tr], v[tr], kt, start, nu0, h1)
  c(f, list(sigma = sqrt(gx_path(e, v, known, f$p0, f$p1, h1)), scale = c0))
}
