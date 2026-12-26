# Expansion v9 report (PROTOCOL-v9-lstm.md). Run from the repository root after expansion/run_v9.py:
#   Rscript --vanilla expansion/report_v9.R
# Scores M4E (10-seed mean nu) and each seed with evaluate() (R/shape.R), matches stock-days with stage B (M1, M3)
# and stage L (M4), and writes expansion/v9-lstm/{scores,contrasts.csv,seed-spread.csv,convergence.csv,RESULTS.md}.
suppressPackageStartupMessages(library(data.table))
source("R/shape.R")
out <- Sys.getenv("EXP_OUT", "expansion/long-v1")
v9 <- Sys.getenv("V9_ROOT", "expansion/v9-lstm"); n_train <- 1000L
origin <- function(year, filter = "gjr") {   # copied from worker_v3.R
  b <- readRDS(file.path(out, "stageA2", sprintf("origin-%d-%s.rds", year, filter)))
  ex <- file.path(out, "excluded-stock-origins.csv")
  if (file.exists(ex)) {
    e <- fread(ex); drop <- b$symbols %in% e$symbol[e$year == year]
    if (any(drop)) { b$symbols <- b$symbols[!drop]; b$y <- b$y[, !drop, drop = FALSE]; b$mu <- b$mu[!drop]
                     b$sigma <- b$sigma[, !drop, drop = FALSE] }
  }
  b
}
measures <- c("log_density", "fz975", "fz99")
years <- sort(as.integer(sub("\\.json$", "", list.files(file.path(v9, "final"), "^[0-9]{4}\\.json$"))))
stopifnot(length(years) > 0)

score_year <- function(year) {
  meta <- jsonlite::fromJSON(file.path(v9, "final", sprintf("%d.json", year)))
  b <- origin(year); n <- nrow(b$y); S <- ncol(b$y); stopifnot(S == meta$stocks, n == meta$n)
  mu <- matrix(b$mu, n, S, byrow = TRUE); z <- (b$y - mu) / b$sigma; targets <- (n_train + 1L):n; nt <- length(targets)
  k <- length(meta$final_seeds) + 1L
  raw <- readBin(file.path(v9, "final", sprintf("%d.nu.bin", year)), "double", k * nt * S)
  arr <- array(raw, c(S, nt, k))   # numpy C order (k, nt*S) with date-major index -> stock fastest
  one <- function(j, label) {
    v <- z * NA_real_; v[targets, ] <- t(arr[, , j])
    r <- as.data.table(evaluate(z, mu, b$sigma, v, targets))
    r[, `:=`(model = label, date = b$dates[i - n_train], symbol = b$symbols[asset])]
    r[, c("date", "symbol", "model", "nu", "log_density", "fz975", "fz99", "hit99"), with = FALSE]
  }
  rows <- rbindlist(c(list(one(1L, "M4E")), lapply(2:k, function(j) one(j, paste0("S", meta$final_seeds[j - 1L])))))
  sb <- as.data.table(readRDS(file.path(out, "stageB", sprintf("score-%d-gjr.rds", year)))$rows)[model %in% c("M1", "M3")]
  keep <- c("date", "symbol", "model", "nu", "log_density", "fz975", "fz99", "hit99")
  lp <- file.path(out, "stageL", sprintf("lstm-%d.rds", year))
  sl <- if (file.exists(lp)) as.data.table(readRDS(lp)$rows)[, ..keep] else NULL
  rbindlist(list(rows, sb[, ..keep], sl))[, year := year]
}
all <- rbindlist(lapply(years, score_year))
dir.create(file.path(v9, "scores"), showWarnings = FALSE, recursive = TRUE)
fwrite(all[model %in% c("M1", "M3", "M4", "M4E")], file.path(v9, "scores", "core-rows.csv.gz"))

# matched stock-days: every model present and finite on every measure
w <- dcast(all, date + symbol + year ~ model, value.var = c(measures, "hit99"))
mods <- unique(all$model)
ok <- Reduce(`&`, lapply(measures, function(m) Reduce(`&`, lapply(mods, function(x) is.finite(w[[paste(m, x, sep = "_")]])))))
w <- w[ok]
core <- intersect(c("M1", "M3", "M4", "M4E"), mods)
fwrite(w[, c("date", "symbol", "year", as.vector(outer(c(measures, "hit99"), core, paste, sep = "_"))), with = FALSE],
       file.path(v9, "scores", "matched.csv.gz"))
dm <- rbindlist(lapply(measures, function(m) {
  cols <- paste(m, mods, sep = "_")
  d <- w[, c(list(n = .N), lapply(.SD, mean)), by = .(date, year), .SDcols = cols]
  setnames(d, cols, mods)[, measure := m]
}))

boot_idx <- function(n, block = 20L, reps = 2000L, seed = 20261201L) {   # as report_v3.R
  set.seed(seed); k <- ceiling(n / block)
  sapply(seq_len(reps), function(r) ((as.vector(outer(0:(block - 1L), sample.int(n, k, TRUE), "+")) - 1L) %% n + 1L)[seq_len(n)])
}
contrast <- function(d, w) {
  v <- as.matrix(d[order(date), names(w), with = FALSE]) %*% w
  ix <- boot_idx(length(v)); bm <- colMeans(matrix(v[ix], nrow(ix)))
  data.table(estimate = mean(v), lower = quantile(bm, .025, names = FALSE), upper = quantile(bm, .975, names = FALSE),
             dates = length(v), mean_stocks = mean(d$n))
}
has_m4 <- "M4" %in% mods; n_years_expected <- as.integer(Sys.getenv("V9_YEARS", "32"))
periods <- list(all = years, pre2013 = years[years <= 2012], post2013 = years[years >= 2013])
contrasts <- list(E1_M4E_minus_M3 = c(M4E = 1, M3 = -1), E2_M4E_minus_M4 = c(M4E = 1, M4 = -1),
                  E3_M4E_minus_M1 = c(M4E = 1, M1 = -1), M3_minus_M1 = c(M3 = 1, M1 = -1),
                  M4_minus_M3 = c(M4 = 1, M3 = -1), M4_minus_M1 = c(M4 = 1, M1 = -1))
