# Refitted GARCH-X worker (expansion/PROTOCOL-garchx.md, Part A). Run from the repository root.
#   Rscript --vanilla expansion/worker_garchx.R YEAR   -> expansion/garchx/stage[-lag2]/garchx-YEAR.rds (gitignored)
# Env: GX_LAG (1 primary, 2 sensitivity), GX_NSYM (smoke: first n stocks), GX_OUT (output dir override).
source("R/shape.R"); source("expansion/ivrv.R"); source("expansion/impdens.R"); source("expansion/garchx.R")
year <- as.integer(commandArgs(TRUE)[1]); LAG <- as.integer(Sys.getenv("GX_LAG", "1")); nsym <- as.integer(Sys.getenv("GX_NSYM", "0"))
res <- Sys.getenv("GX_OUT", if (LAG == 1L) "expansion/garchx/stage" else "expansion/garchx/stage-lag2")
path <- file.path(res, sprintf("garchx-%d.rds", year)); if (file.exists(path)) quit("no")
t0 <- proc.time()[3]; o <- iv_origin(year, LAG, nsym); tr <- o$train; C <- gjr_coef(o$symbols, year)
s0 <- readRDS(file.path("expansion/impdens", if (LAG == 1L) "stage" else "stage-lag2", sprintf("impdens-%d.rds", year)))$fits
stopifnot(s0$lag == LAG); nu0 <- constant(o$z[tr, , drop = FALSE])

# GX: per-stock additive GARCH-X
G <- lapply(seq_len(o$p), function(j) fit_gx(o$e[tr, j], o$v[tr, j], o$known[tr, j], C[j, ], nu0[j], o$sig[1, j]^2))
sgx <- sqrt(vapply(seq_len(o$p), function(j) gx_path(o$e[, j], o$v[, j], o$known[, j], G[[j]]$p0, G[[j]]$p1, o$sig[1, j]^2), numeric(o$n)))
vgx <- vapply(G, `[[`, 0., "nu"); cat("GX", round(proc.time()[3] - t0), "s\n")

# V2R: two rounds of per-stock coefficients given pooled (kappa, theta), then (kappa, theta) given the coefficients
k <- s0$kappa_v2; th <- s0$theta_v2; cf <- C; nu <- nu0
for (round in 1:2) {
  R <- lapply(seq_len(o$p), function(j) fit_v2r1(o$e[tr, j], o$v[tr, j], o$known[tr, j], cf[j, ], nu[j], o$sig[1, j]^2, k, th))
  cf <- t(vapply(R, function(r) r$p[1:4], numeric(4))); nu <- vapply(R, `[[`, 0., "nu")
  sr <- sqrt(vapply(seq_len(o$p), function(j) gx_path(o$e[, j], o$v[, j], o$known[, j], R[[j]]$p, R[[j]]$p, o$sig[1, j]^2), numeric(o$n)))
  D <- .5 * log(o$v) - log(sr); D[!o$known] <- 0
  f <- fit_v2((o$e / sr)[tr, , drop = FALSE], D[tr, , drop = FALSE], o$known[tr, , drop = FALSE]); k <- f$kappa; th <- f$theta; nu <- f$nu
}
sv <- sr * v2_mult(D, o$known, k, th); cat("V2R", round(proc.time()[3] - t0), "s\n")
stopifnot(all(is.finite(sgx)), all(sgx > 0), all(is.finite(sv)), all(sv > 0))

mk <- function(s, v) { z <- o$e / s; base <- eta(v); ab <- fitgas(z[tr, , drop = FALSE], base)
  list(z = z, s = s, fixed = matrix(v, o$n, o$p, byrow = TRUE), gas = gas(z, base, ab[1], ab[2]), ab = ab) }
A <- mk(sgx, vgx); B <- mk(sv, nu)
sc <- function(q, v, name) as.data.table(evaluate(q$z, o$mu, q$s, v, o$targets))[, .(i, asset, log_density, fz975, fz99, hit99)][, model := name]
rows <- rbind(sc(A, A$fixed, "GX"), sc(A, A$gas, "GXG"), sc(B, B$fixed, "V2R"), sc(B, B$gas, "V2RG"))
stopifnot(!anyNA(rows))
rows[, `:=`(date = o$test_dates[i - 1000L], symbol = o$symbols[asset], year = year)][, c("i", "asset") := NULL]
two <- vapply(G, `[[`, TRUE, "two"); p1 <- t(vapply(G, `[[`, numeric(5), "p1"))[two, , drop = FALSE]
fits <- data.table(year = year, lag = LAG, stocks = o$p, gx_two_regime = sum(two), gx_free_noquote = sum(vapply(G, `[[`, TRUE, "free0")), gx_nonconv = sum(vapply(G, `[[`, 0L, "conv") != 0L),
  gx_beta_known = median(p1[, 4]), gx_d_known = median(p1[, 5]), gx_d_zero = mean(p1[, 5] < 1e-6), gx_nu = median(vgx),
  v2r_kappa = k, v2r_theta = th, v2r_nonconv = sum(vapply(R, `[[`, 0L, "conv") != 0L), v2_theta = s0$theta_v2,
  A_gx = A$ab[1], B_gx = A$ab[2], A_v2r = B$ab[1], B_v2r = B$ab[2],
  train_nll_gjr = -mean(lf(o$z[tr, ], matrix(nu0, 1000L, o$p, byrow = TRUE)) - log(o$sig[tr, ])),
  train_nll_gx = -mean(lf(A$z[tr, ], A$fixed[tr, ]) - log(A$s[tr, ])), train_nll_v2r = -mean(lf(B$z[tr, ], B$fixed[tr, ]) - log(B$s[tr, ])),
  max_sigma_ratio = max(sgx[o$targets, ] / o$sig[o$targets, ]), min_sigma_ratio = min(sgx[o$targets, ] / o$sig[o$targets, ]),
  seconds = unname(proc.time()[3] - t0))
dir.create(res, recursive = TRUE, showWarnings = FALSE); tmp <- paste0(path, ".partial-", Sys.getpid())
saveRDS(list(rows = rows, fits = fits), tmp); stopifnot(file.rename(tmp, path)); print(t(fits))
