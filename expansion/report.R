# Expansion v2 stage C: aggregate stage-B scores, bootstrap, and write tables, a figure and RESULTS.md.
suppressPackageStartupMessages(library(data.table))
out <- Sys.getenv("EXP_OUT", "expansion/long-v1")
files <- list.files(file.path(out, "stageB"), pattern = "^score-.*[.]rds$", full.names = TRUE)
stopifnot(length(files) > 0)
cohort10 <- c("AAPL", "MSFT", "JPM", "XOM", "WMT", "JNJ", "AMAT", "HD", "KO", "ABBV")
measures <- c(log_score = "log_density", fz975 = "fz975", fz99 = "fz99")

daily <- list(); stock <- list(); breach <- list(); gas <- list()
for (f in files) {
  b <- readRDS(f); x <- b$rows
  big <- b$symbols[b$bigmove]
  ref <- x[model == "M1", .(date, symbol, r_ld = log_density, r_975 = fz975, r_99 = fz99)]
  x <- merge(x, ref, by = c("date", "symbol"))
  x[, `:=`(d_log_score = log_density - r_ld, d_fz975 = fz975 - r_975, d_fz99 = fz99 - r_99)]
  for (subset in c("all", "cohort10", "no_bigmove")) {
    y <- switch(subset, all = x, cohort10 = x[symbol %in% cohort10], no_bigmove = x[!symbol %in% big])
    if (!nrow(y)) next
    daily[[length(daily) + 1L]] <- y[model != "M1", .(
      n = .N, log_score = mean(d_log_score, na.rm = TRUE), fz975 = mean(d_fz975, na.rm = TRUE),
      fz99 = mean(d_fz99, na.rm = TRUE)), by = .(filter, year, date, model)][, subset := subset]
  }
  stock[[length(stock) + 1L]] <- x[model != "M1", .(days = .N, log_score = sum(d_log_score), fz975 = sum(d_fz975, na.rm = TRUE),
    fz99 = sum(d_fz99, na.rm = TRUE)), by = .(filter, year, symbol, model)]
  breach[[length(breach) + 1L]] <- x[, .(obs = .N, hits975 = sum(hit975, na.rm = TRUE), hits99 = sum(hit99, na.rm = TRUE)),
    by = .(filter, year, model)]
  gas[[length(gas) + 1L]] <- data.table(filter = b$rows$filter[1], year = b$rows$year[1], A = b$ab[1], B = b$ab[2],
    stocks = length(b$symbols), seconds = b$seconds)
}
daily <- rbindlist(daily); stock <- rbindlist(stock); breach <- rbindlist(breach); gas <- rbindlist(gas)
fwrite(gas[order(filter, year)], file.path(out, "gas-coefficients-by-origin.csv"))

periods <- list(all = 1995:2026, pre2013 = 1995:2012, post2013 = 2013:2026,
  `1995-1999` = 1995:1999, `2000-2002` = 2000:2002, `2003-2007` = 2003:2007, `2008-2009` = 2008:2009,
  `2010-2019` = 2010:2019, `2020-2026` = 2020:2026)
boot <- function(v, block, reps = 2000L, seed = 20261201L) {
  v <- v[is.finite(v)]; n <- length(v); if (n < 2 * block) return(c(NA_real_, NA_real_))
  set.seed(seed); k <- ceiling(n / block)
  starts <- matrix(sample.int(n, k * reps, replace = TRUE), k)
  idx <- (as.vector(sapply(seq_len(reps), function(r) outer(0:(block - 1L), starts[, r], "+"))) - 1L) %% n + 1L
  m <- colMeans(matrix(v[idx], k * block)[seq_len(n), , drop = FALSE])
  quantile(m, c(.025, .975), names = FALSE)
}
summ <- function(dt, block, period_list) rbindlist(lapply(names(period_list), function(p) {
  s <- dt[year %in% period_list[[p]]]
  rbindlist(lapply(names(measures), function(m) s[, {
    v <- get(m)[order(date)]; ci <- boot(v, block)
    .(estimate = mean(v, na.rm = TRUE), lower = ci[1], upper = ci[2], dates = sum(is.finite(v)), mean_stocks = mean(n))
  }, by = .(subset, filter, model)][, `:=`(measure = m, period = p)]))
}))
primary <- summ(daily, 20L, periods)
primary[, block := 20L]
sens60 <- summ(daily[subset == "all"], 60L, periods[c("all", "pre2013", "post2013")])[, block := 60L]
summary <- rbind(primary, sens60)
setcolorder(summary, c("subset", "filter", "model", "measure", "period", "block"))
fwrite(summary[order(subset, filter, model, measure, period, block)], file.path(out, "summary.csv"))
by_year <- summ(daily[subset == "all"], 20L, setNames(as.list(1995:2026), 1995:2026))
fwrite(by_year[order(filter, model, measure, period)], file.path(out, "by-year.csv"))

