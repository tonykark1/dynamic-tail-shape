# Post hoc repair of V2R (PROTOCOL-garchx.md, repair 1): Rscript --vanilla expansion/worker_v2r.R YEAR -> expansion/garchx/stage-v2r/v2r-YEAR.rds
source("R/shape.R"); source("expansion/ivrv.R"); source("expansion/impdens.R"); source("expansion/garchx.R")
year <- as.integer(commandArgs(TRUE)[1]); res <- "expansion/garchx/stage-v2r"; path <- file.path(res, sprintf("v2r-%d.rds", year)); if (file.exists(path)) quit("no")
o <- iv_origin(year, 1L); tr <- o$train; C <- gjr_coef(o$symbols, year); s0 <- readRDS(sprintf("expansion/impdens/stage/impdens-%d.rds", year))$fits
nu <- constant(o$z[tr, , drop = FALSE]); k <- s0$kappa_v2; th <- s0$theta_v2; cf <- C; trace <- list(); prev <- Inf
for (round in 1:15) {   # alternate until the pooled training likelihood stops improving
  R <- lapply(seq_len(o$p), function(j) fit_v2r2(o$e[tr, j], o$v[tr, j], o$known[tr, j], cf[j, ], nu[j], o$sig[1, j]^2, k, th))
  cf <- t(vapply(R, function(r) r$p[1:4], numeric(4)))
  sr <- sqrt(vapply(seq_len(o$p), function(j) gx_path(o$e[, j], o$v[, j], o$known[, j], R[[j]]$p, R[[j]]$p, o$sig[1, j]^2), numeric(o$n)))
  D <- .5 * log(o$v) - log(sr); D[!o$known] <- 0
  f <- fit_v2((o$e / sr)[tr, , drop = FALSE], D[tr, , drop = FALSE], o$known[tr, , drop = FALSE]); k <- f$kappa; th <- f$theta; nu <- f$nu
  s <- sr * v2_mult(D, o$known, k, th); z <- o$e / s; nll <- -mean(lf(z[tr, ], matrix(nu, 1000L, o$p, byrow = TRUE)) - log(s[tr, ]))
  trace[[round]] <- data.table(year, round, kappa = k, theta = th, train_nll = nll, nonconv = sum(vapply(R, `[[`, 0L, "conv") != 0L), at_bound = sum(vapply(R, function(r) persist(r$p), 0.) > .9998)); print(trace[[round]])
  if (prev - nll < 1e-6) break; prev <- nll
}
base <- eta(nu); ab <- fitgas(z[tr, , drop = FALSE], base); M <- list(V2S = matrix(nu, o$n, o$p, byrow = TRUE), V2SG = gas(z, base, ab[1], ab[2]))
rows <- rbindlist(lapply(names(M), function(m) as.data.table(evaluate(z, o$mu, s, M[[m]], o$targets))[, .(date = o$test_dates[i - 1000L], symbol = o$symbols[asset], log_density, fz975, fz99, hit99, model = m, year = year)])); stopifnot(!anyNA(rows))
dir.create(res, showWarnings = FALSE); tmp <- paste0(path, ".partial-", Sys.getpid()); saveRDS(list(rows = rows, trace = rbindlist(trace), ab = ab), tmp); stopifnot(file.rename(tmp, path))
