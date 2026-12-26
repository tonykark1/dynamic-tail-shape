# Part B of expansion/PROTOCOL-garchx.md: LSTM inputs on the implied-volatility scale V2, with the V2G shape path as base.
#   Rscript --vanilla expansion/iv_lstm_export.R YEAR...   -> expansion/garchx/lstm-inputs/YEAR.{z.bin,base.bin,sig.rds,json} (gitignored)
# V2 and V2G are rebuilt from the stored impdens fits, and the V2G log scores must reproduce the stored ones.
source("R/shape.R"); source("expansion/ivrv.R"); source("expansion/impdens.R"); source("expansion/garchx.R")
dst <- "expansion/garchx/lstm-inputs"; dir.create(dst, recursive = TRUE, showWarnings = FALSE)
for (year in as.integer(commandArgs(TRUE))) {
  o <- iv_origin(year); s <- readRDS(sprintf("expansion/impdens/stage/impdens-%d.rds", year)); f <- s$fits
  sg <- o$sig * v2_mult(o$D, o$known, f$kappa_v2, f$theta_v2); z <- o$e / sg
  base <- gas(z, eta(constant(z[o$train, ])), f$A2, f$B2)
  r <- as.data.table(evaluate(z, o$mu, sg, base, o$targets))[, .(date = o$test_dates[i - 1000L], symbol = o$symbols[asset], a = log_density)]
  x <- merge(r, s$rows[model == "V2G", .(date, symbol, b = log_density)], by = c("date", "symbol"))
  dev <- max(abs(x$a - x$b)); stopifnot(nrow(x) == nrow(r), nrow(x) == s$rows[model == "V2G", .N], dev < 1e-6, all(is.finite(z)))
  writeBin(as.vector(z), file.path(dst, sprintf("%d.z.bin", year))); writeBin(as.vector(base), file.path(dst, sprintf("%d.base.bin", year)))
  saveRDS(list(z = z, sig = sg, mu = o$mu, symbols = o$symbols, dates = o$test_dates), file.path(dst, sprintf("%d.sig.rds", year)))
  writeLines(sprintf('{"year": %d, "n": %d, "stocks": %d, "n_train": 1000}', year, o$n, o$p), file.path(dst, sprintf("%d.json", year)))
  cat(year, o$n, o$p, "V2G parity", dev, "\n")
}
