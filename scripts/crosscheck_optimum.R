# Did the two-start search of fitgas() (R/shape.R) find the best pooled (A, B)? A second search with nlminb and more starts, for every stored GJR panel-year.
#   Rscript --vanilla scripts/crosscheck_optimum.R K OF OUT     part K of OF (needs the local archive) -> OUT/part-K.csv, aggregates only
# Where the second search is better by more than 1e-7 per observation, M3 is rescored with it. The published results are not changed.
suppressPackageStartupMessages(library(data.table)); setDTthreads(1); source("R/shape.R"); for (s in c("calib", "tailfix", "ivrv", "impdens", "garchx", "range")) source(sprintf("expansion/%s.R", s))
a <- commandArgs(TRUE); f <- list.files("expansion/range/stage", "^[a-z]+-[0-9]{4}\\.rds$"); J <- data.table(panel = sub("-.*", "", f), year = as.integer(sub(".*-([0-9]+)\\.rds", "\\1", f))); J <- J[seq_len(.N) %% as.integer(a[2]) == as.integer(a[1])]
dir.create(a[3], recursive = TRUE, showWarnings = FALSE); out <- file.path(a[3], sprintf("part-%s.csv", a[1]))
for (i in seq_len(nrow(J))) {
  o <- range_origin(J$panel[i], J$year[i]); z <- o$z[o$train, , drop = FALSE]; nu <- constant(z); b <- eta(nu); ab <- as.numeric(readRDS(file.path(o$out, "stageB", sprintf("score-%d-gjr.rds", J$year[i])))$ab)
  nll <- function(q) -mean(lf(z, gas(z, b, q[1], q[2]))); r <- lapply(list(c(.1, .2), c(.2, .97), ab), function(s) nlminb(s, nll, lower = c(0, 0), upper = c(5, .98))); q <- r[[which.min(vapply(r, `[[`, 0., "objective"))]]
  x <- data.table(panel = J$panel[i], year = J$year[i], stocks = o$p, stock_days = length(o$targets) * o$p, A = ab[1], B = ab[2], A_best = q$par[1], B_best = q$par[2], gain = nll(ab) - q$objective, d_log = 0, d_fz975 = 0, d_fz99 = 0)
  if (x$gain > 1e-7) { e <- function(p) evaluate(o$z, o$mu, o$sig, gas(o$z, b, p[1], p[2]), o$targets); u <- e(q$par); v <- e(ab); x[, `:=`(d_log = mean(u$log_density - v$log_density), d_fz975 = mean(u$fz975 - v$fz975), d_fz99 = mean(u$fz99 - v$fz99))] }
  fwrite(x, out, append = i > 1)
}
