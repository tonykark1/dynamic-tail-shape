# Expansion v3 stage M: matched contrasts (K1/K2), Model Confidence Set, LSTM and portfolio summaries.
suppressPackageStartupMessages(library(data.table))
out <- Sys.getenv("EXP_OUT", "expansion/long-v1"); res <- file.path(out, "v3"); dir.create(res, showWarnings = FALSE)
years <- 1995:2026
periods <- list(all = 1995:2026, pre2013 = 1995:2012, post2013 = 2013:2026, `1995-1999` = 1995:1999,
  `2000-2002` = 2000:2002, `2003-2007` = 2003:2007, `2008-2009` = 2008:2009, `2010-2019` = 2010:2019, `2020-2026` = 2020:2026)
core <- c("M0", "M1", "M2", "M3", "M6", "J1", "J3", "J4", "J5")
sets <- list(core = core, with_lstm = c(core, "M4"))
keep <- c("date", "symbol", "year", "model", "log_density", "fz975", "fz99")

# Date-level mean of each measure over stock-days where every model in the set is finite (matched by construction).
date_means <- list()
for (y in years) {
  fb <- file.path(out, "stageB", sprintf("score-%d-gjr.rds", y)); fj <- file.path(out, "stageJ", sprintf("joint-%d.rds", y))
  if (!file.exists(fb) || !file.exists(fj)) next
  x <- rbind(readRDS(fb)$rows[, ..keep], readRDS(fj)$rows[, ..keep])
  fl <- file.path(out, "stageL", sprintf("lstm-%d.rds", y))
  if (file.exists(fl)) x <- rbind(x, readRDS(fl)$rows[, ..keep])
  for (s in names(sets)) for (m in c("log_density", "fz975", "fz99")) {
    mods <- setdiff(sets[[s]], if (m == "log_density") "M6")
    if (!all(mods %in% x$model)) next
    w <- dcast(x[model %in% mods], date + symbol ~ model, value.var = m)
    w <- w[complete.cases(w[, ..mods])]
    w <- w[is.finite(rowSums(w[, ..mods]))]
    date_means[[length(date_means) + 1L]] <- w[, c(list(n = .N), lapply(.SD, mean)), by = date, .SDcols = mods][
      , `:=`(year = y, set = s, measure = m)]
  }
  cat("loaded", y, "\n"); flush.console()
}
dm <- rbindlist(date_means, fill = TRUE)
fwrite(dm, file.path(res, "date-level-means.csv"))

boot_idx <- function(n, block = 20L, reps = 2000L, seed = 20261201L) {
  set.seed(seed); k <- ceiling(n / block)
  sapply(seq_len(reps), function(r) ((as.vector(outer(0:(block - 1L), sample.int(n, k, TRUE), "+")) - 1L) %% n + 1L)[seq_len(n)])
}
contrast <- function(d, w) {   # w: named weights over models; returns estimate and 95% block-bootstrap CI
  v <- as.matrix(d[order(date), names(w), with = FALSE]) %*% w
  ix <- boot_idx(length(v)); bm <- colMeans(matrix(v[ix], nrow(ix)))
  data.table(estimate = mean(v), lower = quantile(bm, .025, names = FALSE), upper = quantile(bm, .975, names = FALSE),
             dates = length(v), mean_stocks = mean(d$n))
}
C <- function(...) { a <- c(...); a }
contrasts <- list(
  K1_attenuation = C(M3 = 1, M1 = -1, J3 = -1, J1 = 1),
  J3_minus_J1 = C(J3 = 1, J1 = -1), M3_minus_M1 = C(M3 = 1, M1 = -1),
  J4_minus_J1 = C(J4 = 1, J1 = -1), J5_minus_J4 = C(J5 = 1, J4 = -1),
  skew_change_in_shape_gain = C(J5 = 1, J4 = -1, J3 = -1, J1 = 1),
  J1_minus_M1 = C(J1 = 1, M1 = -1), J3_minus_M3 = C(J3 = 1, M3 = -1), J5_minus_M1 = C(J5 = 1, M1 = -1),
  M2_minus_M1 = C(M2 = 1, M1 = -1), M6_minus_M1 = C(M6 = 1, M1 = -1), M0_minus_M1 = C(M0 = 1, M1 = -1),
  M4_minus_M1 = C(M4 = 1, M1 = -1), M4_minus_M3 = C(M4 = 1, M3 = -1))
