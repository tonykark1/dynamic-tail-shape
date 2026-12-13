# Option-implied worker (expansion/PROTOCOL-oi.md). Run from the repository root.
#   Rscript --vanilla expansion/worker_oi.R oi YEAR     stage O: B0, V, S, VS (+ SX from 2011) on the US GJR bundle, scored
#   Rscript --vanilla expansion/worker_oi.R fit YEAR    timing check: training-window fits only, nothing scored or saved
suppressPackageStartupMessages(library(data.table))
source("R/shape.R"); source("expansion/oi.R")
out <- Sys.getenv("EXP_OUT", "expansion/long-v1")
n_train <- 1000L
arg <- commandArgs(TRUE)
rmat <- function(v, n) matrix(v, n, length(v), byrow = TRUE)

atomic_save <- function(x, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  tmp <- paste0(path, ".partial-", Sys.getpid()); saveRDS(x, tmp)
  if (!file.rename(tmp, path)) stop("rename failed: ", path)
}

stage_oi <- function(year, score = TRUE) {
  path <- file.path(out, "stageO", sprintf("oi-%d.rds", year))
  if (score && file.exists(path)) return(invisible(NULL))
  t0 <- proc.time()[3]
  b <- readRDS(file.path(out, "stageA2", sprintf("origin-%d-gjr.rds", year)))
  ex_file <- file.path(out, "excluded-stock-origins.csv")   # same screen as stages B-E
  if (file.exists(ex_file)) {
    ex <- fread(ex_file); drop <- b$symbols %in% ex$symbol[ex$year == year]
    if (any(drop)) { b$symbols <- b$symbols[!drop]; b$y <- b$y[, !drop, drop = FALSE]; b$mu <- b$mu[!drop]
                     b$sigma <- b$sigma[, !drop, drop = FALSE] }
  }
  n <- nrow(b$y); train <- seq_len(n_train); targets <- (n_train + 1L):n; p <- ncol(b$y)
  # calendar of every bundle row (training rows are the n_train sessions before the first test date)
  cal <- as.Date(fread(file.path(out, "returns-wide.csv"), select = 1L)[[1]]); i0 <- match(b$dates[1], cal)
  alld <- cal[(i0 - n_train):(i0 + length(b$dates) - 1L)]
  stopifnot(length(alld) == n, identical(alld[targets], b$dates))
  P <- oi_panel(); vix <- lag_align(P, "VIX", alld); skew <- lag_align(P, "SKEW", alld)
  sx <- year >= 2011L; vvix <- if (sx) lag_align(P, "VVIX", alld) else NULL
  if (anyNA(vix) || anyNA(skew) || (sx && anyNA(vvix))) stop("data gate: missing or stale Cboe value in year ", year)
  mu <- rmat(b$mu, n); sig <- b$sigma; z <- (b$y - mu) / sig; zt <- z[train, , drop = FALSE]
  U <- log(vix) - log(sqrt(252) * sig); U <- sweep(U, 2, colMeans(U[train, , drop = FALSE]))
  std <- function(x) (x - mean(x[train])) / sd(x[train])
  Sk <- std(skew); Sv <- if (sx) std(log(vvix)) else NULL
  v1 <- constant(zt); e1 <- eta(v1)
  if (score) {   # sanity gate: B0 must reproduce the stored v8 stage D M1_L shape
    sd8 <- readRDS(file.path(out, "stageD", sprintf("tune-%d.rds", year)))$rows[model == "M1_L"]
    got <- v1[match(sd8$symbol, b$symbols)]; err <- max(abs(got - sd8$nu) / sd8$nu)
    if (!is.finite(err) || err > 1e-8) stop(sprintf("sanity gate failed: B0 vs v8 M1_L, max rel err %g", err))
  }
  Ut <- U[train, , drop = FALSE]
  fits <- list(V = oi_fit(zt, Ut, Sk[train], e1, "V"), S = oi_fit(zt, Ut, Sk[train], e1, "S"))
  fits$VS <- oi_fit(zt, Ut, Sk[train], e1, "VS", c(fits$V$th1, fits$S$ka))
  if (sx) fits$SX <- oi_fit(zt, Ut, Sv[train], e1, "S")
  b0loss <- sum(nll_cols(zt, 0, rmat(e1, n_train)))
  ftab <- rbindlist(lapply(names(fits), function(k) { f <- fits[[k]]
    data.table(model = k, th1 = f$th1, ka = f$ka, train_loss = f$loss / p, b0_loss = b0loss / p,
               th0_med = median(f$th0), nu_med = median(shape(f$et)), stocks = p) }))[, year := year]
  cat(year, "stocks", p, "sec", round(proc.time()[3] - t0, 1), "\n"); print(ftab)
  if (!score) return(invisible(ftab))
  paths <- c(list(B0 = list(lm = matrix(0, n, p), nu = rmat(v1, n))),
             lapply(setNames(names(fits), names(fits)), function(k) oi_paths(fits[[k]], U, if (k == "SX") Sv else Sk)))
  rows <- rbindlist(lapply(names(paths), function(k) {
    m <- exp(paths[[k]]$lm); e <- as.data.table(evaluate(z / m, mu, sig * m, paths[[k]]$nu, targets))
    e[, .(i, asset, nu, lm = as.vector(paths[[k]]$lm[targets, ]), log_density, fz975, fz99, hit99, hit975, model = k)]
  }))
  rows[, `:=`(date = b$dates[i - n_train], symbol = b$symbols[asset], year = year)][, c("i", "asset") := NULL]
  atomic_save(list(rows = rows, fits = ftab, symbols = b$symbols, seconds = unname(proc.time()[3] - t0)), path)
}

switch(arg[1], oi = stage_oi(as.integer(arg[2])), fit = stage_oi(as.integer(arg[2]), score = FALSE), stop("unknown mode"))
