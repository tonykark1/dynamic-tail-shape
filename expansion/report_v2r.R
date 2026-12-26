# Repair 1 of V2R (PROTOCOL-garchx.md): Rscript --vanilla expansion/report_v2r.R -> expansion/garchx/{repair-v2r,repair-v2r-fits}.csv
suppressPackageStartupMessages(library(data.table)); Y <- 2021:2026; MET <- c("log_density", "fz975", "fz99")
S <- lapply(Y, function(y) readRDS(sprintf("expansion/garchx/stage-v2r/v2r-%d.rds", y)))
get <- function(p) rbindlist(lapply(Y, function(y) readRDS(sprintf(p, y))$rows[, c("date", "symbol", "model", MET), with = FALSE]))
R <- rbind(rbindlist(lapply(S, function(s) s$rows[, c("date", "symbol", "model", MET), with = FALSE])), get("expansion/garchx/stage/garchx-%d.rds"), get("expansion/impdens/stage/impdens-%d.rds")[model %in% c("M1", "M3", "V2", "V2G")])
stopifnot(R[, .N, by = model][, uniqueN(N)] == 1L, R[model == "V2S", .N] == 688322L); setkey(R, date, symbol)
K <- R[model == "V2S", .(date, symbol)]; stopifnot(R[, uniqueN(paste(date, symbol)), by = model][, all(V1 == nrow(K))])   # same stock-days everywhere
D <- R[, lapply(.SD, mean), by = .(date, model), .SDcols = MET]   # equal keys, so differences of date means are paired
boot <- function(v, reps = 2000L, block = 20L) { n <- length(v); set.seed(20261201L); k <- ceiling(n / block)
  quantile(vapply(seq_len(reps), function(r) mean(v[((as.vector(outer(0:(block - 1L), sample.int(n, k, TRUE), "+")) - 1L) %% n + 1L)[seq_len(n)]]), 0.), c(.025, .975), names = FALSE) }
C <- list(c("V2S", "V2"), c("V2S", "V2R"), c("GX", "V2S"), c("V2S", "M1"), c("V2SG", "V2S"), c("V2SG", "V2S", "M3", "M1"))
O <- rbindlist(lapply(MET, function(m) { w <- dcast(D, date ~ model, value.var = m)[order(date)]
  rbindlist(lapply(C, function(k) { v <- w[[k[1]]] - w[[k[2]]]; if (length(k) == 4) v <- v - (w[[k[3]]] - w[[k[4]]]); q <- boot(v)
    data.table(metric = m, contrast = if (length(k) == 4) sprintf("(%s - %s) - (%s - %s)", k[1], k[2], k[3], k[4]) else paste(k, collapse = " - "), estimate = mean(v), lower = q[1], upper = q[2], dates = length(v)) })) }))
fwrite(O, "expansion/garchx/repair-v2r.csv"); FT <- rbindlist(lapply(S, function(s) s$trace[.N])); fwrite(FT, "expansion/garchx/repair-v2r-fits.csv"); print(O); print(FT)
