# Part 3 EVT benchmark report (expansion/PROTOCOL-evt.md). Retrospective. Matches stage F (EVT) rows to stage E (FHS) and v8 stage D rows.
#   Rscript --vanilla expansion/report_evt.R
# Writes expansion/evt/{contrasts.csv, levels.csv, meta-summary.csv, RESULTS-evt.md}. Aggregates only.
suppressPackageStartupMessages(library(data.table))
res <- "expansion/evt"; dir.create(res, recursive = TRUE, showWarnings = FALSE)
panels <- c(us = "long-v1", setNames(paste0("intl-v1/", c("uk", "de", "fr", "ch", "nl", "es", "it", "se", "jp", "au", "hk", "gr")),
  c("uk", "de", "fr", "ch", "nl", "es", "it", "se", "jp", "au", "hk", "gr")),
  setNames(paste0("v7-markets/", c("ca", "in", "kr", "br")), c("ca", "in", "kr", "br")), xa = "cross-asset-v1")
region <- c(us = "US", uk = "Europe", de = "Europe", fr = "Europe", ch = "Europe", nl = "Europe", es = "Europe", it = "Europe", se = "Europe",
  jp = "Asia-Pacific", au = "Asia-Pacific", hk = "Asia-Pacific", ca = "New (v7)", `in` = "New (v7)", kr = "New (v7)", br = "New (v7)",
  gr = "Greece", xa = "ETF and crypto")
part2 <- c("us", "uk", "de", "fr", "ch", "nl", "es", "it", "se", "jp", "au", "hk", "gr", "ca", "in")
vm <- c("M1_L", "M3_L", "M1S_f99", "M3S_f99", "M1S_f975", "M3S_f975"); pm <- c("FHS", "M6", "EVT1", "EVTP"); mods <- c(vm, pm)

E <- list(); D <- list(); FT <- list()
for (k in names(panels)) for (f in Sys.glob(file.path("expansion", panels[[k]], "stageF", "evt-*.rds"))) {
  g <- sub("evt-", "tune-", sub("stageF", "stageD", f)); h <- sub("evt-", "pzc-", sub("stageF", "stageE", f))
  bb <- sub("evt-(\\d+)", "score-\\1-gjr", sub("stageF", "stageB", f))
  if (!file.exists(g) || !file.exists(h) || !file.exists(bb)) next
  x <- readRDS(f); y <- readRDS(g); z <- readRDS(h); w <- readRDS(bb)$rows
  E[[length(E) + 1]] <- rbind(x$rows[, .(date = as.character(date), symbol, model, fz975, fz99, hit975, hit99, market = k)],
    z$rows[model == "FHS", .(date = as.character(date), symbol, model, fz975, fz99, hit975, hit99, market = k)],
    w[model == "M6", .(date = as.character(date), symbol, model, fz975, fz99, hit975, hit99, market = k)])
  D[[length(D) + 1]] <- y$rows[model %in% vm, .(date = as.character(date), symbol, model, fz975, fz99, hit975 = NA, hit99, market = k)]
  FT[[length(FT) + 1]] <- x$meta[, market := k]
}
rows <- rbind(rbindlist(D), rbindlist(E)); meta <- rbindlist(FT, fill = TRUE)
cat(uniqueN(rows$market), "panels\n")
fwrite(meta[, .(panel_years = .N, q_090 = sum(q == .9), q_0925 = sum(q == .925), q_095 = sum(q == .95), xi_med = median(xi_med)),
  by = .(market, model, alpha)], file.path(res, "meta-summary.csv"))

wide <- function(x, m) { d <- dcast(x, date + market + symbol ~ model, value.var = m)
  d <- d[complete.cases(d[, ..mods])]; d[is.finite(rowSums(d[, ..mods] * 1))] }
boot_ci <- function(v, block = 20L, reps = 2000L, seed = 20261201L) {
  n <- length(v); set.seed(seed); k <- ceiling(n / block)
  bm <- vapply(seq_len(reps), function(r) mean(v[((as.vector(outer(0:(block - 1L), sample.int(n, k, TRUE), "+")) - 1L) %% n + 1L)[seq_len(n)]]), 0.)
  quantile(bm, c(.025, .975), names = FALSE)
}
K <- list(c("fz99", "M6", "M1_L"), c("fz99", "EVT1", "M6"), c("fz99", "EVTP", "M6"), c("fz975", "EVTP", "M6"), c("fz99", "EVT1", "M1_L"), c("fz99", "EVTP", "M1_L"), c("fz99", "EVT1", "FHS"), c("fz99", "EVTP", "FHS"), c("fz99", "EVTP", "EVT1"),
  c("fz99", "EVT1", "M1S_f99"), c("fz99", "EVTP", "M1S_f99"), c("fz99", "EVTP", "M3S_f99"), c("fz99", "EVTP", "M3_L"),
  c("fz975", "EVT1", "M1_L"), c("fz975", "EVTP", "M1_L"), c("fz975", "EVTP", "FHS"), c("fz975", "EVTP", "EVT1"),
  c("fz975", "EVTP", "M1S_f975"), c("fz975", "EVTP", "M3S_f975"))
