# Expansion v2 worker. Run from the repository root.
#   Rscript --vanilla expansion/worker.R vol SYMBOL [SYMBOL ...]   stage A: volatility fits per stock and origin
#   Rscript --vanilla expansion/worker.R collect                   stage A2: bundle stage A by origin
#   Rscript --vanilla expansion/worker.R score YEAR FILTER         stage B: shape models and scoring
suppressPackageStartupMessages(library(data.table))
source("R/shape.R")
out <- Sys.getenv("EXP_OUT", "expansion/long-v1")
years <- as.integer(Sys.getenv("EXP_YEAR_MIN", "1995")):2026   # v4 sets EXP_YEAR_MIN
n_train <- 1000L
arg <- commandArgs(TRUE)

atomic_save <- function(x, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  tmp <- paste0(path, ".partial-", Sys.getpid()); saveRDS(x, tmp)
  if (!file.rename(tmp, path)) stop("rename failed: ", path)
}

plain <- function(gz) {   # fread cannot read .gz without R.utils; decompress once with base R
  csv <- sub("[.]gz$", "", gz)
  if (!file.exists(csv)) {
    tmp <- paste0(csv, ".partial-", Sys.getpid()); con <- gzfile(gz, "rb"); dst <- file(tmp, "wb")
    repeat { b <- readBin(con, "raw", 1e7); if (!length(b)) break; writeBin(b, dst) }
    close(con); close(dst)
    if (!file.exists(csv)) file.rename(tmp, csv) else unlink(tmp)
  }
  csv
}
load_panel <- function(cols = NULL) {
  sel <- if (is.null(cols)) NULL else c("date", cols)
  r <- fread(plain(file.path(out, "returns-wide.csv.gz")), select = sel)
  f <- fread(plain(file.path(out, "adjflag-wide.csv.gz")), select = sel)
  stopifnot(identical(r$date, f$date))
  list(dates = as.Date(r$date), y = as.matrix(r[, -1]), flag = as.matrix(f[, -1]))
}

windows <- function(dates) lapply(years, function(Y) {
  test <- which(format(dates, "%Y") == Y)
  if (!length(test) || test[1] <= n_train + 1L) return(NULL)   # row 1 has no return
  list(year = Y, train = (test[1] - n_train):(test[1] - 1L), test = test)
})

gjr <- function(x) {   # same specification and admissibility rules as R/run.R
  spec <- rugarch::ugarchspec(variance.model = list(model = "gjrGARCH", garchOrder = c(1, 1)),
    mean.model = list(armaOrder = c(0, 0), include.mean = TRUE), distribution.model = "std")
  for (solver in c("solnp", "nlminb")) {
    f <- tryCatch(suppressWarnings(rugarch::ugarchfit(spec, x, solver = solver)), error = function(e) NULL)
    if (!is.null(f) && f@fit$convergence == 0) {
      c <- rugarch::coef(f); g <- c[["gamma1"]]
      if (all(is.finite(c)) && c[["omega"]] > 0 && min(c[["alpha1"]], c[["alpha1"]] + g, c[["beta1"]]) >= 0 &&
          c[["alpha1"]] + g / 2 + c[["beta1"]] < 1)
        return(list(coef = c, sigma = as.numeric(rugarch::sigma(f)), solver = solver))
    }
  }
  NULL
}