ct <- rbindlist(lapply(names(sets), function(s) rbindlist(lapply(c("log_density", "fz975", "fz99"), function(m)
  rbindlist(lapply(names(periods), function(p) { d <- dm[set == s & measure == m & year %in% periods[[p]]]
    rbindlist(lapply(names(contrasts), function(k) { w <- contrasts[[k]]
      if (!nrow(d) || !all(names(w) %in% names(d)) || anyNA(d[, names(w), with = FALSE])) return(NULL)
      if (s == "core" && "M4" %in% names(w)) return(NULL)
      if (s == "with_lstm" && !"M4" %in% names(w)) return(NULL)
      contrast(d, w)[, `:=`(set = s, measure = m, period = p, contrast = k)] })) }))))))
setcolorder(ct, c("set", "measure", "period", "contrast"))
fwrite(ct, file.path(res, "contrasts.csv"))

mcs <- function(L, reps = 2000L) {   # Hansen, Lunde and Nason (2011), T_max statistic, circular block bootstrap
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
mc <- rbindlist(lapply(names(sets), function(s) rbindlist(lapply(c("log_density", "fz975", "fz99"), function(m)
  rbindlist(lapply(c("all", "pre2013", "post2013"), function(p) {
    d <- dm[set == s & measure == m & year %in% periods[[p]]][order(date)]
    mods <- setdiff(sets[[s]], if (m == "log_density") "M6"); if (!nrow(d) || !all(mods %in% names(d))) return(NULL)
    L <- as.matrix(d[, ..mods]); if (m == "log_density") L <- -L   # loss = negative log score
    pv <- mcs(L); mean_loss <- colMeans(L)
    data.table(set = s, measure = m, period = p, model = names(pv), mcs_p = pv, mean_loss = mean_loss[names(pv)],
               in_mcs90 = pv >= .10, in_mcs75 = pv >= .25) }))))))
fwrite(mc, file.path(res, "mcs.csv"))

# Joint-fit telemetry
tele <- rbindlist(lapply(years, function(y) { f <- file.path(out, "stageJ", sprintf("joint-%d.rds", y))
  if (file.exists(f)) readRDS(f)$telemetry[, year := y] }), fill = TRUE)
ts <- tele[!is.na(model), .(fits = .N, ok = sum(ok), nested_fallback = sum(nested), median_phi = median(phi),
  median_kappa = median(kappa), median_kstar = median(kstar), median_A = median(A), share_A_gt_0.01 = mean(A > .01),
  median_B = median(B), median_xi = median(xi), share_xi_neg = mean(xi < 0)), by = model]
fwrite(ts, file.path(res, "joint-telemetry-summary.csv"))
fails <- tele[is.na(model) | !ok]; fwrite(fails, file.path(res, "joint-failures.csv"))

# LSTM epochs
le <- rbindlist(lapply(years, function(y) { f <- file.path(out, "stageL", sprintf("lstm-%d.rds", y))
  if (file.exists(f)) { x <- readRDS(f); data.table(year = y, best_epoch = x$best_epoch, epochs = length(x$history),
    final_val_nll = min(x$history), stocks = length(x$symbols)) } }))
if (nrow(le)) fwrite(le, file.path(res, "lstm-epochs.csv"))

# Portfolio layer
pf <- rbindlist(lapply(years, function(y) { f <- file.path(out, "stageP", sprintf("portfolio-%d.rds", y))
  if (file.exists(f)) readRDS(f)$forecasts }))
pc <- rbindlist(lapply(years, function(y) { f <- file.path(out, "stageP", sprintf("portfolio-%d.rds", y))
  if (file.exists(f)) readRDS(f)$chunks[, year := y] }))
if (nrow(pf)) {
  pf[, pass := VaR_SE <= .02 & ES_SE <= .03]
  gates <- pf[, .(records = .N, gate_fail = sum(!pass), breaches = sum(hit), dates = uniqueN(date)), by = .(alpha, model, bank)]
  ref <- pc[model == "M1", .(date, bank, alpha, chunk, ref = FZ0)]
  pd <- merge(pc[model != "M1"], ref, by = c("date", "bank", "alpha", "chunk"))[
    , .(diff_chunk_se = sd(FZ0 - ref) / sqrt(.N)), by = .(date, bank, alpha, model, year)]
  base <- pf[model == "M1", .(date, bank, alpha, base = FZ0)]
  pdd <- merge(merge(pf[model != "M1"], base, by = c("date", "bank", "alpha")), pd, by = c("date", "bank", "alpha", "model", "year"))
  psum <- rbindlist(lapply(c("all", "pre2013", "post2013"), function(p) pdd[year %in% periods[[p]],
    .(dates = .N, mean_diff = mean(FZ0 - base), mc_se = sqrt(sum(diff_chunk_se^2)) / .N), by = .(alpha, bank, model)][, period := p]))
  psum[, mc_gate_pass := mc_se <= .005]
  fwrite(gates, file.path(res, "portfolio-gates.csv")); fwrite(psum, file.path(res, "portfolio-summary.csv"))
}

# RESULTS-v3.md
g <- function(s, m, p, k) ct[set == s & measure == m & period == p & contrast == k]
f <- function(r) if (!nrow(r)) "n/a" else sprintf("%+.5f [%+.5f, %+.5f]", r$estimate, r$lower, r$upper)
k1 <- g("core", "log_density", "pre2013", "K1_attenuation")
verdict <- if (!nrow(k1)) "not evaluable" else if (k1$lower > 0) "supported" else if (k1$upper < 0) "contradicted" else "inconclusive"
rowf <- function(k, p) sprintf("| %s | %s | %s | %s |", k, f(g("core", "log_density", p, k)), f(g("core", "fz975", p, k)), f(g("core", "fz99", p, k)))
mcs_line <- function(m, p) { r <- mc[set == "core" & measure == m & period == p]
  if (!nrow(r)) return("n/a"); paste(r[order(-mcs_p)][, sprintf("%s (p=%.2f)%s", model, mcs_p, ifelse(in_mcs90, "", " x"))], collapse = ", ") }
lines <- c("# Expansion v3 results (generated by expansion/report_v3.R)", "",
  "Matched GJR stock-days; date-level cross-sectional means; 95% circular block bootstrap (20 sessions). Log-score contrasts are gains (higher better); FZ0 contrasts are losses (lower better).", "",
  "## Primary hypothesis K1 (pre-2013): joint estimation attenuates the dynamic-shape log-score gain", "",
  sprintf("- D = (M3-M1) - (J3-J1), log score: %s -> **%s**", f(k1), verdict), "",
  "## Contrasts, pre-2013 (never inspected)", "", "| Contrast | Log score | 97.5% FZ0 | 99% FZ0 |", "|---|---:|---:|---:|",
  vapply(names(contrasts)[!grepl("M4", names(contrasts))], rowf, "", p = "pre2013"), "",
  "## Contrasts, all years", "", "| Contrast | Log score | 97.5% FZ0 | 99% FZ0 |", "|---|---:|---:|---:|",
  vapply(names(contrasts)[!grepl("M4", names(contrasts))], rowf, "", p = "all"), "",
  "## Model Confidence Set (90%; x = eliminated), core set", "",
  sprintf("- 99%% FZ0, pre-2013: %s", mcs_line("fz99", "pre2013")), sprintf("- 99%% FZ0, all years: %s", mcs_line("fz99", "all")),
  sprintf("- 97.5%% FZ0, pre-2013: %s", mcs_line("fz975", "pre2013")), sprintf("- 97.5%% FZ0, all years: %s", mcs_line("fz975", "all")),
  sprintf("- Log score, pre-2013: %s", mcs_line("log_density", "pre2013")), sprintf("- Log score, all years: %s", mcs_line("log_density", "all")), "",
  "## LSTM (M4) versus fixed and GAS, all years (matched set including M4)", "",
  sprintf("- M4-M1: log %s; 99%% FZ0 %s", f(g("with_lstm", "log_density", "all", "M4_minus_M1")), f(g("with_lstm", "fz99", "all", "M4_minus_M1"))),
  sprintf("- M4-M3: log %s; 99%% FZ0 %s", f(g("with_lstm", "log_density", "all", "M4_minus_M3")), f(g("with_lstm", "fz99", "all", "M4_minus_M3"))), "",
  "Joint-fit telemetry: v3/joint-telemetry-summary.csv; failures: v3/joint-failures.csv. Portfolio: v3/portfolio-summary.csv and v3/portfolio-gates.csv (Monte Carlo SE reported separately from date sampling).")
writeLines(lines, file.path(res, "RESULTS-v3.md"))
cat("v3 report written\n")
