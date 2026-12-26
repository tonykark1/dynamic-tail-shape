# PROTOCOL-tailfix.md worker: Rscript --vanilla expansion/worker_tailfix.R YEAR -> expansion/tailfix/stage/tailfix-YEAR.rds (gitignored)
suppressPackageStartupMessages(library(data.table))
source("R/shape.R"); source("expansion/calib.R"); source("expansion/tune.R"); source("expansion/tailfix.R")
year <- as.integer(commandArgs(TRUE)[1]); nsym <- as.integer(Sys.getenv("TF_NSYM", "0")); res <- Sys.getenv("TF_OUT", "expansion/tailfix/stage")
path <- file.path(res, sprintf("tailfix-%d.rds", year)); if (file.exists(path)) quit("no")
t0 <- proc.time()[3]; o <- readRDS(sprintf("expansion/garchx/lstm-inputs/%d.sig.rds", year)); f <- readRDS(sprintf("expansion/impdens/stage/impdens-%d.rds", year))
if (nsym > 0) { k <- seq_len(nsym); o$z <- o$z[, k]; o$sig <- o$sig[, k]; o$mu <- o$mu[, k]; o$symbols <- o$symbols[k] }
z <- o$z; n <- nrow(z); p <- ncol(z); tr <- 1:1000; targets <- 1001:n
nu <- constant(z[tr, ]); b1 <- matrix(eta(nu), n, p, byrow = TRUE); g <- gas(z, eta(nu), f$fits$A2, f$fits$B2); b2 <- g; b2[] <- eta(g)
c1 <- fit_offset(z[tr, ], b1[tr, ]); c2 <- fit_offset(z[tr, ], b2[tr, ])
M <- list(V2 = matrix(nu, n, p, byrow = TRUE), V2G = g, V2c = shape(b1 + c1[["offset"]]), V2Gc = shape(b2 + c2[["offset"]]))
# Parity with the stored V2 and V2G scores, before the slow tuning step
score_rows <- function(M) { r <- rbindlist(lapply(names(M), function(m) as.data.table(evaluate(z, o$mu, o$sig, M[[m]], targets))[, .(i, asset, nu, log_density, fz975, fz99, hit99, model = m)]))
  r[, `:=`(date = o$dates[i - 1000L], symbol = o$symbols[asset], year = year)][, c("i", "asset") := NULL]; stopifnot(!anyNA(r)); r }
x <- merge(score_rows(M[c("V2", "V2G")])[, .(date, symbol, model, a = log_density, a9 = fz99)], f$rows[, .(date, symbol, model, b = log_density, b9 = fz99)], by = c("date", "symbol", "model"))
stopifnot(nrow(x) == 2L * p * length(targets), x[, max(abs(a - b))] < 1e-6, x[, max(abs(a9 - b9))] < 1e-4)
tu <- tune(z, 1000L, 750L)
M <- c(M, setNames(tu$models, c(M1S_log = "Flog", M3S_log = "Dlog", M1S_f975 = "F975", M3S_f975 = "D975", M1S_f99 = "F99", M3S_f99 = "D99")[names(tu$models)]))
stopifnot(!anyNA(names(M)), length(M) == 10L)
rows <- score_rows(M)
fits <- data.table(year = year, stocks = p, offset_V2c = c1[["offset"]], offset_V2Gc = c2[["offset"]], edge = c1[["edge"]] + c2[["edge"]], seconds = unname(proc.time()[3] - t0))
dir.create(res, recursive = TRUE, showWarnings = FALSE); tmp <- paste0(path, ".partial-", Sys.getpid())
saveRDS(list(rows = rows, fits = fits, chosen = tu$chosen[, year := year], fails = tu$fails), tmp); stopifnot(file.rename(tmp, path)); print(fits); print(tu$chosen)
