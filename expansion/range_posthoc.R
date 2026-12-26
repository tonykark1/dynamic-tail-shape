# Post hoc checks for PROTOCOL-range.md (chosen after the results were seen).
#   Rscript --vanilla expansion/range_posthoc.R agg K      (K = 1..4, date sums for a quarter of the panel-years, gitignored)
#   Rscript --vanilla expansion/range_posthoc.R refit K    (K = 1..4, second optimiser on flagged and unflagged RX fits)
#   Rscript --vanilla expansion/range_posthoc.R report     -> expansion/range/posthoc-{concentration,by-year,refit}.csv
suppressPackageStartupMessages(library(data.table)); a <- commandArgs(TRUE); setDTthreads(1); tmp <- "expansion/range/posthoc"
if (a[1] == "agg") { f <- Sys.glob("expansion/range/stage/*.rds"); f <- f[seq_along(f) %% 4 == as.integer(a[2]) %% 4]
  fwrite(rbindlist(lapply(f, function(x) readRDS(x)$rows[, .(fz99 = sum(fz99), ld = sum(log_density), n = .N), by = .(panel, year, date = as.character(date), model)])), file.path(tmp, sprintf("agg-%s.csv", a[2]))) }
if (a[1] == "refit") { source("R/shape.R"); source("expansion/ivrv.R"); source("expansion/impdens.R"); source("expansion/garchx.R"); source("expansion/range.R")
  pick <- list(list("us", 2003L), list("uk", 2010L), list("jp", 2012L), list("kr", 2018L))[[as.integer(a[2])]]
  o <- range_origin(pick[[1]], pick[[2]], 45L); C <- gjr_start(o); tr <- o$train; nu0 <- constant(o$z[tr, ])
  R <- rbindlist(lapply(seq_len(o$p), function(j) { f <- fit_rx(o$e[, j], o$PK[, j], tr, C[j, ], nu0[j], o$sig[1, j]^2)
    e <- o$e[tr, j]; v <- c(NA, o$PK[tr[-1000], j]); kn <- is.finite(v); v[!kn] <- 1; v <- v * f$scale; h1 <- o$sig[1, j]^2; s2 <- mean(e^2)
    # second optimiser: Nelder-Mead from the solution and from a perturbed point, on the regime with a usable range
    ob <- function(x) { p <- c(exp(x[1]) * s2, x[2:5]); nu <- 2.1 + 57.9 * plogis(x[6]); if (anyNA(x) || p[2] < 0 || p[4] < 0 || p[5] < 0 || p[2] > 1 || p[3] < -.5 || p[3] > 1 || p[5] > 1 || !admissible(p)) return(1e10)
      gx_nll(e, gx_path(e, v, kn, f$p0, p, h1), v, kn, nu, 0, 0) }
    x0 <- c(log(max(f$p1[1] / s2, 1e-9)), f$p1[2:5], eta(f$nu)); base <- gx_nll(e, gx_path(e, v, kn, f$p0, f$p1, h1), v, kn, f$nu, 0, 0)
    best <- min(vapply(list(x0, x0 + c(.5, .02, .02, -.1, .05, .3)), function(s) optim(s, ob, method = "Nelder-Mead", control = list(maxit = 3000, reltol = 1e-11))$value, 0.))
    data.table(panel = pick[[1]], year = pick[[2]], symbol_index = j, flagged = f$conv != 0L, gain = base - min(best, base)) })); fwrite(R, file.path(tmp, sprintf("refit-%s.csv", a[2]))) }
if (a[1] == "report") { A <- rbindlist(lapply(1:4, function(k) fread(file.path(tmp, sprintf("agg-%d.csv", k)))))
  K <- list(R1 = c(RX = 1, M1 = -1), "M3 - M1" = c(M3 = 1, M1 = -1), "RXG - RX" = c(RXG = 1, RX = -1), R3 = c(RXG = 1, RX = -1, M3 = -1, M1 = 1), R4 = c(RXc = 1, RX = -1))
  W <- dcast(A, panel + year + date + n ~ model, value.var = "fz99"); boot <- function(v) { n <- length(v); set.seed(20261201L); k <- ceiling(n / 20)
    quantile(vapply(1:2000, function(r) mean(v[((as.vector(outer(0:19, sample.int(n, k, TRUE), "+")) - 1L) %% n + 1L)[seq_len(n)]]), 0.), c(.025, .975), names = FALSE) }
  ser <- function(d, w) d[, .(x = sum(as.matrix(.SD) %*% w) / sum(n)), by = date, .SDcols = names(w)][order(date)]$x
  row <- function(id, lab, v) { q <- boot(v); data.table(id = id, sample = lab, estimate = mean(v), lower = q[1], upper = q[2], dates = length(v)) }
  O <- rbindlist(lapply(names(K), function(k) { v <- ser(W, K[[k]]); fav <- order(v * sign(mean(v)), decreasing = TRUE)
    rbind(row(k, "all", v), row(k, "without 15 most favourable dates", v[-fav[1:15]]), row(k, "without 1% most favourable dates", v[-fav[seq_len(round(length(v) / 100))]]),
      row(k, "without US", ser(W[panel != "us"], K[[k]])), row(k, "first half (to 2010)", ser(W[year <= 2010], K[[k]])), row(k, "second half (from 2011)", ser(W[year > 2010], K[[k]]))) }))
  Y <- rbindlist(lapply(names(K), function(k) W[, .(x = sum(as.matrix(.SD) %*% K[[k]]) / sum(n)), by = .(year, date), .SDcols = names(K[[k]])][, .(id = k, estimate = mean(x)), by = year]))
  F <- rbindlist(lapply(1:4, function(k) fread(file.path(tmp, sprintf("refit-%d.csv", k)))))
  fwrite(O, "expansion/range/posthoc-concentration.csv"); fwrite(dcast(Y, year ~ id, value.var = "estimate"), "expansion/range/posthoc-by-year.csv")
  S <- F[, .(fits = .N, median_gain = median(gain), mean_gain = mean(gain), max_gain = max(gain)), by = .(panel, year, flagged)][order(panel, flagged)]; fwrite(S, "expansion/range/posthoc-refit.csv")
  print(O); print(Y[, .(years = .N, same_sign = mean(sign(estimate) == sign(mean(estimate))), sd_year = sd(estimate)), by = id]); print(S) }