sets <- c(list(`Part 2 equities (15)` = part2, `All equities (17)` = setdiff(names(panels), "xa")),
  lapply(split(names(region), region), identity))
out <- list(); lev <- list()
for (g in names(sets)) {
  x <- rows[market %in% sets[[g]]]; if (!nrow(x) || !all(mods %in% unique(x$model))) next
  W <- list(fz99 = wide(x, "fz99"), fz975 = wide(x, "fz975"))
  h <- dcast(x, date + market + symbol ~ model, value.var = "hit99")
  lev[[g]] <- data.table(group = g, model = mods, fz99 = vapply(mods, function(m) mean(W$fz99[[m]]), 0.),
    fz975 = vapply(mods, function(m) mean(W$fz975[[m]]), 0.), breach99 = vapply(mods, function(m) mean(as.numeric(h[[m]]), na.rm = TRUE), 0.),
    stock_days = nrow(W$fz99), markets = uniqueN(W$fz99$market))
  for (k in K) for (wt in c("stock", "market")) {
    d <- W[[k[1]]][, .(date, market, x = get(k[2]) - get(k[3]))]
    v <- if (wt == "stock") d[, .(x = mean(x)), by = date][order(date)]$x else d[, .(x = mean(x)), by = .(date, market)][, .(x = mean(x)), by = date][order(date)]$x
    q <- boot_ci(v)
    out[[length(out) + 1]] <- data.table(group = g, weighting = wt, measure = k[1], contrast = paste(k[2], "-", k[3]),
      estimate = mean(v), lower = q[1], upper = q[2], dates = length(v))
  }
  cat(g, "done\n")
}
C <- rbindlist(out); L <- rbindlist(lev)
fwrite(C, file.path(res, "contrasts.csv")); fwrite(L, file.path(res, "levels.csv"))

f5 <- function(x) sprintf("%+.5f", x)
cell <- function(g, wt, m, k) { r <- C[group == g & weighting == wt & measure == m & contrast == k]
  if (!nrow(r)) "" else sprintf("%s [%s, %s]%s", f5(r$estimate), f5(r$lower), f5(r$upper), if (r$lower > 0 || r$upper < 0) "*" else "") }
md <- c("# Part 3 EVT (filtered POT/GPD) benchmark (generated by expansion/report_evt.R)", "",
  "**Retrospective, multiple looks: not a one-shot test.** See PROTOCOL-evt.md. Paired date-level differences on matched stock-days; 20-session circular block bootstrap, 2,000 reps, seed 20261201; * = 95% interval excludes 0. Lower FZ0 is better. Market weighting averages each market's date mean equally.", "")
for (g in unique(C$group)) {
  l <- L[group == g]
  md <- c(md, sprintf("## %s (%s stock-days, %d markets)", g, format(l$stock_days[1], big.mark = ","), l$markets[1]), "",
    "| Measure | Contrast | Stock-weighted | Market-weighted |", "|---|---|---:|---:|")
  for (k in K) md <- c(md, sprintf("| %s | %s - %s | %s | %s |", k[1], k[2], k[3], cell(g, "stock", k[1], paste(k[2], "-", k[3])), cell(g, "market", k[1], paste(k[2], "-", k[3]))))
  md <- c(md, "", paste0("99% breach rates: ", paste(sprintf("%s %.2f%%", l$model, 100 * l$breach99), collapse = ", ")), "")
}
ms <- fread(file.path(res, "meta-summary.csv"))
md <- c(md, "Chosen thresholds (panel-years at q = 0.90 / 0.925 / 0.95) and median xi, by model and alpha:", "",
  ms[, .(q090 = sum(q_090), q0925 = sum(q_0925), q095 = sum(q_095), xi_med = round(median(xi_med), 3)), by = .(model, alpha)][,
    sprintf("- %s, alpha %.3f: %d / %d / %d; median xi %.3f", model, alpha, q090, q0925, q095, xi_med)], "")
writeLines(md, file.path(res, "RESULTS-evt.md")); cat("EVT report written\n")
