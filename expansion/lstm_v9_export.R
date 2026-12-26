# Expansion v9 (PROTOCOL-v9-lstm.md): export the exact M4 inputs for the GPU trainer.
#   Rscript --vanilla expansion/lstm_v9_export.R
# For each US test year writes expansion/v9-lstm/inputs/YEAR.{z.bin,base.bin,json}: the standardized GJR residual
# matrix z (sessions x stocks, float64, column-major) and the M1 base shapes, built exactly as stage L (worker_v3.R).
suppressPackageStartupMessages(library(data.table))
source("R/shape.R")
out <- Sys.getenv("EXP_OUT", "expansion/long-v1")
dst <- file.path(Sys.getenv("V9_ROOT", "expansion/v9-lstm"), "inputs"); dir.create(dst, recursive = TRUE, showWarnings = FALSE)
n_train <- 1000L

origin <- function(year, filter = "gjr") {   # copied from worker_v3.R: stage-A2 bundle with the v2 screen
  b <- readRDS(file.path(out, "stageA2", sprintf("origin-%d-%s.rds", year, filter)))
  ex <- file.path(out, "excluded-stock-origins.csv")
  if (file.exists(ex)) {
    e <- fread(ex); drop <- b$symbols %in% e$symbol[e$year == year]
    if (any(drop)) { b$symbols <- b$symbols[!drop]; b$y <- b$y[, !drop, drop = FALSE]; b$mu <- b$mu[!drop]
                     b$sigma <- b$sigma[, !drop, drop = FALSE] }
  }
  b
}

years <- sort(as.integer(sub("score-([0-9]{4})-gjr\\.rds", "\\1", list.files(file.path(out, "stageB"), "^score-[0-9]{4}-gjr\\.rds$"))))
for (year in years) {
  b <- origin(year); n <- nrow(b$y)
  mu <- matrix(b$mu, n, length(b$mu), byrow = TRUE); z <- (b$y - mu) / b$sigma
  stopifnot(all(is.finite(z)))
  base <- shape(eta(constant(z[seq_len(n_train), , drop = FALSE])))
  if (Sys.getenv("V9_BASE") == "gas") {   # v9-4: GAS (M3) shape path, sessions x stocks, as stage B builds M3
    B <- readRDS(file.path(out, "stageB", sprintf("score-%d-gjr.rds", year)))
    base <- gas(z, eta(base), B$ab[1], B$ab[2])   # pooled (a, b) stored by stage B
    sb <- B$rows[model == "M3" & filter == "gjr"]
    j <- match(sb$symbol, b$symbols); i <- n_train + as.integer(factor(sb$date))
    dev <- max(abs(base[cbind(i, j)] - sb$nu)); stopifnot(dev < 1e-6)   # parity with stage-B M3
  }
  # parity: stage L (US) or stage B (other markets) stored symbols must match ours
  lp <- file.path(out, "stageL", sprintf("lstm-%d.rds", year))
  ref <- if (file.exists(lp)) readRDS(lp)$symbols else readRDS(file.path(out, "stageB", sprintf("score-%d-gjr.rds", year)))$symbols
  stopifnot(identical(ref, b$symbols))
  writeBin(as.vector(z), file.path(dst, sprintf("%d.z.bin", year)))
  writeBin(as.vector(base), file.path(dst, sprintf("%d.base.bin", year)))
  writeLines(sprintf('{"year": %d, "n": %d, "stocks": %d, "n_train": %d}', year, n, ncol(z), n_train),
             file.path(dst, sprintf("%d.json", year)))
  cat(year, n, ncol(z), "\n")
}
