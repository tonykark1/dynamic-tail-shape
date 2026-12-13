# Expansion v3.1 report (expansion/PROTOCOL-v3.1.md): pooled joint scale-shape models J3P and J3PR.
suppressPackageStartupMessages(library(data.table))
out <- Sys.getenv("EXP_OUT", "expansion/long-v1"); res <- file.path(out, "v3", "pooled"); dir.create(res, recursive = TRUE, showWarnings = FALSE)
years <- 1995:2026
periods <- list(pre2013 = 1995:2012, all = 1995:2026, post2013 = 2013:2026)
mods_all <- c("M1", "M2", "M3", "M6", "J1", "J3", "J3P", "J3PR")
keep <- c("date", "symbol", "model", "log_density", "fz975", "fz99")

dm <- list(); pool <- list(); tele <- list()
for (y in years) {
  fb <- file.path(out, "stageB", sprintf("score-%d-gjr.rds", y)); fj <- file.path(out, "stageJ", sprintf("joint-%d.rds", y))
  fp <- file.path(out, "stageJP", sprintf("pooled-%d.rds", y))
  if (!all(file.exists(c(fb, fj, fp)))) next
  P <- readRDS(fp); pool[[length(pool) + 1L]] <- P$pool; tele[[length(tele) + 1L]] <- P$telemetry[, year := y]
  x <- rbind(readRDS(fb)$rows[, ..keep], readRDS(fj)$rows[, ..keep], P$rows[, ..keep])
  for (m in c("log_density", "fz975", "fz99")) {
    mods <- setdiff(mods_all, if (m == "log_density") "M6")
    w <- dcast(x[model %in% mods], date + symbol ~ model, value.var = m)
    w <- w[complete.cases(w[, ..mods])]
    w <- w[is.finite(rowSums(w[, ..mods]))]
    dm[[length(dm) + 1L]] <- w[, c(list(n = .N), lapply(.SD, mean)), by = date, .SDcols = mods][, `:=`(year = y, measure = m)]
  }
}
dm <- rbindlist(dm, fill = TRUE); pool <- rbindlist(pool); tele <- rbindlist(tele)

boot_idx <- function(n, block = 20L, reps = 2000L, seed = 20261201L) {   # identical to report_v3.R
  set.seed(seed); k <- ceiling(n / block)
  sapply(seq_len(reps), function(r) ((as.vector(outer(0:(block - 1L), sample.int(n, k, TRUE), "+")) - 1L) %% n + 1L)[seq_len(n)])
}
contrast <- function(d, w) {
  v <- as.matrix(d[order(date), names(w), with = FALSE]) %*% w
  ix <- boot_idx(length(v)); bm <- colMeans(matrix(v[ix], nrow(ix)))
  data.table(estimate = mean(v), lower = quantile(bm, .025, names = FALSE), upper = quantile(bm, .975, names = FALSE),
             dates = length(v), mean_stocks = mean(d$n))
}
W <- list(
  P1_J3P_minus_J1 = c(J3P = 1, J1 = -1),
  F_joint_filter = c(M3 = 1, M1 = -1, J3P = -1, J1 = 1),
  G_per_stock_fitting = c(J3P = 1, J3 = -1),   # (J3P - J1) - (J3 - J1)
  D_K1 = c(M3 = 1, M1 = -1, J3 = -1, J1 = 1),
  M3_minus_M1 = c(M3 = 1, M1 = -1), J3_minus_J1 = c(J3 = 1, J1 = -1),
  J3PR_minus_J1 = c(J3PR = 1, J1 = -1), J3PR_minus_J3P = c(J3PR = 1, J3P = -1), J3P_minus_M3 = c(J3P = 1, M3 = -1))
ct <- rbindlist(lapply(c("log_density", "fz975", "fz99"), function(m) rbindlist(lapply(names(periods), function(p) {
  d <- dm[measure == m & year %in% periods[[p]]]; if (!nrow(d)) return(NULL)
  rbindlist(lapply(names(W), function(k) contrast(d, W[[k]])[, `:=`(measure = m, period = p, contrast = k)])) }))))
setcolorder(ct, c("measure", "period", "contrast")); fwrite(ct, file.path(res, "contrasts-pooled.csv"))

mcs <- function(L, reps = 2000L) {   # identical to report_v3.R
  ix <- boot_idx(nrow(L), reps = reps); B <- apply(ix, 2, function(i) colMeans(L[i, , drop = FALSE]))
  alive <- colnames(L); p <- setNames(rep(NA_real_, ncol(L)), colnames(L)); run <- 0
  while (length(alive) > 1) {
    lb <- colMeans(L[, alive, drop = FALSE]); d <- lb - mean(lb)
    db <- B[alive, , drop = FALSE]; db <- sweep(db, 2, colMeans(db)); v <- apply(db, 1, var)
    t <- d / sqrt(v); tb <- apply(sweep(db, 1, d) / sqrt(v), 2, max)
    run <- max(run, mean(tb >= max(t))); worst <- alive[which.max(t)]; p[worst] <- run; alive <- setdiff(alive, worst)
  }
  p[alive] <- 1; p
}
mc <- rbindlist(lapply(c("log_density", "fz975", "fz99"), function(m) rbindlist(lapply(c("pre2013", "all"), function(p) {
  d <- dm[measure == m & year %in% periods[[p]]][order(date)]; if (!nrow(d)) return(NULL); mods <- setdiff(mods_all, if (m == "log_density") "M6")
  L <- as.matrix(d[, ..mods]); if (m == "log_density") L <- -L
  pv <- mcs(L); data.table(measure = m, period = p, model = names(pv), mcs_p = pv, mean_loss = colMeans(L)[names(pv)], in_mcs90 = pv >= .10) }))))
