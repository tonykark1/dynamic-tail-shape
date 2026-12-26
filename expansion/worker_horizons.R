# Multi-horizon study worker (PROTOCOL-horizons.md). Run from the repository root.
#   Rscript --vanilla expansion/worker_horizons.R MODE YEAR   h-day forecasts and scores for one test year
# MODE primary: non-overlapping h-day blocks, M = 1000 paths, seed stream 0         -> stageH/hz-YEAR.rds
#      overlap: every daily origin, M = 250 paths, seed stream 1 (h > 1 only)       -> stageH-ov/hz-YEAR.rds
#      mc:      as primary with seed stream 2 (Monte Carlo replicate)               -> stageH-mc/hz-YEAR.rds
# EXP_OUT picks the panel folder (default expansion/long-v1). HZ_STAGE and HZ_SYMBOLS are for smoke tests only.
suppressPackageStartupMessages(library(data.table))
source("R/shape.R")
out <- Sys.getenv("EXP_OUT", "expansion/long-v1")
cache <- file.path("expansion/long-v1", "cpp-cache"); dir.create(cache, showWarnings = FALSE, recursive = TRUE)
Rcpp::sourceCpp("expansion/horizons.cpp", cacheDir = cache, env = globalenv())
n_train <- 1000L
arg <- commandArgs(TRUE); mode <- arg[1]
cfg <- switch(mode, primary = list(H = c(1L, 5L, 10L, 22L), M = 1000L, off = 0L, dir = "stageH"),
                    overlap = list(H = c(5L, 10L, 22L), M = 250L, off = 100000L, dir = "stageH-ov"),
                    mc      = list(H = c(5L, 10L, 22L), M = 1000L, off = 200000L, dir = "stageH-mc"),
                    m4000   = list(H = c(5L, 10L, 22L), M = 4000L, off = 300000L, dir = "stageH-m4000"),   # deviation 1 (post hoc)
                    stop("unknown mode"))
H <- cfg$H; M <- cfg$M; seed_off <- cfg$off
stage_dir <- Sys.getenv("HZ_STAGE", file.path(out, cfg$dir))
only <- Sys.getenv("HZ_SYMBOLS", "")   # smoke tests only: comma-separated subset

atomic_save <- function(x, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  tmp <- paste0(path, ".partial-", Sys.getpid()); saveRDS(x, tmp)
  if (!file.rename(tmp, path)) stop("rename failed: ", path)
}
gas_state <- function(z, base, a, b) {   # the eta state entering each row; shape(gas_state) == gas() of R/shape.R
  out <- matrix(0, nrow(z), ncol(z)); e <- base
  for (i in seq_len(nrow(z))) { out[i, ] <- e; e <- (1 - b) * base + b * e + a * score(z[i, ], e) }
  out
}
fz <- function(q, e, y, a) { x <- pmax(q - y, 0); r <- rep(NA_real_, length(e)); ok <- is.finite(e) & e < 0
  r[ok] <- x[ok] / (-a * e[ok]) + q[ok] / e[ok] + log(-e[ok]) - 1; r }

stage_h <- function(year) {
  path <- file.path(stage_dir, sprintf("hz-%d.rds", year))
  if (file.exists(path)) return(invisible(NULL))
  t0 <- proc.time()[3]
  b <- readRDS(file.path(out, "stageA2", sprintf("origin-%d-gjr.rds", year)))
  ex_file <- file.path(out, "excluded-stock-origins.csv")   # same screen as stages B-F
  keep <- rep(TRUE, length(b$symbols))
  if (file.exists(ex_file)) { ex <- fread(ex_file); keep <- !(b$symbols %in% ex$symbol[ex$year == year]) }
  if (nzchar(only)) keep <- keep & b$symbols %in% strsplit(only, ",")[[1]]
  b$symbols <- b$symbols[keep]; b$y <- b$y[, keep, drop = FALSE]; b$mu <- b$mu[keep]; b$sigma <- b$sigma[, keep, drop = FALSE]
  n <- nrow(b$y); p <- ncol(b$y); train <- seq_len(n_train)
  mu <- matrix(b$mu, n, p, byrow = TRUE); z <- (b$y - mu) / b$sigma
  v <- constant(z[train, , drop = FALSE]); base <- eta(v); ab <- fitgas(z[train, , drop = FALSE], base)
  E3 <- gas_state(z, base, ab[1], ab[2])
  universe <- sort(sub("[.]rds$", "", list.files(file.path(out, "stageA"), pattern = "[.]rds$")))
  coefs <- lapply(b$symbols, function(s) { o <- Find(function(o) o$year == year, readRDS(file.path(out, "stageA", paste0(s, ".rds")))$origins)
    o$gjr$coef[c("omega", "alpha1", "gamma1", "beta1")] })
  rows <- list()
  for (j in seq_len(p)) {
    seed <- 20261216L + seed_off + 1000L * (year - 1990L) + match(b$symbols[j], universe)
    zs <- sort(z[train, j]); E1 <- rep(eta(v[j]), n)
    for (h in H) {
      org <- (n_train + 1L):(n - h + 1L)                       # every daily origin whose h-day outcome lies in the test year
      nonover <- (org - n_train - 1L) %% h == 0L                # primary design: blocks from the first test day
      if (mode != "overlap") { org <- org[nonover]; nonover <- nonover[nonover] }
      set.seed(seed); r1 <- horizon_t(b$y[, j], b$sigma[, j], b$mu[j], coefs[[j]], org, h, M, E1, 0, 0, 0)
      set.seed(seed); r3 <- horizon_t(b$y[, j], b$sigma[, j], b$mu[j], coefs[[j]], org, h, M, E3[, j], base[j], ab[1], ab[2])
      set.seed(seed); rf <- horizon_fhs(b$y[, j], b$sigma[, j], b$mu[j], coefs[[j]], org, h, M, zs)
      rf$log_density <- NA_real_; rf$pit <- NA_real_
      for (k in list(list("M1", r1), list("M3", r3), list("FHS", rf))) {
        r <- as.data.table(k[[2]])
        r[, `:=`(fz975 = fz(q975, e975, realized, .025), fz99 = fz(q99, e99, realized, .01),
                 hit975 = realized <= q975, hit99 = realized <= q99)]
        r[, `:=`(model = k[[1]], h = h, origin = org - n_train, nonoverlap = nonover, symbol = b$symbols[j])]
        rows[[length(rows) + 1]] <- r
      }
    }
  }
  rows <- rbindlist(rows, use.names = TRUE); rows[, date := b$dates[origin]]; rows[, year := year]
  atomic_save(list(rows = rows, ab = ab, paths = M, symbols = b$symbols, seconds = unname(proc.time()[3] - t0)), path)
  cat(year, "stocks", p, "A", ab[1], "B", ab[2], "rows", nrow(rows), "sec", round(proc.time()[3] - t0, 1), "\n")
}

stage_h(as.integer(arg[2]))
