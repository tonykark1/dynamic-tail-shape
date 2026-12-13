# Expansion v3 worker (see expansion/PROTOCOL-v3.md). Run from the repository root.
#   Rscript --vanilla expansion/worker_v3.R joint YEAR       stage J: joint scale-shape models J1/J3/J4/J5
#   Rscript --vanilla expansion/worker_v3.R pooled YEAR      stage Q: v3.1 pooled joint models J3P/J3PR
#   Rscript --vanilla expansion/worker_v3.R lstm YEAR        stage L: pooled LSTM (M4) under GJR
#   Rscript --vanilla expansion/worker_v3.R portfolio YEAR   stage P: equal-weight portfolio VaR/ES on the date grid
suppressPackageStartupMessages(library(data.table))
source("R/shape.R")
out <- Sys.getenv("EXP_OUT", "expansion/long-v1")
n_train <- 1000L
arg <- commandArgs(TRUE)
year <- as.integer(arg[2])

atomic_save <- function(x, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  tmp <- paste0(path, ".partial-", Sys.getpid()); saveRDS(x, tmp)
  if (!file.rename(tmp, path)) stop("rename failed: ", path)
}

origin <- function(year, filter = "gjr") {   # stage-A2 bundle with the v2 degenerate-forecast screen applied
  b <- readRDS(file.path(out, "stageA2", sprintf("origin-%d-%s.rds", year, filter)))
  ex <- file.path(out, "excluded-stock-origins.csv")
  if (file.exists(ex)) {
    e <- fread(ex); drop <- b$symbols %in% e$symbol[e$year == year]
    if (any(drop)) { b$symbols <- b$symbols[!drop]; b$y <- b$y[, !drop, drop = FALSE]; b$mu <- b$mu[!drop]
                     b$sigma <- b$sigma[, !drop, drop = FALSE]; b$bigmove <- b$bigmove[!drop] }
  }
  b
}

stage_joint <- function(year) {
  path <- file.path(out, "stageJ", sprintf("joint-%d.rds", year))
  if (file.exists(path)) return(invisible(NULL))
  source("expansion/joint.R"); joint_load(tempfile("cpp"))   # per-process build: no cache races
  t0 <- proc.time()[3]; b <- origin(year)
  rows <- list(); tele <- list()
  for (j in seq_along(b$symbols)) {
    y <- b$y[, j]; s <- b$symbols[j]; t1 <- proc.time()[3]
    fit <- tryCatch(fit_joint_all(y[seq_len(n_train)]), error = function(e) e)
    if (inherits(fit, "error") || is.null(fit)) {
      tele[[s]] <- data.table(symbol = s, model = NA_character_, ok = FALSE,
                              error = if (inherits(fit, "error")) conditionMessage(fit) else "J1 fit failed")
      next
    }
    for (m in c("J1", "J3", "J4", "J5")) {
      r <- tryCatch(joint_rows(y, n_train, fit[[m]], m), error = function(e) e)
      okr <- !inherits(r, "error") && all(is.finite(r$log_density)) && all(r$sigma > 0)
      if (okr) { r$symbol <- s; rows[[length(rows) + 1L]] <- r }
      tele[[paste(s, m)]] <- data.table(symbol = s, model = m, ok = okr, error = if (okr) "" else "nonfinite forecast",
        nll = fit[[m]]$value, convergence = fit[[m]]$convergence, nested = m %in% attr(fit, "nested"),
        t(setNames(fit[[m]]$par, par_names)), seconds = unname(proc.time()[3] - t1))
    }
  }
  rows <- rbindlist(rows)
  rows[, `:=`(date = b$dates[i - n_train], year = year, filter = "gjr")][, i := NULL]
  atomic_save(list(rows = rows, telemetry = rbindlist(tele, fill = TRUE), symbols = b$symbols,
                   seconds = unname(proc.time()[3] - t0)), path)
  cat(year, "joint stocks", length(b$symbols), "rows", nrow(rows), "sec", round(proc.time()[3] - t0, 1), "\n")
}

