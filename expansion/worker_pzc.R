# Part 3 PZC worker (expansion/PROTOCOL-pzc.md). Run from the repository root.
#   Rscript --vanilla expansion/worker_pzc.R pzc YEAR      stage E: FHS, PZC-1F and PZC-H per stock, alpha = 0.01 and 0.025
suppressPackageStartupMessages(library(data.table))
source("expansion/pzc.R"); pzc_load()
out <- Sys.getenv("EXP_OUT", "expansion/long-v1")
n_train <- 1000L
arg <- commandArgs(TRUE)

atomic_save <- function(x, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  tmp <- paste0(path, ".partial-", Sys.getpid()); saveRDS(x, tmp)
  if (!file.rename(tmp, path)) stop("rename failed: ", path)
}

stage_pzc <- function(year) {
  path <- file.path(out, "stageE", sprintf("pzc-%d.rds", year))
  if (file.exists(path)) return(invisible(NULL))
  t0 <- proc.time()[3]
  b <- readRDS(file.path(out, "stageA2", sprintf("origin-%d-gjr.rds", year)))
  ex_file <- file.path(out, "excluded-stock-origins.csv")   # same screen as stages B, C and D
  if (file.exists(ex_file)) {
    ex <- fread(ex_file); drop <- b$symbols %in% ex$symbol[ex$year == year]
    if (any(drop)) { b$symbols <- b$symbols[!drop]; b$y <- b$y[, !drop, drop = FALSE]; b$mu <- b$mu[!drop]
                     b$sigma <- b$sigma[, !drop, drop = FALSE] }
  }
  n <- nrow(b$y); train <- seq_len(n_train); targets <- (n_train + 1L):n; p <- ncol(b$y)
  res <- list(); log <- list()
  for (j in seq_len(p)) {
    y <- b$y[, j]; mu <- b$mu[j]; s <- b$sigma[, j]; z <- (y - mu) / s; yy <- y[targets]
    sc <- list(FHS = list(), PZC1F = list(), PZCH = list())
    for (al in c(.01, .025)) {
      lab <- if (al == .01) "99" else "975"
      ab <- fhs_ab(z[train], al); fv <- mu + ab[["a"]] * s[targets]; fe <- mu + ab[["b"]] * s[targets]
      sc$FHS[[lab]] <- list(v = fv, e = fe)
      f1 <- NULL
      for (m in c("PZC1F", "PZCH")) {
        fit <- pzc_fit(y, n_train, al, m == "PZCH", f1); if (m == "PZC1F") f1 <- fit
        if (fit$ok) { u <- fit$par; P <- pzc_path(y, al, u$beta, u$gamma, u$delta, u$a, u$b, LFLOOR)
          sc[[m]][[lab]] <- list(v = P$v[targets], e = P$e[targets])
          log[[length(log) + 1]] <- data.table(symbol = b$symbols[j], model = m, alpha = al, ok = TRUE, beta = u$beta,
            gamma = u$gamma, delta = u$delta, a = u$a, b = u$b, train_loss = fit$loss)
        } else { sc[[m]][[lab]] <- list(v = fv, e = fe)   # logged fallback to FHS
          log[[length(log) + 1]] <- data.table(symbol = b$symbols[j], model = m, alpha = al, ok = FALSE) }
      }
    }
    for (m in names(sc)) res[[length(res) + 1]] <- data.table(date = b$dates, symbol = b$symbols[j], model = m,
      fz99 = fz0_raw(yy, sc[[m]][["99"]]$v, sc[[m]][["99"]]$e, .01), fz975 = fz0_raw(yy, sc[[m]][["975"]]$v, sc[[m]][["975"]]$e, .025),
      hit99 = yy <= sc[[m]][["99"]]$v, hit975 = yy <= sc[[m]][["975"]]$v)
  }
  rows <- rbindlist(res)[, year := year]; fits <- rbindlist(log, fill = TRUE)[, year := year]
  atomic_save(list(rows = rows, fits = fits, symbols = b$symbols, seconds = unname(proc.time()[3] - t0)), path)
  cat(year, "stocks", p, "sec", round(proc.time()[3] - t0, 1), "fallbacks", sum(!fits$ok), "\n")
}

switch(arg[1], pzc = stage_pzc(as.integer(arg[2])), stop("unknown mode"))
