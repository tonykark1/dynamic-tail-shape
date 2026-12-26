# Option-implied density worker (expansion/PROTOCOL-impdens.md). Run from the repository root.
#   Rscript --vanilla expansion/worker_impdens.R YEAR   -> expansion/impdens/stage[-lag2]/impdens-YEAR.rds (gitignored)
# Env: IMPD_LAG (1 primary, 2 sensitivity), IMPD_NSYM (smoke: first n stocks only), IMPD_OUT (output dir override).
source("R/shape.R"); source("expansion/ivrv.R"); source("expansion/impdens.R")
out <- Sys.getenv("EXP_OUT", "expansion/long-v1"); LAG <- as.integer(Sys.getenv("IMPD_LAG", "1"))
res <- Sys.getenv("IMPD_OUT", if (LAG == 1L) "expansion/impdens/stage" else "expansion/impdens/stage-lag2")
n_train <- 1000L; year <- as.integer(commandArgs(TRUE)[1])
path <- file.path(res, sprintf("impdens-%d.rds", year)); if (file.exists(path)) quit("no")
t0 <- proc.time()[3]
b <- readRDS(file.path(out, "stageA2", sprintf("origin-%d-gjr.rds", year)))
ex <- fread(file.path(out, "excluded-stock-origins.csv")); drop <- b$symbols %in% ex$symbol[ex$year == year]
P <- impdens_panel(); keep <- !drop & b$symbols %in% unique(P$symbol)
nsym <- as.integer(Sys.getenv("IMPD_NSYM", "0")); if (nsym > 0) keep <- keep & cumsum(keep) <= nsym
b$symbols <- b$symbols[keep]; b$y <- b$y[, keep, drop = FALSE]; b$mu <- b$mu[keep]; b$sigma <- b$sigma[, keep, drop = FALSE]
w <- fread(file.path(out, "returns-wide.csv"), select = 1L); k0 <- match(as.IDate(b$dates[1]), as.IDate(w[[1]]))
dates <- as.IDate(w[[1]])[(k0 - n_train):(k0 + length(b$dates) - 1L)]
stopifnot(length(dates) == nrow(b$y), !anyNA(dates))
n <- nrow(b$y); p <- ncol(b$y); train <- seq_len(n_train); targets <- (n_train + 1L):n
mu <- matrix(b$mu, n, p, byrow = TRUE); sig <- b$sigma; z <- (b$y - mu) / sig
shift <- function(M, k, fill) if (k <= 0) M else rbind(matrix(fill, k, ncol(M)), M[seq_len(nrow(M) - k), , drop = FALSE])

A <- ivrv_align(P, dates, b$symbols); IV <- shift(A$IV, LAG - 1L, NA)          # quote usable at row i (close of row i date)
Bq <- ivrv_align(P[, .(symbol, date, dte = seq_len(.N), atm = bf25_rel), by = symbol][, .(symbol, date, dte, atm)], dates, b$symbols)$IV   # rising dte disables the IV-crush step, which is meaningless for bf
Bq <- shift(Bq, LAG - 1L, NA)

# V1 (IV/RV), as in worker_ivrv.R
X <- ivrv_x(b$y, IV); xbar <- mean(X[train, ], na.rm = TRUE); Xc <- X - xbar; Xc[is.na(Xc)] <- 0
Xlag <- rbind(0, Xc[-n, , drop = FALSE]); sc1 <- fit_scale(z[train, , drop = FALSE], Xlag[train, , drop = FALSE]); m1 <- exp(sc1$theta * Xlag)
# V2: d_i = log(100 IV_{i-1} / sqrt(252)) - log sigma_i
IVl <- rbind(NA, IV[-n, , drop = FALSE]); D <- log(100 * IVl / sqrt(252)) - log(sig); known <- is.finite(D); D[!known] <- 0
v2 <- fit_v2(z[train, , drop = FALSE], D[train, , drop = FALSE], known[train, , drop = FALSE])
m2 <- v2_mult(D, known, v2$kappa, v2$theta); z2 <- z / m2; s2 <- sig * m2
# smile covariate (row i quote drives row i + 1 inside gasx)
SB <- smile_x(Bq, train)
v <- constant(z[train, , drop = FALSE]); base <- eta(v); ab <- fitgas(z[train, , drop = FALSE], base)
base2 <- eta(v2$nu); ab2 <- fitgas(z2[train, , drop = FALSE], base2)
cB <- fit_gasx(z2[train, , drop = FALSE], base2, SB$x[train, , drop = FALSE], ab2, fixed_ab = TRUE)[["c"]]
c1B <- fit_gasx(z[train, , drop = FALSE], base, SB$x[train, , drop = FALSE], ab, fixed_ab = TRUE)[["c"]]

models <- list(
  M1 = list(z = z, s = sig, v = matrix(v, n, p, byrow = TRUE)),
  M3 = list(z = z, s = sig, v = gas(z, base, ab[1], ab[2])),
  V1 = list(z = z / m1, s = sig * m1, v = matrix(sc1$nu, n, p, byrow = TRUE)),
  V2 = list(z = z2, s = s2, v = matrix(v2$nu, n, p, byrow = TRUE)),
  V2G = list(z = z2, s = s2, v = gas(z2, base2, ab2[1], ab2[2])),
  V2B = list(z = z2, s = s2, v = gasx(z2, base2, 0, 0, cB, SB$x)),
  M1B = list(z = z, s = sig, v = gasx(z, base, 0, 0, c1B, SB$x)))
rows <- rbindlist(lapply(names(models), function(k) { q <- models[[k]]
  r <- as.data.table(evaluate(q$z, mu, q$s, q$v, targets))[, .(i, asset, log_density, fz975, fz99, hit99)]
  r[, model := k] }))
rows[, `:=`(date = b$dates[i - n_train], symbol = b$symbols[asset], has_iv = known[cbind(i, asset)], year = year)][, c("i", "asset") := NULL]
fits <- data.table(year = year, lag = LAG, stocks = p, A = ab[1], B = ab[2], theta_v1 = sc1$theta,
  kappa_v2 = v2$kappa, theta_v2 = v2$theta, conv_v2 = v2$conv, A2 = ab2[1], B2 = ab2[2], c_v2b = cB, c_m1b = c1B,
  smile_sd = SB$sd, iv_cover_train = mean(known[train, ]), iv_cover_test = mean(known[targets, ]),
  seconds = unname(proc.time()[3] - t0))
dir.create(res, recursive = TRUE, showWarnings = FALSE); tmp <- paste0(path, ".partial-", Sys.getpid())
saveRDS(list(rows = rows, fits = fits), tmp); stopifnot(file.rename(tmp, path))
print(fits)
