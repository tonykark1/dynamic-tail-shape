# Expansion v3 predeclared sensitivity checks and figures (PROTOCOL-v3.md, "Interpretation rules").
# Run after report_v3.R:  Rscript --vanilla expansion/report_v3_sens.R
#   1. K1 excluding stock-origins whose J3 fit fell back to J1 (M1/M3 restricted to the same stock-origins)
#   2. K1 with 60-session bootstrap blocks
#   3. K1 by predeclared subperiod
# Figure: by-year M3-M1, J3-J1 and D (log score), plus J3-J1 in 99% FZ0.
suppressPackageStartupMessages(library(data.table))
out <- Sys.getenv("EXP_OUT", "expansion/long-v1"); res <- file.path(out, "v3"); dir.create(res, showWarnings = FALSE)
years <- 1995:2026
periods <- list(pre2013 = 1995:2012, all = 1995:2026, post2013 = 2013:2026, `1995-1999` = 1995:1999,
  `2000-2002` = 2000:2002, `2003-2007` = 2003:2007, `2008-2009` = 2008:2009, `2010-2019` = 2010:2019, `2020-2026` = 2020:2026)
mods <- c("M1", "M3", "J1", "J3")

dm <- list()
for (y in years) {
  fb <- file.path(out, "stageB", sprintf("score-%d-gjr.rds", y)); fj <- file.path(out, "stageJ", sprintf("joint-%d.rds", y))
  if (!file.exists(fb) || !file.exists(fj)) next
  J <- readRDS(fj)
  nested <- J$telemetry[model == "J3" & nested == TRUE, symbol]
  x <- rbind(readRDS(fb)$rows[model %in% mods, .(date, symbol, model, log_density, fz99)],
             J$rows[model %in% mods, .(date, symbol, model, log_density, fz99)])
  for (m in c("log_density", "fz99")) {
    w <- dcast(x, date + symbol ~ model, value.var = m)
    w <- w[complete.cases(w[, ..mods])][is.finite(rowSums(w[, ..mods]))]
    for (sub in c("primary", "J3_not_nested")) {
      ww <- if (sub == "primary") w else w[!symbol %in% nested]
      if (!nrow(ww)) next
      dm[[length(dm) + 1L]] <- ww[, c(list(n = .N), lapply(.SD, mean)), by = date, .SDcols = mods][
        , `:=`(year = y, measure = m, sample = sub)]
    }
  }
}
dm <- rbindlist(dm)

boot_idx <- function(n, block, reps = 2000L, seed = 20261201L) {   # identical to report_v3.R
  set.seed(seed); k <- ceiling(n / block)
  sapply(seq_len(reps), function(r) ((as.vector(outer(0:(block - 1L), sample.int(n, k, TRUE), "+")) - 1L) %% n + 1L)[seq_len(n)])
}
est <- function(d, w, block) {
  v <- as.matrix(d[order(date), names(w), with = FALSE]) %*% w
  ix <- boot_idx(length(v), block); bm <- colMeans(matrix(v[ix], nrow(ix)))
  data.table(estimate = mean(v), lower = quantile(bm, .025, names = FALSE), upper = quantile(bm, .975, names = FALSE),
             dates = length(v), mean_stocks = mean(d$n))
}
W <- list(K1_attenuation = c(M3 = 1, M1 = -1, J3 = -1, J1 = 1), M3_minus_M1 = c(M3 = 1, M1 = -1), J3_minus_J1 = c(J3 = 1, J1 = -1))
runs <- rbind(data.table(check = "primary_20", sample = "primary", block = 20L, period = names(periods)),
              data.table(check = "J3_not_nested", sample = "J3_not_nested", block = 20L, period = "pre2013"),
              data.table(check = "block_60", sample = "primary", block = 60L, period = "pre2013"))
sens <- rbindlist(lapply(seq_len(nrow(runs)), function(i) { r <- runs[i]
  rbindlist(lapply(c("log_density", "fz99"), function(m) {
    d <- dm[measure == m & sample == r$sample & year %in% periods[[r$period]]]
    if (!nrow(d)) return(NULL)
    rbindlist(lapply(names(W), function(k) est(d, W[[k]], r$block)[, `:=`(check = r$check, period = r$period, measure = m, contrast = k)]))
  })) }))
setcolorder(sens, c("check", "period", "measure", "contrast"))
fwrite(sens, file.path(res, "k1-sensitivity.csv"))
share <- sens[check %in% c("primary_20", "J3_not_nested") & period == "pre2013" & measure == "log_density",
              .(share_absorbed = estimate[contrast == "K1_attenuation"] / estimate[contrast == "M3_minus_M1"]), by = check]
fwrite(share, file.path(res, "k1-share-absorbed.csv"))

# By-year figure (point estimates only; intervals are in contrasts.csv / k1-sensitivity.csv)
by <- dm[sample == "primary", lapply(.SD, mean), by = .(year, measure), .SDcols = mods]
by[, `:=`(gas_two_stage = M3 - M1, gas_joint = J3 - J1)][, D := gas_two_stage - gas_joint]
fwrite(by, file.path(res, "by-year-shape-gain.csv"))
png(file.path(res, "k1-by-year.png"), width = 1600, height = 700, res = 160)
par(mfrow = c(1, 2), mar = c(4, 4.5, 2.5, 1))
L <- by[measure == "log_density"][order(year)]
yl <- range(c(L$gas_two_stage, L$gas_joint, L$D, 0))
plot(L$year, L$gas_two_stage, type = "b", pch = 16, col = "#1f5fa8", ylim = yl, xlim = c(1995, 2026), xlab = "Test year",
     ylab = "Mean log-score gain (higher = GAS better)", main = "Dynamic-shape gain: two-stage vs joint")
lines(L$year, L$gas_joint, type = "b", pch = 17, col = "#c2571a"); lines(L$year, L$D, type = "h", lwd = 3, col = "grey55")
abline(h = 0, lty = 3); abline(v = 2012.5, lty = 2, col = "grey40")
legend("topleft", c("M3 - M1 (two-stage)", "J3 - J1 (joint)", "D = difference"), col = c("#1f5fa8", "#c2571a", "grey55"),
       pch = c(16, 17, NA), lty = c(1, 1, 1), lwd = c(1, 1, 3), bty = "n", cex = .8)
F <- by[measure == "fz99"][order(year)]
yl <- range(c(F$gas_two_stage, F$gas_joint, 0))
plot(F$year, F$gas_two_stage, type = "b", pch = 16, col = "#1f5fa8", ylim = yl, xlim = c(1995, 2026), xlab = "Test year",
     ylab = "Mean 99% FZ0 difference (lower = GAS better)", main = "99% VaR/ES loss: GAS minus fixed")
lines(F$year, F$gas_joint, type = "b", pch = 17, col = "#c2571a"); abline(h = 0, lty = 3); abline(v = 2012.5, lty = 2, col = "grey40")
legend("topleft", c("M3 - M1 (two-stage)", "J3 - J1 (joint)"), col = c("#1f5fa8", "#c2571a"), pch = c(16, 17), bty = "n", cex = .8)
invisible(dev.off())
cat("v3 sensitivity written:", nrow(sens), "rows\n")