stage_vol <- function(symbols) {
  for (s in symbols) {
    path <- file.path(out, "stageA", paste0(s, ".rds"))
    if (file.exists(path)) next
    t0 <- proc.time()[3]
    p <- load_panel(s); y <- p$y[, 1]; flag <- p$flag[, 1]
    res <- lapply(Filter(Negate(is.null), windows(p$dates)), function(w) {
      span <- c(w$train, w$test)
      rec <- list(year = w$year, eligible = FALSE, reason = "", gjr = NULL, ewma = NULL,
                  bigmove = any(abs(y[span]) > 50, na.rm = TRUE))
      if (anyNA(y[span])) { rec$reason <- "incomplete history"; return(rec) }
      if (any(flag[span] == 1)) { rec$reason <- "adjustment flag"; return(rec) }
      rec$eligible <- TRUE
      x <- y[w$train]
      m <- mean(x); h <- var(x - m); s2 <- numeric(length(span)); e <- y[span] - m
      s2[1] <- h; for (i in 2:length(span)) s2[i] <- .94 * s2[i - 1] + .06 * e[i - 1]^2
      rec$ewma <- list(mu = m, sigma = sqrt(s2))
      f <- gjr(x)
      if (is.null(f)) { rec$reason <- "no admissible GJR fit"; return(rec) }
      c <- f$coef; g <- c[["gamma1"]]
      sig <- c(f$sigma, numeric(length(w$test))); h <- tail(f$sigma, 1)^2
      for (k in seq_along(w$test)) {
        i <- w$test[k]; e1 <- y[i - 1L] - c[["mu"]]
        h <- c[["omega"]] + (c[["alpha1"]] + g * (e1 < 0)) * e1^2 + c[["beta1"]] * h
        sig[n_train + k] <- sqrt(h)
      }
      stopifnot(all(is.finite(sig)), all(sig > 0))
      rec$gjr <- list(mu = c[["mu"]], sigma = sig, coef = c, solver = f$solver)
      rec
    })
    atomic_save(list(symbol = s, origins = res, seconds = unname(proc.time()[3] - t0)), path)
    cat(s, "origins", length(res), "eligible", sum(vapply(res, `[[`, TRUE, "eligible")),
        "sec", round(proc.time()[3] - t0, 1), "\n"); flush.console()
  }
}

stage_collect <- function() {
  files <- list.files(file.path(out, "stageA"), pattern = "[.]rds$", full.names = TRUE)
  A <- lapply(files, readRDS)
  p <- load_panel(); w_all <- Filter(Negate(is.null), windows(p$dates))
  tele <- rbindlist(lapply(A, function(a) rbindlist(lapply(a$origins, function(o) data.table(
    symbol = a$symbol, year = o$year, eligible = o$eligible, reason = o$reason,
    gjr_ok = !is.null(o$gjr), solver = if (is.null(o$gjr)) NA_character_ else o$gjr$solver, bigmove = o$bigmove)))))
  fwrite(tele, file.path(out, "origin-telemetry.csv"))
  for (w in w_all) {
    span <- c(w$train, w$test)
    for (filter in c("gjr", "ewma")) {
      keep <- Filter(function(a) { o <- Find(function(o) o$year == w$year, a$origins)
                                   !is.null(o) && !is.null(o[[filter]]) }, A)
      syms <- vapply(keep, `[[`, "", "symbol")
      pull <- function(field) sapply(keep, function(a) Find(function(o) o$year == w$year, a$origins)[[filter]][[field]])
      bundle <- list(year = w$year, filter = filter, symbols = syms, dates = p$dates[w$test],
                     y = p$y[span, syms, drop = FALSE], mu = pull("mu"), sigma = pull("sigma"),
                     bigmove = vapply(keep, function(a) Find(function(o) o$year == w$year, a$origins)$bigmove, TRUE))
      atomic_save(bundle, file.path(out, "stageA2", sprintf("origin-%d-%s.rds", w$year, filter)))
    }
    cat("collected", w$year, "\n"); flush.console()
  }
}

evt_forecast <- function(z, train, r) {   # port of R/evt.R onto one origin
  fit <- lapply(seq_len(ncol(z)), function(j) {
    loss <- -z[train, j]; u <- quantile(loss, .90, names = FALSE); excess <- loss[loss > u] - u
    nll <- function(p) { s <- exp(p[1]); k <- p[2]; w <- excess / s
      if (any(1 + k * w <= 0)) return(1e8)
      length(w) * log(s) + if (abs(k) < 1e-7) sum(w) else (1 + 1 / k) * sum(log1p(k * w)) }
    opt <- optim(c(log(mean(excess)), .1), nll, method = "L-BFGS-B", lower = c(-9, -.45), upper = c(5, .8))
    if (opt$convergence != 0 || opt$value >= 1e8) return(c(u = NA, s = NA, k = NA, mass = NA))
    c(u = u, s = exp(opt$par[1]), k = opt$par[2], mass = length(excess) / length(loss))
  })
  r$log_density <- NA_real_; r$pit <- NA_real_; r$nu <- NA_real_
  for (alpha in c(.025, .01)) {
    esq <- vapply(fit, function(f) { k <- f[["k"]]; s <- f[["s"]]; u <- f[["u"]]; t <- log(f[["mass"]] / alpha)
      q <- u + if (is.na(k)) NA else if (abs(k) < 1e-7) s * t else s * expm1(k * t) / k
      c(q, q + (s + k * (q - u)) / (1 - k)) }, numeric(2))
    q <- r$mu - r$sigma * esq[1, r$asset]; e <- r$mu - r$sigma * esq[2, r$asset]
    loss <- pmax(q - r$realized, 0); lab <- if (alpha == .01) "99" else "975"
    ok <- is.finite(e) & e < 0 & e < q
    r[[paste0("q", lab)]] <- q; r[[paste0("e", lab)]] <- e
    r[[paste0("hit", lab)]] <- r$realized <= q
    r[[paste0("idES", lab)]] <- e - q + loss / alpha
    fz <- rep(NA_real_, nrow(r)); fz[ok] <- loss[ok] / (-alpha * e[ok]) + q[ok] / e[ok] + log(-e[ok]) - 1
    r[[paste0("fz", lab)]] <- fz
  }
  r
}

