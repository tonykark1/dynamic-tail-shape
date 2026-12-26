# Forward test (expansion/PROTOCOL-forward-2027.md): parameters are fitted and hashed before the test year, scores are computed after it.
#   Rscript --vanilla expansion/forward.R fit   PANEL CUTOFF OUT RETDIR RANGEFILE   last 1,000 sessions up to CUTOFF -> OUT/fit-PANEL.rds, OUT/params-PANEL.csv
#   Rscript --vanilla expansion/forward.R score PANEL YEAR   OUT RETDIR RANGEFILE [RETDIR2 RANGEFILE2 ...]   stored parameters, sessions of YEAR -> OUT/score-PANEL-YEAR.rds
# Further pairs are earlier snapshots, newest first. A stock missing from the first one is taken from the newest snapshot that has it.
# Eligibility uses training data only. A stock that stops trading is scored to its last session.
source("R/shape.R"); source("expansion/calib.R"); source("expansion/tailfix.R"); source("expansion/ivrv.R"); source("expansion/impdens.R"); source("expansion/garchx.R"); source("expansion/range.R")
fw_gjr <- function(x) {   # specification and admissibility of expansion/worker.R
  spec <- rugarch::ugarchspec(variance.model = list(model = "gjrGARCH", garchOrder = c(1, 1)), mean.model = list(armaOrder = c(0, 0), include.mean = TRUE), distribution.model = "std")
  for (solver in c("solnp", "nlminb")) { f <- tryCatch(suppressWarnings(rugarch::ugarchfit(spec, x, solver = solver)), error = function(e) NULL)
    if (!is.null(f) && f@fit$convergence == 0) { c <- rugarch::coef(f); g <- c[["gamma1"]]
      if (all(is.finite(c)) && c[["omega"]] > 0 && min(c[["alpha1"]], c[["alpha1"]] + g, c[["beta1"]]) >= 0 && c[["alpha1"]] + g / 2 + c[["beta1"]] < 1)
        return(list(coef = c, sigma = as.numeric(rugarch::sigma(f)))) } }
  NULL
}
fw_read <- function(dir, rangefile) { r <- fread(file.path(dir, "returns-wide.csv")); f <- fread(file.path(dir, "adjflag-wide.csv")); k <- fread(rangefile); d <- as.IDate(r$date)
  stopifnot(identical(d, as.IDate(f$date)), identical(d, as.IDate(k$date)), !is.unsorted(d, strictly = TRUE))
  s <- names(r)[-1]; list(dates = d, symbols = s, y = as.matrix(r[, -1]), flag = as.matrix(f[, s, with = FALSE]), PK = as.matrix(k[, s, with = FALSE])) }