br <- rbindlist(lapply(names(periods), function(p) breach[year %in% periods[[p]],
  .(obs = sum(obs), rate975 = sum(hits975) / sum(obs), rate99 = sum(hits99) / sum(obs)), by = .(filter, model)][, period := p]))
fwrite(br[order(filter, model, period)], file.path(out, "breach-rates.csv"))
st <- stock[, .(days = sum(days), log_score = sum(log_score) / sum(days), fz975 = sum(fz975) / sum(days),
  fz99 = sum(fz99) / sum(days), first_year = min(year), last_year = max(year)), by = .(filter, symbol, model)]
fwrite(st[order(filter, model, symbol)], file.path(out, "by-stock.csv"))

# Figure: GAS minus fixed by test year under GJR.
png(file.path(out, "gas-minus-fixed-by-year.png"), width = 1600, height = 900, res = 150)
par(mfrow = c(1, 2), mar = c(4, 4.5, 3, 1))
for (m in c("log_score", "fz99")) {
  s <- by_year[filter == "gjr" & model == "M3" & measure == m & subset == "all"][order(as.integer(period))]
  yr <- as.integer(s$period); rng <- range(c(s$lower, s$upper, 0), na.rm = TRUE)
  plot(yr, s$estimate, ylim = rng, pch = 19, col = ifelse(yr < 2013, "#1b6f6a", "#8a8a8a"),
       xlab = "Test year", ylab = if (m == "log_score") "GAS - fixed log score (higher better)" else "GAS - fixed 99% FZ0 (lower better)",
       main = if (m == "log_score") "Density" else "99% VaR/ES")
  segments(yr, s$lower, yr, s$upper, col = ifelse(yr < 2013, "#1b6f6a", "#8a8a8a")); abline(h = 0, lty = 2)
  abline(v = 2012.5, col = "grey70")
}
dev.off()

# RESULTS.md
cell <- function(p, m, f = "gjr", mod = "M3", sub = "all") summary[subset == sub & filter == f & model == mod & measure == m & period == p & block == 20L]
fmt <- function(r) if (!nrow(r) || !is.finite(r$estimate)) "n/a" else sprintf("%+.5f [%+.5f, %+.5f]", r$estimate, r$lower, r$upper)
h1 <- cell("pre2013", "log_score"); h2 <- cell("pre2013", "fz99")
verdict <- function(r) if (!nrow(r) || is.na(r$lower)) "not evaluable" else if (r$lower > 0) "supported" else if (r$upper < 0) "contradicted" else "inconclusive"
tele <- if (file.exists(file.path(out, "origin-telemetry.csv"))) fread(file.path(out, "origin-telemetry.csv")) else NULL
lines <- c("# Expansion v2 results (generated by expansion/report.R)", "",
  sprintf("Stage-B files: %d. Universe symbols with scored origins: %d. Stock-origins eligible: %s; with admissible GJR fit: %s.",
    length(files), uniqueN(stock$symbol), if (is.null(tele)) "n/a" else sum(tele$eligible), if (is.null(tele)) "n/a" else sum(tele$gjr_ok)), "",
  "## Predeclared hypotheses (GJR, GAS minus fixed, test years 1995-2012, see PROTOCOL.md for the smoke test and subsequent screen)", "",
  sprintf("- H1 log score > 0: %s -> **%s**", fmt(h1), verdict(h1)),
  sprintf("- H2 99%% FZ0 > 0 (GAS worse): %s -> **%s**", fmt(h2), verdict(h2)), "",
  "## GAS minus fixed by period (GJR, 20-session blocks)", "",
  "| Period | Log score | 97.5% FZ0 | 99% FZ0 | Mean stocks per date |", "|---|---:|---:|---:|---:|",
  vapply(names(periods), function(p) sprintf("| %s | %s | %s | %s | %.0f |", p, fmt(cell(p, "log_score")), fmt(cell(p, "fz975")),
    fmt(cell(p, "fz99")), { r <- cell(p, "fz99"); if (nrow(r)) r$mean_stocks else NA_real_ }), ""), "",
  "## Other models versus fixed, all years (GJR)", "",
  "| Model | Log score | 97.5% FZ0 | 99% FZ0 |", "|---|---:|---:|---:|",
  vapply(c("M0", "M2", "M3", "M6"), function(m) sprintf("| %s | %s | %s | %s |", m, fmt(cell("all", "log_score", mod = m)),
    fmt(cell("all", "fz975", mod = m)), fmt(cell("all", "fz99", mod = m))), ""), "",
  "Lower FZ0 is better. Intervals are 95% circular block bootstrap over dates. Other cuts are in summary.csv, by-year.csv,",
  "breach-rates.csv and by-stock.csv. The universe is current large-cap constituents, so survivorship bias applies.")
writeLines(lines, file.path(out, "RESULTS.md"))
cat("report written:", nrow(summary), "summary rows\n")
