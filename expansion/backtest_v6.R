# Expansion v6 Part A (PROTOCOL-v6.md): regulatory backtests and a Basel-style capital proxy on the stored forecasts.
# Retrospective and descriptive. Reads stage B (M1, M3), stage J (J1) and stage JP (J3P) files; writes aggregate tables only.
suppressPackageStartupMessages(library(data.table))
out <- "expansion/v6"; dir.create(out, showWarnings = FALSE)
mods <- c("M1", "M3", "J1", "J3P")
keep <- c("date", "symbol", "model", "realized", "q975", "e975", "q99", "e99")
cls <- fread("expansion/universe-cross-asset.csv")
panels <- list(
  us = list(dirs = "expansion/long-v1", years = 1995:2026),
  europe = list(dirs = file.path("expansion/intl-v1", c("uk", "de", "fr", "ch", "nl", "es", "it")), years = 2001:2026),
  etf_crypto = list(dirs = "expansion/cross-asset-v1", years = 2001:2026),
  greece = list(dirs = "expansion/intl-v1/gr", years = 2001:2026))

kupiec <- function(x, n, p = .01) {   # proportion-of-failures likelihood ratio, 1 df
  ll0 <- (n - x) * log1p(-p) + x * log(p)
  ll1 <- if (x == 0 || x == n) 0 else x * log(x / n) + (n - x) * log1p(-x / n)
  lr <- -2 * (ll0 - ll1)
  c(lr = lr, p = pchisq(lr, 1, lower.tail = FALSE))
}
christoffersen <- function(h, p = .01) {   # conditional coverage = POF + first-order independence, 2 df
  x <- sum(h); n <- length(h); pof <- kupiec(x, n, p)[["lr"]]
  a <- head(h, -1); b <- tail(h, -1)
  n00 <- sum(!a & !b); n01 <- sum(!a & b); n10 <- sum(a & !b); n11 <- sum(a & b)
  L <- function(k, m) if (k + m == 0) 0 else (if (k) k * log(k / (k + m)) else 0) + (if (m) m * log(m / (k + m)) else 0)
  ind <- if (n10 + n11 == 0) 0 else -2 * (L(n01 + n11, n00 + n10) - L(n01, n00) - L(n11, n10))
  pchisq(pof + ind, 2, lower.tail = FALSE)
}
plus_factor <- function(x, n) { k <- round(x * 250 / n); if (k <= 4) 0 else if (k >= 10) 1 else c(.40, .50, .65, .75, .85)[k - 4] }
zone <- function(x, n) { pb <- pbinom(x, n, .01); if (pb < .95) "green" else if (pb < .9999) "yellow" else "red" }

stock_year <- function(d) {   # one stock, one test year, one model; d ordered by date
  h <- d$realized < d$q99; x <- sum(h); n <- nrow(d); h975 <- d$realized < d$q975
  list(n = n, breaches = x, kupiec_p = kupiec(x, n)[["p"]], cc_p = christoffersen(h), zone = zone(x, n),
       z2 = 1 - sum((d$realized / d$e975)[h975]) / (n * .025),
       capital = (3 + plus_factor(x, n)) * mean(abs(d$q99)), mean_var = mean(abs(d$q99)))
}

read_year <- function(dir, y) {
  f <- file.path(dir, c(sprintf("stageB/score-%d-gjr.rds", y), sprintf("stageJ/joint-%d.rds", y), sprintf("stageJP/pooled-%d.rds", y)))
  if (!all(file.exists(f))) return(NULL)
  x <- rbindlist(lapply(f, function(g) as.data.table(readRDS(g)$rows)[, ..keep]))[model %in% mods]
  x[, n_models := uniqueN(model), by = symbol][n_models == length(mods)][, n_models := NULL]
}

sy <- rbindlist(lapply(names(panels), function(pn) rbindlist(lapply(panels[[pn]]$dirs, function(dir)
  rbindlist(lapply(panels[[pn]]$years, function(y) {
    x <- read_year(dir, y); if (is.null(x) || !nrow(x)) return(NULL)
    setorder(x, symbol, model, date)
    r <- x[, stock_year(.SD), by = .(symbol, model)]
    r[, `:=`(panel = pn, year = y, market = basename(dir))]
  }))))))
