# Straddle backtest (PROTOCOL-straddle.md): frozen GJR one-day sigma forecasts for test years 2019-2026, US panel, stage B screen applied.
# Rscript --vanilla expansion/straddle_signal.R  -> expansion/straddle/data/gjr_sigma.csv (gitignored): symbol, date, sigma (percent, forecast for that date)
suppressPackageStartupMessages(library(data.table))
out <- "expansion/long-v1"; n_train <- 1000L
ex <- fread(file.path(out, "excluded-stock-origins.csv"))
S <- rbindlist(lapply(2019:2026, function(y) {
  b <- readRDS(file.path(out, "stageA2", sprintf("origin-%d-gjr.rds", y)))
  keep <- !(b$symbols %in% ex$symbol[ex$year == y]); rows <- (n_train + 1L):nrow(b$sigma)
  data.table(symbol = rep(b$symbols[keep], each = length(rows)), date = rep(as.character(b$dates), sum(keep)),
             sigma = as.vector(b$sigma[rows, keep, drop = FALSE])) }))
fwrite(S[is.finite(sigma)], "expansion/straddle/data/gjr_sigma.csv"); cat("rows", nrow(S), "\n")
