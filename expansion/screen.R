# Degenerate-forecast screen (v2 deviation 2 rule, applied ex ante in v4; see PROTOCOL-v4.md).
# Excludes an instrument-year if its GJR volatility forecast anywhere in the training or test window is below 0.05% per day.
suppressPackageStartupMessages(library(data.table))
out <- Sys.getenv("EXP_OUT", "expansion/long-v1")
files <- list.files(file.path(out, "stageA2"), "^origin-[0-9]+-gjr[.]rds$", full.names = TRUE)
diag <- rbindlist(lapply(files, function(f) { b <- readRDS(f); if (!length(b$symbols)) return(NULL)
  s <- as.matrix(b$sigma); data.table(symbol = b$symbols, year = b$year, min_sigma = apply(s, 2, min)) }))
fwrite(diag, file.path(out, "forecast-diagnostics.csv"))
ex <- diag[min_sigma < .05][, `:=`(zero_train = NA_real_, reason = "degenerate GJR volatility forecast (< 0.05% per day)")]
stale <- as.numeric(Sys.getenv("EXP_STALE", "NA"))   # v5: exclude a stock-origin whose training window has more than this share of exactly-zero returns
if (is.finite(stale)) {
  r <- fread(file.path(out, "returns-wide.csv"), colClasses = list(character = "date")); d <- as.Date(r$date); y <- as.matrix(r[, -1])
  z <- rbindlist(lapply(split(diag, diag$year), function(x) { test <- which(format(d, "%Y") == x$year[1]); tr <- (test[1] - 1000L):(test[1] - 1L)
    data.table(symbol = x$symbol, year = x$year, min_sigma = x$min_sigma, zero_train = colMeans(y[tr, x$symbol, drop = FALSE] == 0, na.rm = TRUE)) }))
  diag <- merge(diag, z[, .(symbol, year, zero_train)], by = c("symbol", "year")); fwrite(diag, file.path(out, "forecast-diagnostics.csv"))
  ex <- rbind(ex, z[zero_train > stale & !paste(symbol, year) %in% ex[, paste(symbol, year)]][, reason := sprintf("stale prices (> %.0f%% zero returns in training window)", 100 * stale)])
}
fwrite(ex[, .(symbol, year, min_sigma, zero_train, reason)], file.path(out, "excluded-stock-origins.csv"))
cat("screen:", nrow(diag), "instrument-years,", nrow(ex), "excluded\n")
