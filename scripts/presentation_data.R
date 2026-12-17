# Aggregates for the presentation exhibits (docs/presentation.md). Retrospective; no new forecasts.
#   Rscript --vanilla scripts/presentation_data.R
# Reads the local v8 stage D files (17 equity panels, untuned M1_L/M3_L and tuned M1S_f99/M3S_f99) and writes
# presentation/{by-market-ci.csv, daily-diff.csv, consistency.csv}. Date-level cross-sectional means only; no returns.
suppressPackageStartupMessages(library(data.table))
res <- "presentation"; dir.create(res, showWarnings = FALSE)
panels <- c(us = "long-v1", setNames(paste0("intl-v1/", c("uk", "de", "fr", "ch", "nl", "es", "it", "se", "jp", "au", "hk", "gr")),
  c("uk", "de", "fr", "ch", "nl", "es", "it", "se", "jp", "au", "hk", "gr")),
  setNames(paste0("v7-markets/", c("ca", "in", "kr", "br")), c("ca", "in", "kr", "br")))
mods <- c("M1_L", "M3_L", "M1S_f99", "M3S_f99")
K <- list(c("log_density", "M3_L", "M1_L"), c("fz975", "M3_L", "M1_L"), c("fz99", "M3_L", "M1_L"), c("fz99", "M3S_f99", "M1S_f99"))

rows <- rbindlist(lapply(names(panels), function(k) rbindlist(lapply(Sys.glob(file.path("expansion", panels[[k]], "stageD", "tune-*.rds")),
  function(f) readRDS(f)$rows[model %in% mods, .(date = as.character(date), symbol, model, log_density, fz975, fz99)]))[, market := k]))
wide <- function(m) { d <- dcast(rows, date + market + symbol ~ model, value.var = m)
  d <- d[complete.cases(d[, ..mods])]; d[is.finite(rowSums(d[, ..mods] * 1))] }
W <- setNames(lapply(c("log_density", "fz975", "fz99"), wide), c("log_density", "fz975", "fz99"))
cat(uniqueN(W$fz99$market), "panels,", nrow(W$fz99), "matched stock-days,", uniqueN(W$fz99$symbol), "symbols\n")

boot_ci <- function(v, block = 20L, reps = 2000L, seed = 20261201L) {   # circular block bootstrap, as report_v8_inference.R
  n <- length(v); set.seed(seed); k <- ceiling(n / block)
  bm <- vapply(seq_len(reps), function(r) mean(v[((as.vector(outer(0:(block - 1L), sample.int(n, k, TRUE), "+")) - 1L) %% n + 1L)[seq_len(n)]]), 0.)
  quantile(bm, c(.025, .975), names = FALSE)
}
lab <- function(k) sprintf("%s: %s - %s", k[1], k[2], k[3])

BM <- list(); DD <- list(); CS <- list()
for (k in K) {
  d <- copy(W[[k[1]]])[, x := get(k[2]) - get(k[3])]
  for (m in unique(d$market)) {
    s <- d[market == m, .(x = mean(x)), by = date][order(date)]
    q <- boot_ci(s$x)
    BM[[length(BM) + 1]] <- data.table(contrast = lab(k), market = m, estimate = mean(s$x), lower = q[1], upper = q[2],
      dates = nrow(s), stocks = uniqueN(d[market == m]$symbol), stock_days = nrow(d[market == m]))
  }
  s <- d[, .(x = mean(x), n = .N), by = date][order(date)]
  q <- boot_ci(s$x)
  BM[[length(BM) + 1]] <- data.table(contrast = lab(k), market = "pooled", estimate = mean(s$x), lower = q[1], upper = q[2],
    dates = nrow(s), stocks = uniqueN(d$symbol), stock_days = nrow(d))
  DD[[length(DD) + 1]] <- s[, contrast := lab(k)]
  # Loss-difference consistency, after Goulet Coulombe (2026). "Advantage" is signed so that positive favours the dynamic model.
  a <- if (k[1] == "log_density") s$x else -s$x
  cum <- cumsum(a); dd <- max(cummax(c(0, cum))[-1] - cum)
  yr <- s[, .(a = mean(if (k[1] == "log_density") x else -x)), by = .(y = substr(date, 1, 4))]
  CS[[length(CS) + 1]] <- data.table(contrast = lab(k), mean_advantage = mean(a), lower = if (k[1] == "log_density") q[1] else -q[2],
    upper = if (k[1] == "log_density") q[2] else -q[1], hit_rate_days = mean(a > 0), years_favouring = sum(yr$a > 0), years = nrow(yr),
    annualised_ratio = mean(a) / sd(a) * sqrt(252), max_drawdown = dd, rho1 = acf(a, lag.max = 1, plot = FALSE)$acf[2], dates = length(a))
}
fwrite(rbindlist(BM), file.path(res, "by-market-ci.csv"))
fwrite(rbindlist(DD)[, .(contrast, date, x, n)], file.path(res, "daily-diff.csv"))
fwrite(rbindlist(CS), file.path(res, "consistency.csv"))
cat("presentation aggregates written\n")
