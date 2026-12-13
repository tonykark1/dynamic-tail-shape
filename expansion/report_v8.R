# Expansion v8 report (PROTOCOL-v8.md): tuned shape layers, by panel group, with Politis-White block-length sensitivity.
#   Rscript --vanilla expansion/report_v8.R
# Writes expansion/v8/{contrasts.csv, levels.csv, chosen.csv, validation-fixed.csv, validation-dynamic.csv, fails.csv, RESULTS.md}.
suppressPackageStartupMessages(library(data.table))
res <- "expansion/v8"; dir.create(res, recursive = TRUE, showWarnings = FALSE)
panels <- c(us = "long-v1", setNames(paste0("intl-v1/", c("uk", "de", "fr", "ch", "nl", "es", "it", "se", "jp", "au", "hk", "gr")),
              c("uk", "de", "fr", "ch", "nl", "es", "it", "se", "jp", "au", "hk", "gr")),
            setNames(paste0("v7-markets/", c("ca", "in", "kr", "br")), c("ca", "in", "kr", "br")), xa = "cross-asset-v1")
group <- c(us = "US", uk = "Europe", de = "Europe", fr = "Europe", ch = "Europe", nl = "Europe", es = "Europe", it = "Europe",
           se = "Europe", jp = "Asia-Pacific", au = "Asia-Pacific", hk = "Asia-Pacific", ca = "New (v7)", `in` = "New (v7)",
           kr = "New (v7)", br = "New (v7)", gr = "Greece", xa = "ETF and crypto")
mods <- c("M1_L", "M3_L", paste0(rep(c("M1S_", "M3S_"), each = 3), c("log", "f975", "f99")))
meas <- c("log_density", "csl", "fz975", "fz99", "hit99")

R <- list(); for (k in names(panels)) for (f in Sys.glob(file.path("expansion", panels[[k]], "stageD", "tune-*.rds"))) R[[length(R) + 1]] <- c(readRDS(f), market = k)
cat(length(R), "panel-years\n")
rows <- rbindlist(lapply(R, function(x) x$rows[, market := x$market]))[, date := as.character(date)]
rows[, grp := group[market]]
side <- function(el) rbindlist(lapply(R, function(x) { d <- as.data.table(x[[el]], keep.rownames = "target"); d[, `:=`(market = x$market, year = x$rows$year[1])] }), fill = TRUE)
fwrite(rbindlist(lapply(R, function(x) x$chosen[, market := x$market])), file.path(res, "chosen.csv"))
fwrite(side("VD"), file.path(res, "validation-dynamic.csv")); fwrite(side("fails"), file.path(res, "fails.csv"))
fwrite(rbindlist(lapply(R, function(x) data.table(x$VF)[, `:=`(market = x$market, year = x$rows$year[1])])), file.path(res, "validation-fixed.csv"))

boot_idx <- function(n, block = 20L, reps = 2000L, seed = 20261201L) {   # identical to report_v5.R
  set.seed(seed); k <- ceiling(n / block)
  sapply(seq_len(reps), function(r) ((as.vector(outer(0:(block - 1L), sample.int(n, k, TRUE), "+")) - 1L) %% n + 1L)[seq_len(n)])
}
pw_block <- function(x) {   # Politis-White (2004) automatic block length for the circular bootstrap, Patton et al. (2009) correction
  n <- length(x); x <- x - mean(x); kn <- max(5, ceiling(sqrt(log10(n)))); mmax <- ceiling(sqrt(n)) + kn
  rho <- acf(x, lag.max = mmax, plot = FALSE)$acf[-1]; cv <- 2 * sqrt(log10(n) / n)
  m <- which(vapply(seq_len(mmax - kn), function(j) all(abs(rho[j:(j + kn - 1)]) < cv), TRUE))[1]
  M <- if (is.na(m)) mmax else min(2 * max(m - 1, 1), mmax)
  ac <- acf(x, lag.max = M, plot = FALSE, type = "covariance")$acf[, 1, 1]; k <- -M:M
  lam <- function(t) ifelse(abs(t) <= .5, 1, ifelse(abs(t) <= 1, 2 * (1 - abs(t)), 0))
  g <- sum(lam(k / M) * ac[abs(k) + 1] * abs(k)); g0 <- sum(lam(k / M) * ac[abs(k) + 1])
  max(1L, min(as.integer(round((2 * g^2 / (4 / 3 * g0^2))^(1 / 3) * n^(1 / 3))), n %/% 4))
}
est <- function(x) {   # matched stock-days -> union-calendar date means
  lapply(setNames(meas, meas), function(m) { d <- dcast(x, date + market + symbol ~ model, value.var = m)
    d <- d[complete.cases(d[, ..mods])]; d <- d[is.finite(rowSums(d[, ..mods] * 1))]
    d[, c(list(n = .N), lapply(.SD, function(v) mean(as.numeric(v)))), by = date, .SDcols = mods][order(date)] })
}
ci <- function(W, IX, g, m, a, b) {
  v <- W[[m]][[a]] - W[[m]][[b]]; bm <- colMeans(matrix(v[IX], nrow(IX)))
  q <- quantile(bm, c(.025, .975, .00625, .99375), names = FALSE); L <- pw_block(v)
  qp <- quantile(colMeans(matrix(v[boot_idx(length(v), L)], length(v))), c(.025, .975), names = FALSE)
  data.table(group = g, measure = m, contrast = paste(a, "-", b), estimate = mean(v), lower = q[1], upper = q[2],
             lower_bonf = q[3], upper_bonf = q[4], pw_block = L, lower_pw = qp[1], upper_pw = qp[2], dates = length(v))
}
sets <- c(list(`All equities` = rows[grp != "ETF and crypto"]), split(rows, by = "grp"))
out <- list(); lev <- list()
for (g in names(sets)) {
  W <- est(sets[[g]]); IX <- boot_idx(nrow(W$fz99)); cat(g, nrow(W$fz99), "dates\n")
  lev[[g]] <- rbindlist(lapply(meas, function(m) data.table(group = g, measure = m, model = mods,
    level = vapply(mods, function(k) mean(W[[m]][[k]]), 0.), stock_days = sum(W[[m]]$n))))
  for (t in c("log", "f975", "f99")) for (m in meas[1:4]) out[[length(out) + 1]] <- rbindlist(list(
    ci(W, IX, g, m, paste0("M3S_", t), paste0("M1S_", t)), ci(W, IX, g, m, paste0("M1S_", t), "M1_L"),
    ci(W, IX, g, m, paste0("M3S_", t), "M1_L"), ci(W, IX, g, m, paste0("M3S_", t), "M3_L")))
  for (m in meas[1:4]) out[[length(out) + 1]] <- ci(W, IX, g, m, "M3_L", "M1_L")
}
C <- unique(rbindlist(out)); L <- rbindlist(lev)
fwrite(C, file.path(res, "contrasts.csv")); fwrite(L, file.path(res, "levels.csv"))

