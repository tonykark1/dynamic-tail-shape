# Expansion v8 worker (PROTOCOL-v8.md). Run from the repository root.
#   Rscript --vanilla expansion/worker_v8.R tune YEAR    stage D: tuned shape layers (nested validation) on the GJR bundle, scored
suppressPackageStartupMessages(library(data.table))
source("R/shape.R"); source("expansion/calib.R"); source("expansion/tune.R")
out <- Sys.getenv("EXP_OUT", "expansion/long-v1")
n_train <- 1000L
arg <- commandArgs(TRUE)

atomic_save <- function(x, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  tmp <- paste0(path, ".partial-", Sys.getpid()); saveRDS(x, tmp)
  if (!file.rename(tmp, path)) stop("rename failed: ", path)
}

stage_tune <- function(year) {
  path <- file.path(out, "stageD", sprintf("tune-%d.rds", year))
  if (file.exists(path)) return(invisible(NULL))
  t0 <- proc.time()[3]
  b <- readRDS(file.path(out, "stageA2", sprintf("origin-%d-gjr.rds", year)))
  ex_file <- file.path(out, "excluded-stock-origins.csv")   # same screen as stage B
  if (file.exists(ex_file)) {
    ex <- fread(ex_file); drop <- b$symbols %in% ex$symbol[ex$year == year]
    if (any(drop)) { b$symbols <- b$symbols[!drop]; b$y <- b$y[, !drop, drop = FALSE]; b$mu <- b$mu[!drop]
                     b$sigma <- b$sigma[, !drop, drop = FALSE] }
  }
  n <- nrow(b$y); train <- seq_len(n_train); targets <- (n_train + 1L):n
  mu <- matrix(b$mu, n, length(b$mu), byrow = TRUE); sig <- b$sigma; z <- (b$y - mu) / sig
  zt <- z[train, , drop = FALSE]; v1 <- constant(zt); ab <- fitgas(zt, eta(v1))   # reference M1_L and M3_L, as in stage B
  ref <- list(M1_L = rmat(v1, n), M3_L = gas(z, eta(v1), ab[1], ab[2]))
  # sanity gate (before tuning): M1_L and M3_L must reproduce the stored stage B M1 and M3 shape paths
  sb <- as.data.table(readRDS(file.path(out, "stageB", sprintf("score-%d-gjr.rds", year)))$rows)[model %in% c("M1", "M3")]
  for (m in c("M1", "M3")) {
    rr <- sb[model == m]; mine <- ref[[paste0(m, "_L")]][targets, , drop = FALSE]
    got <- mine[cbind(match(rr$date, b$dates), match(rr$symbol, b$symbols))]
    err <- max(abs(got - rr$nu) / rr$nu)
    if (!is.finite(err) || err > 1e-8) stop(sprintf("sanity gate failed: %s_L vs stage B %s, max rel err %g", m, m, err))
  }
  tu <- tune(z, n_train, 750L)
  fit <- list(models = c(ref, tu$models), r = thresholds(zt))

  R <- rmat(fit$r, n)
  rows <- rbindlist(lapply(names(fit$models), function(m) {
    v <- fit$models[[m]]; e <- as.data.table(evaluate(z, mu, sig, v, targets))
    zz <- as.vector(z[targets, ]); rr <- as.vector(R[targets, ]); s <- as.vector(sig[targets, ])
    e[, csl := csl(zz, as.vector(v[targets, ]), rr) - ifelse(zz < rr, log(s), 0)]
    e[, .(i, asset, nu, log_density, csl, fz975, fz99, hit99, model = m)]
  }))
  rows[, `:=`(date = b$dates[i - n_train], symbol = b$symbols[asset], year = year)][, c("i", "asset") := NULL]
  atomic_save(list(rows = rows, ab_ref = ab, chosen = tu$chosen[, year := year], VF = tu$VF, VD = tu$VD, fails = tu$fails,
                   symbols = b$symbols, seconds = unname(proc.time()[3] - t0)), path)
  cat(year, "stocks", length(b$symbols), "sec", round(proc.time()[3] - t0, 1), "\n"); print(tu$chosen)
}

switch(arg[1], tune = stage_tune(as.integer(arg[2])), stop("unknown mode"))