sy[panel == "etf_crypto", class := cls$asset_class[match(symbol, cls$ticker)]]
fwrite(sy, file.path(out, "stock-years-v6.csv"))

summ <- function(d) d[, .(stock_years = .N, breach_rate = sum(breaches) / sum(n), kupiec_reject = mean(kupiec_p < .05),
  cc_reject = mean(cc_p < .05), green = mean(zone == "green"), yellow = mean(zone == "yellow"), red = mean(zone == "red"),
  z2_reject = mean(z2 < -.70), mean_var99 = mean(mean_var), capital = mean(capital)), by = .(panel, model)]
groups <- c(split(sy, by = "panel", keep.by = TRUE),
            list(crypto = copy(sy[class == "crypto"])[, panel := "crypto"], `us_1995-2012` = copy(sy[panel == "us" & year <= 2012])[, panel := "us_1995-2012"]))
bt <- rbindlist(lapply(groups, summ)); bt[, model := factor(model, mods)]; setorder(bt, panel, model)
fwrite(bt, file.path(out, "backtests-v6.csv"))

boot_cap <- function(d, a, b, reps = 2000L, seed = 20261203L) {   # paired capital difference, resampling whole test years
  w <- dcast(d, symbol + year ~ model, value.var = "capital")[!is.na(get(a)) & !is.na(get(b))]
  w[, diff := get(a) - get(b)]; yrs <- unique(w$year); by_year <- split(w$diff, w$year)
  set.seed(seed); bs <- replicate(reps, mean(unlist(by_year[as.character(sample(yrs, length(yrs), TRUE))])))
  data.table(estimate = mean(w$diff), lower = quantile(bs, .025, names = FALSE), upper = quantile(bs, .975, names = FALSE),
             relative = mean(w$diff) / mean(w[[b]]), stock_years = nrow(w), years = length(yrs))
}
cap <- rbindlist(lapply(names(groups), function(g) rbindlist(lapply(list(c("M3", "M1"), c("J3P", "J1"), c("J1", "M1")), function(k)
  if (length(unique(groups[[g]]$year)) > 1) boot_cap(groups[[g]], k[1], k[2])[, `:=`(panel = g, contrast = paste(k, collapse = " - "))]))))
setcolorder(cap, c("panel", "contrast")); fwrite(cap, file.path(out, "capital-v6.csv"))

pct <- function(v) sprintf("%.1f%%", 100 * v)
tab <- function(p) c(sprintf("### %s", p), "",
  "| Model | Stock-years | Breach rate (target 1%) | Kupiec reject | Christoffersen reject | Green / yellow / red | ES Z2 reject | Capital proxy |",
  "|---|---:|---:|---:|---:|---|---:|---:|",
  bt[panel == p, sprintf("| %s | %d | %s | %s | %s | %s / %s / %s | %s | %.3f |", model, stock_years, sprintf("%.2f%%", 100 * breach_rate),
    pct(kupiec_reject), pct(cc_reject), pct(green), pct(yellow), pct(red), pct(z2_reject), capital)], "",
  cap[panel == p, sprintf("- Capital %s: %+.4f [%+.4f, %+.4f] (%+.2f%% of the second model's capital)", contrast, estimate, lower, upper, 100 * relative)], "")
writeLines(c("# Expansion v6 Part A: regulatory backtests and capital (generated by expansion/backtest_v6.R)", "",
  "Retrospective and descriptive (PROTOCOL-v6.md). Unit: stock-year. Tests at 5%: Kupiec POF and Christoffersen conditional coverage for 99% VaR, Basel traffic light (binomial zones for each year's length), Acerbi-Szekely Z2 for 97.5% ES (reject below -0.70). Capital proxy: (3 + plus factor) x mean |99% VaR|, in percent of position value, plus factor from the same year's breaches (ex post, illustrative). Capital differences: 95% bootstrap over whole test years.", "",
  unlist(lapply(intersect(c("us", "us_1995-2012", "europe", "greece", "etf_crypto", "crypto"), unique(bt$panel)), tab))),
  file.path(out, "RESULTS-v6.md"))
cat("v6 backtests written:", nrow(sy), "stock-year-model records\n")