fwrite(mc, file.path(res, "mcs-pooled.csv"))
fwrite(pool, file.path(res, "pooled-ab-by-year.csv"))
fb <- tele[model == "J3PR", .(stock_origins = .N, fallback_J1 = sum(fallback_J1), not_ok = sum(!ok)), by = year]
fwrite(fb, file.path(res, "j3pr-fallbacks.csv"))

by <- dm[, lapply(.SD, mean), by = .(year, measure), .SDcols = c("M1", "M3", "J1", "J3", "J3P")]
png(file.path(res, "pooled-by-year.png"), width = 1000, height = 700, res = 160)
L <- by[measure == "log_density"][order(year)]; par(mar = c(4, 4.5, 2.5, 1))
yl <- range(c(L$M3 - L$M1, L$J3 - L$J1, L$J3P - L$J1, 0))
plot(L$year, L$M3 - L$M1, type = "b", pch = 16, col = "#1f5fa8", ylim = yl, xlim = c(1995, 2026), xlab = "Test year",
     ylab = "Mean log-score gain over fixed shape", main = "Dynamic shape: two-stage, joint per-stock, joint pooled")
lines(L$year, L$J3 - L$J1, type = "b", pch = 17, col = "#c2571a"); lines(L$year, L$J3P - L$J1, type = "b", pch = 15, col = "#2a8a5a")
abline(h = 0, lty = 3); abline(v = 2012.5, lty = 2, col = "grey40")
legend("topleft", c("M3 - M1 (two-stage, pooled)", "J3 - J1 (joint, per stock)", "J3P - J1 (joint, pooled)"),
       col = c("#1f5fa8", "#c2571a", "#2a8a5a"), pch = c(16, 17, 15), bty = "n", cex = .75)
invisible(dev.off())

g <- function(m, p, k) ct[measure == m & period == p & contrast == k]
f <- function(r) sprintf("%+.5f [%+.5f, %+.5f]", r$estimate, r$lower, r$upper)
above <- function(r) r$lower > 0
P1 <- g("log_density", "pre2013", "P1_J3P_minus_J1"); Fx <- g("log_density", "pre2013", "F_joint_filter")
verdict <- if (above(Fx) && !above(P1)) "mechanism stands" else if (above(P1) && !above(Fx)) "mainly over-fitting" else
  if (above(P1) && above(Fx)) "both" else "mixed"
row <- function(k, p) sprintf("| %s | %s | %s | %s |", k, f(g("log_density", p, k)), f(g("fz975", p, k)), f(g("fz99", p, k)))
mcs_line <- function(m, p) { r <- mc[measure == m & period == p][order(-mcs_p)]
  paste(r[, sprintf("%s (p=%.2f)%s", model, mcs_p, ifelse(in_mcs90, "", " x"))], collapse = ", ") }
writeLines(c("# Expansion v3.1 results: pooled joint scale-shape (generated by expansion/report_v3_pooled.R)", "",
  "Retrospective follow-up (all years were inspected through v3). Matched GJR stock-days over M1, M2, M3, M6, J1, J3, J3P, J3PR; date-level means; 95% circular block bootstrap (20 sessions). Log-score contrasts are gains; FZ0 contrasts are losses.", "",
  sprintf("**Verdict (pre-2013 log score, predeclared rule): %s.** P1 = J3P - J1: %s; F (joint-filter effect): %s; G (per-stock fitting): %s.",
          verdict, f(P1), f(Fx), f(g("log_density", "pre2013", "G_per_stock_fitting"))), "",
  sprintf("Pooled (A, B): median A %.3f, median B %.3f; zero fallback in %d of %d years. J3PR fell back to J1 for %d of %d stock-origins.",
          median(pool$A), median(pool$B), sum(pool$fallback != ""), nrow(pool), sum(fb$fallback_J1), sum(fb$stock_origins)), "",
  "## Pre-2013", "", "| Contrast | Log score | 97.5% FZ0 | 99% FZ0 |", "|---|---:|---:|---:|", vapply(names(W), row, "", p = "pre2013"), "",
  "## All years", "", "| Contrast | Log score | 97.5% FZ0 | 99% FZ0 |", "|---|---:|---:|---:|", vapply(names(W), row, "", p = "all"), "",
  "## Model Confidence Set (90%; x = eliminated)", "",
  sprintf("- 99%% FZ0, pre-2013: %s", mcs_line("fz99", "pre2013")), sprintf("- 99%% FZ0, all years: %s", mcs_line("fz99", "all")),
  sprintf("- 97.5%% FZ0, pre-2013: %s", mcs_line("fz975", "pre2013")),
  sprintf("- Log score, pre-2013: %s", mcs_line("log_density", "pre2013")), sprintf("- Log score, all years: %s", mcs_line("log_density", "all"))),
  file.path(res, "RESULTS-pooled.md"))
cat("v3.1 report written\n")
