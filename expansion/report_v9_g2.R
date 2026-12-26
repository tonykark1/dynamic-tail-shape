# v9-4 estimand G2 (M4G - M4E) and daily/yearly series for the M4G figures.
# Run from repo root: Rscript --vanilla expansion/report_v9_g2.R
suppressPackageStartupMessages(library(data.table))
rd <- function(root) fread(file.path(root, "scores", "matched.csv.gz"))
e <- rd("expansion/v9-lstm"); g <- rd("expansion/v9-lstm/gas")
ms <- c("log_density", "fz975", "fz99")
e <- e[, c("date", "symbol", "year", paste0(ms, "_M4E")), with = FALSE]
g <- g[, c("date", "symbol", "year", paste0(ms, c("_M1")), paste0(ms, "_M3"), paste0(ms, "_M4"), paste0(ms, "_M4E")), with = FALSE]
setnames(g, paste0(ms, "_M4E"), paste0(ms, "_M4G"))
w <- merge(g, e, by = c("date", "symbol", "year"))
cat(sprintf("rows: gas %d, joined %d\n", nrow(g), nrow(w)))

boot_idx <- function(n, block = 20L, reps = 2000L, seed = 20261201L) {   # as report_v9.R
  set.seed(seed); k <- ceiling(n / block)
  sapply(seq_len(reps), function(r) ((as.vector(outer(0:(block - 1L), sample.int(n, k, TRUE), "+")) - 1L) %% n + 1L)[seq_len(n)])
}
mods <- c("M1", "M3", "M4", "M4E", "M4G")
dm <- rbindlist(lapply(ms, function(m) {
  cols <- paste(m, mods, sep = "_")
  d <- w[, lapply(.SD, mean), by = .(date, year), .SDcols = cols]
  setnames(d, cols, mods)[, measure := m]
}))
setorder(dm, measure, date)
periods <- list(all = function(y) TRUE, pre2013 = function(y) y <= 2012, post2013 = function(y) y >= 2013)
cons <- list(G1_M4G_minus_M3 = c("M4G", "M3"), G2_M4G_minus_M4E = c("M4G", "M4E"))
out <- rbindlist(lapply(ms, function(m) rbindlist(lapply(names(periods), function(p) rbindlist(lapply(names(cons), function(k) {
  d <- dm[measure == m & periods[[p]](year)]; v <- d[[cons[[k]][1]]] - d[[cons[[k]][2]]]
  bm <- colMeans(matrix(v[boot_idx(length(v))], length(v)))
  data.table(measure = m, period = p, contrast = k, estimate = mean(v),
             lower = quantile(bm, .025, names = FALSE), upper = quantile(bm, .975, names = FALSE), dates = length(v))
}))))))
fwrite(out, "expansion/v9-lstm/gas/g2-contrasts.csv")
print(out[, .(measure, period, contrast, est = sprintf("%+.5f [%+.5f, %+.5f]%s", estimate, lower, upper, ifelse(lower > 0 | upper < 0, "*", "")))])

ld <- dm[measure == "log_density", .(date, year, gas_lstm = M4G - M3, new = M4E - M3, old = M4 - M3, fixed = M1 - M3)]
fwrite(ld, "expansion/v9-lstm/gas/daily-diff.csv")
fwrite(ld[, .(gas_lstm = mean(gas_lstm), new = mean(new), old = mean(old)), by = year], "expansion/v9-lstm/gas/yearly-gap.csv")
fz <- dm[measure == "fz99", .(date, year, gas_lstm = M4G - M3, new = M4E - M3)]
fwrite(fz, "expansion/v9-lstm/gas/daily-diff-fz99.csv")