stage_pooled <- function(year) {   # v3.1: J3P (pooled A,B; J1 scale) and J3PR (pooled A,B; scale refitted)
  path <- file.path(out, "stageJP", sprintf("pooled-%d.rds", year))
  if (file.exists(path)) return(invisible(NULL))
  source("expansion/joint.R"); joint_load(tempfile("cpp"))
  t0 <- proc.time()[3]; b <- origin(year)
  J <- readRDS(file.path(out, "stageJ", sprintf("joint-%d.rds", year)))
  tj <- J$telemetry[model == "J1" & ok == TRUE]
  syms <- intersect(b$symbols, tj$symbol); jj <- match(syms, b$symbols)
  pars <- lapply(syms, function(s) unname(unlist(tj[symbol == s, ..par_names])))
  Ys <- lapply(jj, function(j) b$y[seq_len(n_train), j])
  for (k in seq_along(syms)) {   # sanity gate: telemetry J1 parameters reproduce the stored likelihood
    v <- -joint_path(Ys[[k]], pars[[k]], n_train)$ll / n_train; ref <- tj[symbol == syms[k], nll]
    if (!isTRUE(abs(v - ref) <= 1e-8 * max(1, abs(ref)))) stop(sprintf("J1 likelihood mismatch %s %d: %.12g vs %.12g", syms[k], year, v, ref))
  }
  pool <- fit_pooled_ab(Ys, pars)
  rows <- list(); tele <- list()
  for (k in seq_along(syms)) {
    y <- b$y[, jj[k]]; s <- syms[k]; p3 <- pars[[k]]; p3[7:8] <- pool$par; t1 <- proc.time()[3]
    j1 <- tj[symbol == s, nll]
    st <- p3; st[3] <- .9
    rf <- tryCatch(fit_free(Ys[[k]], 1:6, list(p3, st)), error = function(e) NULL)
    fb <- is.null(rf) || rf$value > j1
    pr <- if (fb) list(par = pars[[k]], value = j1) else rf
    for (m in c("J3P", "J3PR")) {
      f <- if (m == "J3P") list(par = p3) else pr
      r <- tryCatch(joint_rows(y, n_train, f, m), error = function(e) e)
      okr <- !inherits(r, "error") && all(is.finite(r$log_density)) && all(r$sigma > 0)
      if (okr) { r$symbol <- s; rows[[length(rows) + 1L]] <- r }
      tele[[paste(s, m)]] <- data.table(symbol = s, model = m, ok = okr, fallback_J1 = m == "J3PR" && fb,
        nll = if (m == "J3P") -joint_path(Ys[[k]], p3, n_train)$ll / n_train else pr$value, nll_J1 = j1,
        t(setNames(f$par, par_names)), seconds = unname(proc.time()[3] - t1))
    }
  }
  rows <- rbindlist(rows)
  rows[, `:=`(date = b$dates[i - n_train], year = year, filter = "gjr")][, i := NULL]
  atomic_save(list(rows = rows, telemetry = rbindlist(tele), pool = data.table(year = year, A = pool$par[1], B = pool$par[2],
                   pooled_nll = pool$value, zero_nll = pool$zero, fallback = pool$fallback, stocks = length(syms)),
                   symbols = syms, seconds = unname(proc.time()[3] - t0)), path)
  cat(year, "pooled A", round(pool$par[1], 3), "B", round(pool$par[2], 3), "stocks", length(syms), "sec", round(proc.time()[3] - t0, 1), "\n")
}

stage_lstm <- function(year) {   # M4: existing pooled LSTM (R/upstream/m8_lstm.R), unchanged
  path <- file.path(out, "stageL", sprintf("lstm-%d.rds", year))
  if (file.exists(path)) return(invisible(NULL))
  stopifnot(requireNamespace("torch", quietly = TRUE))
  source("R/upstream/m8_data.R"); source("R/upstream/m8_lstm.R")
  t0 <- proc.time()[3]; b <- origin(year)
  n <- nrow(b$y); mu <- matrix(b$mu, n, length(b$mu), byrow = TRUE); sig <- b$sigma; z <- (b$y - mu) / sig
  train <- m8_sequences(z, 21:750); val <- m8_sequences(z, 751:n_train)
  base <- shape(eta(constant(z[seq_len(n_train), , drop = FALSE])))   # M1 offsets, as in stage B
  fit <- m8_setup(6810); tensors <- m8_tensors(train, base); history <- numeric(); best <- NULL; best_epoch <- 0
  for (epoch in 1:18) {
    if (length(history) > 0 && length(history) - best_epoch >= 4) break
    m8_epoch(fit$model, fit$optimizer, tensors, 256L, .01)
    history[epoch] <- -mean(lf(val$y, m8_predict(fit$model, val, base)))
    if (epoch == which.min(history)) { best <- lapply(fit$model$state_dict(), function(x) x$clone()); best_epoch <- epoch }
    cat(year, "epoch", epoch, "validation NLL", history[epoch], "\n"); flush.console()
  }
  fit$model$load_state_dict(best)
  targets <- (n_train + 1L):n; seqs <- m8_sequences(z, targets)
  v <- z * NA_real_; v[cbind(seqs$date, seqs$stock)] <- m8_predict(fit$model, seqs, base)
  r <- as.data.table(evaluate(z, mu, sig, v, targets))
  r[, `:=`(model = "M4", date = b$dates[i - n_train], symbol = b$symbols[asset], year = year, filter = "gjr")]
  r[, c("i", "asset", "idES975", "idES99") := NULL]
  atomic_save(list(rows = r, history = history, best_epoch = best_epoch, symbols = b$symbols,
                   seconds = unname(proc.time()[3] - t0)), path)
  cat(year, "lstm stocks", length(b$symbols), "best epoch", best_epoch, "sec", round(proc.time()[3] - t0, 1), "\n")
}

qskt <- function(u, nu, xi) {   # standardized Hansen skewed-t quantile, vectorized
  c <- exp(lgamma((nu + 1) / 2) - lgamma(nu / 2) - .5 * log(pi * (nu - 2)))
  a <- 4 * xi * c * (nu - 2) / (nu - 1); bb <- sqrt(1 + 3 * xi^2 - a^2); r <- sqrt((nu - 2) / nu)
  left <- u < (1 - xi) / 2
  w <- ifelse(left, (1 - xi) * r * qt(pmin(u / (1 - xi), 1 - 1e-12), nu),
                    (1 + xi) * r * qt(pmax(.5 + (u - (1 - xi) / 2) / (1 + xi), 1e-12), nu))
  (w - a) / bb
}