stage_score <- function(year, filter) {
  path <- file.path(out, "stageB", sprintf("score-%d-%s.rds", year, filter))
  if (file.exists(path)) return(invisible(NULL))
  t0 <- proc.time()[3]
  b <- readRDS(file.path(out, "stageA2", sprintf("origin-%d-%s.rds", year, filter)))
  ex_file <- file.path(out, "excluded-stock-origins.csv")   # deviation 2: degenerate-forecast screen
  if (file.exists(ex_file)) {
    ex <- fread(ex_file)
    drop <- b$symbols %in% ex$symbol[ex$year == year]
    if (any(drop)) {
      b$symbols <- b$symbols[!drop]; b$y <- b$y[, !drop, drop = FALSE]; b$mu <- b$mu[!drop]
      b$sigma <- b$sigma[, !drop, drop = FALSE]; b$bigmove <- b$bigmove[!drop]
    }
  }
  n <- nrow(b$y); train <- seq_len(n_train); targets <- (n_train + 1L):n
  mu <- matrix(b$mu, n, length(b$mu), byrow = TRUE); sig <- b$sigma
  z <- (b$y - mu) / sig
  fit <- predictions_core(z, train, targets)
  keep <- c("i", "asset", "nu", "mu", "sigma", "realized", "log_density", "pit",
            "q975", "e975", "hit975", "fz975", "q99", "e99", "hit99", "fz99")
  rows <- rbindlist(lapply(names(fit$models), function(m) {
    r <- evaluate(z, mu, sig, fit$models[[m]], targets); r$model <- m; as.data.table(r)[, c(keep, "model"), with = FALSE]
  }))
  base <- as.data.table(evaluate(z, mu, sig, z * 0 + Inf, targets))
  rows <- rbind(rows, as.data.table(evt_forecast(z, train, as.data.frame(base)))[, c(keep), with = FALSE][, model := "M6"])
  rows[, `:=`(date = b$dates[i - n_train], symbol = b$symbols[asset], year = year, filter = filter)]
  rows[, c("i", "asset") := NULL]
  atomic_save(list(rows = rows, ab = fit$ab, symbols = b$symbols, bigmove = b$bigmove,
                   seconds = unname(proc.time()[3] - t0)), path)
  cat(year, filter, "stocks", length(b$symbols), "A", fit$ab[1], "B", fit$ab[2],
      "sec", round(proc.time()[3] - t0, 1), "\n")
}

predictions_core <- function(z, train, targets) {   # M0-M3 exactly as in R/shape.R predictions()
  v <- constant(z[train, , drop = FALSE]); b <- eta(v)
  ab <- fitgas(z[train, , drop = FALSE], b)
  cs <- matrix(rep(v, each = nrow(z)), nrow(z))
  list(models = list(M0 = cs * Inf, M1 = cs, M2 = roll(z, targets, 250), M3 = gas(z, b, ab[1], ab[2])), ab = ab)
}

switch(arg[1],
  vol = stage_vol(arg[-1]),
  collect = stage_collect(),
  score = stage_score(as.integer(arg[2]), arg[3]),
  stop("unknown mode"))