fw_fill <- function(D, B, want) {   # add the stocks in `want` that D lacks from the earlier snapshot B, on D's calendar
  s <- setdiff(intersect(want, B$symbols), D$symbols); if (!length(s)) return(D); i <- match(D$dates, B$dates)
  for (k in c("y", "flag", "PK")) D[[k]] <- cbind(D[[k]], B[[k]][i, s, drop = FALSE]); D$symbols <- c(D$symbols, s); D
}
fw_fit <- function(D, cutoff, n_train = 1000L) {
  tr <- tail(which(D$dates <= as.IDate(cutoff)), n_train); stopifnot(length(tr) == n_train, tr[1] > 1L)
  Y <- D$y[tr, , drop = FALSE]; why <- setNames(rep("", ncol(Y)), D$symbols)
  why[colSums(D$flag[tr, , drop = FALSE] == 1, na.rm = TRUE) > 0] <- "adjustment flag"; why[colSums(is.na(Y)) > 0] <- "incomplete training history"
  G <- list(); for (s in names(why)[why == ""]) { g <- fw_gjr(Y[, s]); if (is.null(g)) why[s] <- "no admissible GJR fit" else if (min(g$sigma) < .05) why[s] <- "degenerate GJR volatility" else if (mean(Y[, s] == 0) > .10) why[s] <- "stale prices" else G[[s]] <- g }
  s <- names(G); Y <- Y[, s, drop = FALSE]; PK <- D$PK[tr, s, drop = FALSE]; p <- length(s); FM <- function(v) matrix(v, n_train, p, byrow = TRUE)
  mu <- vapply(G, function(g) g$coef[["mu"]], 0.); sig <- vapply(G, `[[`, numeric(n_train), "sigma"); C <- t(vapply(G, function(g) g$coef[c("omega", "alpha1", "gamma1", "beta1")], numeric(4)))
  E <- sweep(Y, 2, mu); z <- E / sig; nu <- constant(z); ab <- fitgas(z, eta(nu)); c1 <- fit_offset(z, FM(eta(nu)))[["offset"]]
  X <- lapply(seq_len(p), function(j) fit_rx(E[, j], PK[, j], seq_len(n_train), C[j, ], nu[j], sig[1, j]^2)); sx <- vapply(X, `[[`, numeric(n_train), "sigma"); nx <- vapply(X, `[[`, 0., "nu")
  zx <- E / sx; abx <- fitgas(zx, eta(nx)); cx <- fit_offset(zx, FM(eta(nx)))[["offset"]]
  par <- data.table(symbol = s, mu = mu, h1 = sig[1, ]^2, C, nu = nu, A = ab[1], B = ab[2], offset = c1, rx_scale = vapply(X, `[[`, 0., "scale"), t(vapply(X, function(f) c(p0 = unname(f$p0), p1 = unname(f$p1)), numeric(10))), rx_nu = nx, rx_A = abx[1], rx_B = abx[2], rx_offset = cx)
  list(par = par, dates = D$dates[tr], Y = Y, PK = PK, excluded = data.table(symbol = names(why), reason = why)[reason != ""])
}
fw_score <- function(F, D, year) {
  te <- which(year(D$dates) == year); stopifnot(length(te) > 0, D$dates[te[1]] > tail(F$dates, 1)); n0 <- length(F$dates)
  rbindlist(lapply(seq_len(nrow(F$par)), function(j) { q <- F$par[j]; s <- q$symbol; if (!s %in% D$symbols) return(NULL)
    use <- te[is.finite(D$y[te, s])]; if (!length(use)) return(NULL)   # missing sessions are skipped, the state is carried over them
    y <- c(F$Y[, s], D$y[use, s]); pk <- c(F$PK[, s], D$PK[use, s]); n <- length(y); i <- (n0 + 1L):n; e <- y - q$mu; v <- c(NA, pk[-n]); kn <- is.finite(v); v[!kn] <- 1; v <- v * q$rx_scale
    g <- c(q$omega, q$alpha1, q$gamma1, q$beta1, 0); s1 <- sqrt(gx_path(e, rep(1, n), rep(FALSE, n), g, g, q$h1)); s2 <- sqrt(gx_path(e, v, kn, unlist(q[, paste0("p0", 1:5), with = FALSE]), unlist(q[, paste0("p1", 1:5), with = FALSE]), q$h1))
    one <- function(sg, nu, A, B, off, nm) { z <- matrix(e / sg); b <- eta(nu); M <- setNames(list(matrix(nu, n, 1), gas(z, b, A, B), matrix(shape(b + off), n, 1)), nm)
      rbindlist(lapply(nm, function(m) as.data.table(evaluate(z, matrix(q$mu, n, 1), matrix(sg), M[[m]], i))[, .(date = D$dates[use], symbol = s, log_density, fz975, fz99, hit99, model = m)])) }
    rbind(one(s1, q$nu, q$A, q$B, q$offset, c("M1", "M3", "M1c")), one(s2, q$rx_nu, q$rx_A, q$rx_B, q$rx_offset, c("RX", "RXG", "RXc"))) }))
}
if (sys.nframe() == 0L) { a <- commandArgs(TRUE); D <- fw_read(a[5], a[6]); dir.create(a[4], recursive = TRUE, showWarnings = FALSE)
  if (a[1] == "fit") { f <- file.path(a[4], sprintf("fit-%s.rds", a[2])); if (file.exists(f)) stop("refusing to overwrite frozen parameters: ", f)
    F <- fw_fit(D, a[3]); fwrite(F$par, file.path(a[4], sprintf("params-%s.csv", a[2]))); fwrite(F$excluded, file.path(a[4], sprintf("excluded-%s.csv", a[2]))); saveRDS(F, f)
    cat(a[2], nrow(F$par), "stocks fitted,", nrow(F$excluded), "excluded, window", format(range(F$dates)), "\n") }
  if (a[1] == "score") { F <- readRDS(file.path(a[4], sprintf("fit-%s.rds", a[2]))); b <- a[-(1:6)]; while (length(b) >= 2) { n <- length(D$symbols); D <- fw_fill(D, fw_read(b[1], b[2]), F$par$symbol); if (length(D$symbols) > n) cat("from", b[1], ":", D$symbols[-seq_len(n)], "\n"); b <- b[-(1:2)] }
    lost <- setdiff(F$par$symbol, D$symbols); if (length(lost)) cat("no data in any snapshot:", lost, "\n"); R <- fw_score(F, D, as.integer(a[3])); stopifnot(!anyNA(R)); saveRDS(R, file.path(a[4], sprintf("score-%s-%s.rds", a[2], a[3]))); cat(a[2], a[3], uniqueN(R$symbol), "stocks", R[model == "M1", .N], "stock-days\n") }
}