stage_portfolio <- function(year) {
  path <- file.path(out, "stageP", sprintf("portfolio-%d.rds", year))
  if (file.exists(path)) return(invisible(NULL))
  t0 <- proc.time()[3]; b <- origin(year)
  B <- readRDS(file.path(out, "stageB", sprintf("score-%d-gjr.rds", year)))$rows
  J <- readRDS(file.path(out, "stageJ", sprintf("joint-%d.rds", year)))
  rows <- rbind(B[model %in% c("M0", "M1", "M3"), .(date, symbol, model, mu, sigma, nu)],
                J$rows[model %in% c("J1", "J3", "J5"), .(date, symbol, model, mu, sigma, nu)])
  xi <- J$telemetry[model == "J5", .(symbol, xi)]
  syms <- Reduce(intersect, split(rows$symbol, rows$model))           # stocks with every model
  syms <- intersect(b$symbols, syms); jj <- match(syms, b$symbols)
  zt <- (b$y[seq_len(n_train), jj, drop = FALSE] - matrix(b$mu[jj], n_train, length(jj), byrow = TRUE)) /
        b$sigma[seq_len(n_train), jj, drop = FALSE]
  v <- constant(zt); k <- sqrt((v - 2) / v)
  pit <- pt(sweep(zt, 2, k, "/"), rep(v, each = n_train))
  g <- qnorm(pmin(pmax(pit, 1e-10), 1 - 1e-10))
  R <- .9 * cor(g) + .1 * diag(length(syms)); C <- chol(R)
  dates <- sort(unique(rows$date)); grid <- dates[seq(1, length(dates), by = 40)]   # deviation v3-2
  models <- c("M0", "M1", "M3", "J1", "J3", "J5"); xiv <- xi$xi[match(syms, xi$symbol)]
  tail_summary <- function(x, alpha) { m <- round(length(x) * alpha); s <- sort(x, partial = m)[seq_len(m)]; c(q = max(s), es = mean(s)) }
  fz <- function(q, e, a, alpha) pmax(q - a, 0) / (-alpha * e) + q / e + log(-e) - 1
  out_rows <- list(); chunks <- list()
  for (d in as.list(grid)) {
    p <- rows[date == d][match(paste(rep(models, each = length(syms)), syms), paste(model, symbol))]
    actual <- mean(100 * expm1(b$y[n_train + which(dates == d), jj] / 100))
    for (bank in 1:2) {
      set.seed(77001 + 31L * (as.integer(d) %% 100000L) + bank)
      ys <- array(NA_real_, c(5000, 8, length(models)))
      for (ch in 1:8) {
        U <- pnorm(matrix(rnorm(5000 * length(syms)), 5000) %*% C); U <- pmin(pmax(U, 1e-12), 1 - 1e-12)
        for (m in seq_along(models)) {
          q <- p[model == models[m]]
          e <- switch(models[m], M0 = qnorm(U),
                      J5 = matrix(qskt(as.vector(U), rep(q$nu, each = 5000), rep(xiv, each = 5000)), 5000),
                      qt(U, rep(q$nu, each = 5000)) * rep(sqrt((q$nu - 2) / q$nu), each = 5000))
          r <- sweep(sweep(e, 2, q$sigma, "*"), 2, q$mu, "+")
          ys[, ch, m] <- rowMeans(100 * expm1(r / 100))
        }
      }
      for (alpha in c(.025, .01)) for (m in seq_along(models)) {
        ct <- apply(ys[, , m], 2, tail_summary, alpha = alpha); pooled <- tail_summary(as.vector(ys[, , m]), alpha)
        out_rows[[length(out_rows) + 1L]] <- data.table(year = year, date = d, bank = bank, alpha = alpha, model = models[m],
          stocks = length(syms), actual = actual, VaR = -pooled[1], ES = -pooled[2], FZ0 = fz(pooled[1], pooled[2], actual, alpha),
          VaR_SE = sd(ct[1, ]) / sqrt(8), ES_SE = sd(ct[2, ]) / sqrt(8), hit = actual <= pooled[1])
        chunks[[length(chunks) + 1L]] <- data.table(date = d, bank = bank, alpha = alpha, model = models[m], chunk = 1:8,
          FZ0 = fz(ct[1, ], ct[2, ], actual, alpha))
      }
    }
  }
  atomic_save(list(forecasts = rbindlist(out_rows), chunks = rbindlist(chunks), symbols = syms,
                   seconds = unname(proc.time()[3] - t0)), path)
  cat(year, "portfolio dates", length(grid), "stocks", length(syms), "sec", round(proc.time()[3] - t0, 1), "\n")
}

switch(arg[1], joint = stage_joint(year), pooled = stage_pooled(year), lstm = stage_lstm(year), portfolio = stage_portfolio(year), stop("unknown mode"))