if (!has_m4) contrasts <- contrasts[!vapply(contrasts, function(w) "M4" %in% names(w), TRUE)]
ct <- rbindlist(lapply(measures, function(m) rbindlist(lapply(names(periods), function(p) {
  d <- dm[measure == m & year %in% periods[[p]]]; if (!nrow(d)) return(NULL)
  rbindlist(lapply(names(contrasts), function(k) contrast(d, contrasts[[k]])[, `:=`(measure = m, period = p, contrast = k)]))
}))))
setcolorder(ct, c("measure", "period", "contrast"))
fwrite(ct, file.path(v9, "contrasts.csv"))

seeds <- grep("^S[0-9]+$", mods, value = TRUE)
sp <- rbindlist(lapply(seeds, function(s) contrast(dm[measure == "log_density"], setNames(c(1, -1), c(s, "M3")))[, seed := s]))
fwrite(sp, file.path(v9, "seed-spread.csv"))

conv <- rbindlist(lapply(years, function(y) {
  m <- jsonlite::fromJSON(file.path(v9, "final", sprintf("%d.json", y)))
  data.table(year = y, stocks = m$stocks, hidden = m$chosen$hidden, lookback = m$chosen$lookback,
             median_best_epoch = median(m$final_best_epoch), max_best_epoch = max(m$final_best_epoch),
             capped = sum(m$final_capped), minutes = round(m$seconds / 60, 1))
}))
fwrite(conv, file.path(v9, "convergence.csv"))
runs <- rbindlist(lapply(list.files(file.path(v9, "runs"), "\\.npz$", recursive = TRUE, full.names = TRUE), function(f)
  data.table(file = basename(f))))   # count only; per-run epochs are in the npz files

f <- function(r) sprintf("%+.5f [%+.5f, %+.5f]%s", r$estimate, r$lower, r$upper, ifelse(r$lower > 0 | r$upper < 0, "*", ""))
tab <- function(p) {
  x <- ct[period == p]; if (!nrow(x)) return(character())
  c(sprintf("### %s (%d dates)", p, x$dates[1]), "", "| Contrast | Log score | 97.5% FZ0 | 99% FZ0 |", "|---|---:|---:|---:|",
    vapply(names(contrasts), function(k) sprintf("| %s | %s | %s | %s |", k, f(x[contrast == k & measure == "log_density"]),
      f(x[contrast == k & measure == "fz975"]), f(x[contrast == k & measure == "fz99"])), ""), "")
}
e1 <- ct[period == "all" & measure == "log_density" & contrast == "E1_M4E_minus_M3"]
verdict <- if (e1$upper < 0) "GAS still wins" else if (e1$lower > 0) "LSTM wins" else "LSTM catches up (tie)"
bm <- intersect(c("M1", "M3", "M4", "M4E"), mods)
br <- w[, lapply(.SD, function(x) mean(x)), .SDcols = paste0("hit99_", bm)]
md <- c("# Expansion v9: converged, multi-seed, tuned LSTM (generated by expansion/report_v9.R)", "",
  if (length(years) < n_years_expected) sprintf("**PARTIAL: %d of %d test years completed (%s). All comparisons use these years only.**",
                                   length(years), n_years_expected, paste(years, collapse = ", ")) else sprintf("All %d test years completed.", length(years)), "",
  "**Retrospective, multiple looks: not a confirmatory test.** See PROTOCOL-v9-lstm.md.", "",
  sprintf("Matched GJR stock-days: %s. Date-level cross-sectional means; 95%% circular block bootstrap (20 sessions, 2,000 reps, seed 20261201); * = interval excludes 0. Log score: higher is better. FZ0: lower is better.", format(nrow(w), big.mark = ",")), "",
  sprintf("**Primary verdict (E1, log score, all completed years): %s.** M4E - M3 = %s.", verdict, f(e1)), "",
  tab("all"), tab("pre2013"), tab("post2013"),
  paste0("99% breach rates on matched stock-days: ", paste(sprintf("%s %.2f%%", bm, 100 * unlist(br)), collapse = ", "), "."), "",
  "## Seed spread (single seed minus M3, log score, all completed years)", "",
  sprintf("Min %+.5f, median %+.5f, max %+.5f. Seeds with interval above 0: %d of %d; below 0: %d of %d.",
          min(sp$estimate), median(sp$estimate), max(sp$estimate), sum(sp$lower > 0), nrow(sp), sum(sp$upper < 0), nrow(sp)), "",
  "## Convergence and chosen configuration", "",
  sprintf("Final-ensemble runs at the 200-epoch cap: %d of %d. Median best epoch: %s. Training runs on disk: %d.",
          sum(conv$capped), 10L * nrow(conv), median(conv$median_best_epoch), nrow(runs)), "",
  "| Chosen hidden x lookback | Years |", "|---|---:|",
  conv[, .N, by = .(cfg = paste(hidden, "x", lookback))][order(-N), sprintf("| %s | %d |", cfg, N)], "",
  "Per-year detail: `convergence.csv`. All contrasts: `contrasts.csv`. Per-seed intervals: `seed-spread.csv`.")
writeLines(md, file.path(v9, "RESULTS.md"))
cat(md, sep = "\n")
