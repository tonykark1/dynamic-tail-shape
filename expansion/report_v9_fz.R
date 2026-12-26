# v9-5 estimands F1 (M4F - M4G) and F2 (M4F - M3), on the years M4F has completed.
# Run from repo root after report_v9.R with V9_ROOT=expansion/v9-lstm/gas-fz:  Rscript --vanilla expansion/report_v9_fz.R
suppressPackageStartupMessages(library(data.table))
ms <- c("log_density", "fz975", "fz99")
f <- fread("expansion/v9-lstm/gas-fz/scores/matched.csv.gz")
g <- fread("expansion/v9-lstm/gas/scores/matched.csv.gz")
f <- f[, c("date", "symbol", "year", paste0(ms, "_M3"), paste0(ms, "_M4E")), with = FALSE]
setnames(f, paste0(ms, "_M4E"), paste0(ms, "_M4F"))
g <- g[, c("date", "symbol", "year", paste0(ms, "_M4E")), with = FALSE]
setnames(g, paste0(ms, "_M4E"), paste0(ms, "_M4G"))
w <- merge(f, g, by = c("date", "symbol", "year"))
cat(sprintf("years %s; rows: fz %d, joined %d\n", paste(sort(unique(w$year)), collapse = ","), nrow(f), nrow(w)))

boot_idx <- function(n, block = 20L, reps = 2000L, seed = 20261201L) {   # as report_v9.R
  set.seed(seed); k <- ceiling(n / block)
  sapply(seq_len(reps), function(r) ((as.vector(outer(0:(block - 1L), sample.int(n, k, TRUE), "+")) - 1L) %% n + 1L)[seq_len(n)])
}
mods <- c("M3", "M4G", "M4F")
dm <- rbindlist(lapply(ms, function(m) {
  cols <- paste(m, mods, sep = "_")
  d <- w[, lapply(.SD, mean), by = .(date, year), .SDcols = cols]
  setnames(d, cols, mods)[, measure := m]
}))
setorder(dm, measure, date)
cons <- list(F1_M4F_minus_M4G = c("M4F", "M4G"), F2_M4F_minus_M3 = c("M4F", "M3"), G1_M4G_minus_M3 = c("M4G", "M3"))
out <- rbindlist(lapply(ms, function(m) rbindlist(lapply(names(cons), function(k) {
  d <- dm[measure == m]; v <- d[[cons[[k]][1]]] - d[[cons[[k]][2]]]
  bm <- colMeans(matrix(v[boot_idx(length(v))], length(v)))
  data.table(measure = m, contrast = k, estimate = mean(v),
             lower = quantile(bm, .025, names = FALSE), upper = quantile(bm, .975, names = FALSE), dates = length(v))
}))))
fwrite(out, "expansion/v9-lstm/gas-fz/fz-contrasts.csv")
print(out[, .(measure, contrast, est = sprintf("%+.5f [%+.5f, %+.5f]%s", estimate, lower, upper, ifelse(lower > 0 | upper < 0, "*", "")))])
yr <- dm[measure == "fz99", .(F1 = mean(M4F - M4G), G1 = mean(M4G - M3)), by = year]
fwrite(yr, "expansion/v9-lstm/gas-fz/yearly-fz99.csv"); print(yr)
