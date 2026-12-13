# IV/RV worker (expansion/PROTOCOL-ivrv.md). Run from the repository root.
#   Rscript --vanilla expansion/worker_ivrv.R YEAR      -> expansion/ivrv/stage/ivrv-YEAR.rds (gitignored)
source("R/shape.R"); source("expansion/ivrv.R")
out <- Sys.getenv("EXP_OUT", "expansion/long-v1"); res <- Sys.getenv("IVRV_OUT", "expansion/ivrv/stage")
n_train <- 1000L; year <- as.integer(commandArgs(TRUE)[1])
path <- file.path(res, sprintf("ivrv-%d.rds", year)); if (file.exists(path)) quit("no")
t0 <- proc.time()[3]
b <- readRDS(file.path(out, "stageA2", sprintf("origin-%d-gjr.rds", year)))
ex <- fread(file.path(out, "excluded-stock-origins.csv")); drop <- b$symbols %in% ex$symbol[ex$year == year]
P <- ivrv_panel(); keep <- !drop & b$symbols %in% unique(P$symbol)
b$symbols <- b$symbols[keep]; b$y <- b$y[, keep, drop = FALSE]; b$mu <- b$mu[keep]; b$sigma <- b$sigma[, keep, drop = FALSE]
w <- fread(file.path(out, "returns-wide.csv"), select = 1L); k0 <- match(as.IDate(b$dates[1]), as.IDate(w[[1]]))
dates <- as.IDate(w[[1]])[(k0 - n_train):(k0 + length(b$dates) - 1L)]
stopifnot(length(dates) == nrow(b$y), !anyNA(dates))
n <- nrow(b$y); p <- ncol(b$y); train <- seq_len(n_train); targets <- (n_train + 1L):n
mu <- matrix(b$mu, n, p, byrow = TRUE); sig <- b$sigma; z <- (b$y - mu) / sig
A <- ivrv_align(P, dates, b$symbols); X <- ivrv_x(b$y, A$IV)
xbar <- mean(X[train, ], na.rm = TRUE); cover <- mean(!is.na(X[train, ])); cover_test <- mean(!is.na(X[targets, ]))
Xc <- X - xbar; Xc[is.na(Xc)] <- 0                       # centred at the pooled training mean; unknown -> 0 (no information)
LAG <- as.integer(Sys.getenv("IVRV_LAG", "1"))          # post-hoc timing check: LAG = 2 uses x_{t-1} to drive day t+1
if (LAG > 1L) Xc <- rbind(matrix(0, LAG - 1L, p), Xc[seq_len(n - LAG + 1L), , drop = FALSE])
Xlag <- rbind(0, Xc[-n, , drop = FALSE])                # x_{t-1} for the scale driver on day t
v <- constant(z[train, , drop = FALSE]); base <- eta(v)
ab <- fitgas(z[train, , drop = FALSE], base)
px <- fit_gasx(z[train, , drop = FALSE], base, Xc[train, , drop = FALSE], ab)
p1 <- fit_gasx(z[train, , drop = FALSE], base, Xc[train, , drop = FALSE], ab, fixed_ab = TRUE)
sc <- fit_scale(z[train, , drop = FALSE], Xlag[train, , drop = FALSE])
m <- exp(sc$theta * Xlag)
models <- list(M1 = list(z = z, s = sig, v = matrix(v, n, p, byrow = TRUE)),
  M3 = list(z = z, s = sig, v = gas(z, base, ab[1], ab[2])),
  M1X = list(z = z, s = sig, v = gasx(z, base, 0, 0, p1[["c"]], Xc)),
  M3X = list(z = z, s = sig, v = gasx(z, base, px[["a"]], px[["b"]], px[["c"]], Xc)),
  V1 = list(z = z / m, s = sig * m, v = matrix(sc$nu, n, p, byrow = TRUE)))
rows <- rbindlist(lapply(names(models), function(k) { q <- models[[k]]
  r <- as.data.table(evaluate(q$z, mu, q$s, q$v, targets))[, .(i, asset, log_density, fz975, fz99, hit975, hit99)]
  r[, model := k] }))
rows[, `:=`(date = b$dates[i - n_train], symbol = b$symbols[asset], event = A$EV[cbind(i, asset)],
  has_iv = !is.na(X[cbind(i - 1L, asset)]), year = year)][, c("i", "asset") := NULL]
fits <- data.table(year = year, stocks = p, A = ab[1], B = ab[2], a_x = px[["a"]], b_x = px[["b"]], c_x = px[["c"]],
  c_1x = p1[["c"]], theta = sc$theta, xbar = xbar, iv_cover_train = cover, iv_cover_test = cover_test,
  event_share_test = mean(A$EV[targets, ]), seconds = unname(proc.time()[3] - t0))
dir.create(res, recursive = TRUE, showWarnings = FALSE); tmp <- paste0(path, ".partial-", Sys.getpid())
saveRDS(list(rows = rows, fits = fits), tmp); stopifnot(file.rename(tmp, path))
print(fits)
