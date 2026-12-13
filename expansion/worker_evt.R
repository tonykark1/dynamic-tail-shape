# Part 3 EVT worker (expansion/PROTOCOL-evt.md). Run from the repository root.
#   Rscript --vanilla expansion/worker_evt.R evt YEAR      stage F: filtered POT/GPD (EVT1 per-stock xi, EVTP pooled xi), alpha = 0.01 and 0.025
suppressPackageStartupMessages(library(data.table))
source("expansion/pzc.R")   # fz0_raw
source("expansion/evt.R")
out <- Sys.getenv("EXP_OUT", "expansion/long-v1")
n_train <- 1000L
arg <- commandArgs(TRUE)

atomic_save <- function(x, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  tmp <- paste0(path, ".partial-", Sys.getpid()); saveRDS(x, tmp)
  if (!file.rename(tmp, path)) stop("rename failed: ", path)
}

stage_evt <- function(year) {
  path <- file.path(out, "stageF", sprintf("evt-%d.rds", year))
  if (file.exists(path)) return(invisible(NULL))
  t0 <- proc.time()[3]
  b <- readRDS(file.path(out, "stageA2", sprintf("origin-%d-gjr.rds", year)))
  ex_file <- file.path(out, "excluded-stock-origins.csv")   # same screen as stages B-E
  if (file.exists(ex_file)) {
    ex <- fread(ex_file); drop <- b$symbols %in% ex$symbol[ex$year == year]
    if (any(drop)) { b$symbols <- b$symbols[!drop]; b$y <- b$y[, !drop, drop = FALSE]; b$mu <- b$mu[!drop]
                     b$sigma <- b$sigma[, !drop, drop = FALSE] }
  }
  n <- nrow(b$y); train <- seq_len(n_train); targets <- (n_train + 1L):n; p <- ncol(b$y)
  Z <- sweep(b$y, 2, b$mu, "-") / b$sigma; Zt <- Z[train, , drop = FALSE]
  sc <- list(); meta <- list()
  for (al in c(.01, .025)) {
    lab <- if (al == .01) "99" else "975"
    ch <- evt_choose_q(Zt, al)
    for (m in c("EVT1", "EVTP")) {
      f <- evt_fit_all(Zt, ch$q[[m]], al)
      sc[[m]][[lab]] <- f[[m]]
      meta[[length(meta) + 1]] <- data.table(model = m, alpha = al, q = ch$q[[m]], xi_med = if (m == "EVT1") median(f$xi1) else f$xiP,
        xi_iqr = if (m == "EVT1") IQR(f$xi1) else 0, val_fz = ch$val[m, as.character(ch$q[[m]])])
    }
  }
  res <- list()
  for (m in c("EVT1", "EVTP")) {
    V <- function(lab, w) matrix(b$mu, length(targets), p, byrow = TRUE) +
      b$sigma[targets, , drop = FALSE] * matrix(sc[[m]][[lab]][, w], length(targets), p, byrow = TRUE)
    v99 <- V("99", "v"); e99 <- V("99", "e"); v975 <- V("975", "v"); e975 <- V("975", "e"); yy <- b$y[targets, , drop = FALSE]
    res[[m]] <- data.table(date = rep(b$dates, p), symbol = rep(b$symbols, each = length(targets)), model = m,
      fz99 = as.vector(fz0_raw(yy, v99, e99, .01)), fz975 = as.vector(fz0_raw(yy, v975, e975, .025)),
      hit99 = as.vector(yy <= v99), hit975 = as.vector(yy <= v975))
  }
  rows <- rbindlist(res)[, year := year]; meta <- rbindlist(meta)[, `:=`(year = year, stocks = p)]
  atomic_save(list(rows = rows, meta = meta, symbols = b$symbols, seconds = unname(proc.time()[3] - t0)), path)
  cat(year, "stocks", p, "sec", round(proc.time()[3] - t0, 1), "\n")
}

switch(arg[1], evt = stage_evt(as.integer(arg[2])), stop("unknown mode"))