f5 <- function(x) sprintf("%+.5f", x)
fmt <- function(g, m, k) { r <- C[group == g & measure == m & contrast == k]
  if (!nrow(r)) "" else sprintf("%s [%s, %s]%s", f5(r$estimate), f5(r$lower), f5(r$upper), if (r$lower > 0 || r$upper < 0) "*" else "") }
lines <- c("# Expansion v8: tuned shape layers (generated by expansion/report_v8.R)", "",
  "**Retrospective, multiple looks: not a one-shot test.** Every panel-year was scored before (v2-v7). See PROTOCOL-v8.md.", "",
  sprintf("%d panel-years. Date-level means on matched stock-days over the union calendar; 95%% circular block bootstrap (20 sessions, 2,000 reps, seed 20261201); * = interval excludes 0. Politis-White intervals and Bonferroni 98.75%% are in `contrasts.csv`.", length(R)), "")
for (g in names(sets)) {
  lines <- c(lines, sprintf("## %s (%s stock-days)", g, format(L[group == g & measure == "fz99" & model == "M1_L"]$stock_days, big.mark = ",")), "",
    "| Target T | Contrast | Log score | 97.5% FZ0 | 99% FZ0 |", "|---|---|---:|---:|---:|")
  for (t in c("log", "f975", "f99")) for (k in c(sprintf("M3S_%s - M1S_%s", t, t), sprintf("M1S_%s - M1_L", t), sprintf("M3S_%s - M1_L", t)))
    lines <- c(lines, sprintf("| %s | %s | %s | %s | %s |", t, k, fmt(g, "log_density", k), fmt(g, "fz975", k), fmt(g, "fz99", k)))
  lines <- c(lines, sprintf("| ref | M3_L - M1_L | %s | %s | %s |", fmt(g, "log_density", "M3_L - M1_L"), fmt(g, "fz975", "M3_L - M1_L"), fmt(g, "fz99", "M3_L - M1_L")), "",
    sprintf("99%% breach rates: %s", paste(sprintf("%s %.2f%%", mods, 100 * L[group == g & measure == "hit99"]$level), collapse = ", ")), "")
}
ch <- fread(file.path(res, "chosen.csv"))
lines <- c(lines, "## Chosen settings (share of panel-years)", "",
  paste0("- ", ch[, .(n = .N), by = .(target, dyn)][, sprintf("%s: %s", target, paste(sprintf("%s %d", dyn, n), collapse = ", ")), by = target]$V1),
  paste0("- ", ch[, .N, by = .(target, O)][, sprintf("%s fixed objective: %s", target, paste(sprintf("%s %d", O, N), collapse = ", ")), by = target]$V1), "",
  "Full tables: `chosen.csv`, `validation-fixed.csv`, `validation-dynamic.csv`, `fails.csv`.")
writeLines(lines, file.path(res, "RESULTS.md")); cat("v8 report written\n")
