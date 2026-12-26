# PROTOCOL-range.md worker: Rscript --vanilla expansion/worker_range.R PANEL YEAR -> expansion/range/stage/PANEL-YEAR.rds (gitignored)
source("R/shape.R"); source("expansion/calib.R"); source("expansion/tailfix.R"); source("expansion/ivrv.R"); source("expansion/impdens.R"); source("expansion/garchx.R"); source("expansion/range.R")
a <- commandArgs(TRUE); panel <- a[1]; year <- as.integer(a[2]); nsym <- as.integer(Sys.getenv("RG_NSYM", "0")); res <- Sys.getenv("RG_OUT", "expansion/range/stage")
path <- file.path(res, sprintf("%s-%d.rds", panel, year)); if (file.exists(path)) quit("no")
t0 <- proc.time()[3]; o <- range_origin(panel, year, nsym); tr <- o$train; C <- gjr_start(o); nu0 <- constant(o$z[tr, , drop = FALSE])
FM <- function(v) matrix(v, o$n, o$p, byrow = TRUE)

# stored M1 and M3 must be reproduced before anything new is fitted
b0 <- eta(nu0); sb <- as.data.table(readRDS(file.path(o$out, "stageB", sprintf("score-%d-gjr.rds", year)))$rows)[model %in% c("M1", "M3") & symbol %in% o$symbols]
ab0 <- readRDS(file.path(o$out, "stageB", sprintf("score-%d-gjr.rds", year)))$ab
sc <- function(z, s, v, name) as.data.table(evaluate(z, o$mu, s, v, o$targets))[, .(date = o$test_dates[i - 1000L], symbol = o$symbols[asset], log_density, fz975, fz99, hit99, model = name)]
rows <- rbind(sc(o$z, o$sig, FM(nu0), "M1"), sc(o$z, o$sig, gas(o$z, b0, ab0[1], ab0[2]), "M3"))
x <- merge(rows, sb[, .(date, symbol, model, b = log_density, b9 = fz99)], by = c("date", "symbol", "model"))
stopifnot(nrow(x) == nrow(rows), nrow(x) == nrow(sb), max(abs(x$log_density - x$b)) < 1e-6, max(abs(x$fz99 - x$b9)) < 1e-4)

G <- lapply(seq_len(o$p), function(j) tryCatch(fit_rx(o$e[, j], o$PK[, j], tr, C[j, ], nu0[j], o$sig[1, j]^2),
  error = function(err) stop(panel, " ", year, " ", o$symbols[j], ": ", conditionMessage(err))))
srx <- vapply(G, `[[`, numeric(o$n), "sigma"); nrx <- vapply(G, `[[`, 0., "nu")
D <- .5 * log(lag_rows(mean5(o$PK))) - log(o$sig); known <- is.finite(D); D[!known] <- 0
f <- fit_v2(o$z[tr, , drop = FALSE], D[tr, , drop = FALSE], known[tr, , drop = FALSE]); srb <- o$sig * v2_mult(D, known, f$kappa, f$theta)
stopifnot(all(is.finite(srx)), all(srx > 0), all(is.finite(srb)), all(srb > 0))

fit <- list(); add <- function(s, v, name) { z <- o$e / s; base <- eta(v); ab <- fitgas(z[tr, , drop = FALSE], base); g <- gas(z, base, ab[1], ab[2])
  fit[[paste0("A_", name)]] <<- ab[1]; fit[[paste0("B_", name)]] <<- ab[2]; rbind(sc(z, s, FM(v), name), sc(z, s, g, paste0(name, "G"))) }
off <- function(z, s, v, name) { c1 <- fit_offset(z[tr, , drop = FALSE], FM(eta(v))[tr, , drop = FALSE]); fit[[paste0("offset_", name)]] <<- c1[["offset"]]; fit[[paste0("edge_", name)]] <<- c1[["edge"]]
  sc(z, s, shape(FM(eta(v)) + c1[["offset"]]), name) }
rows <- rbind(rows, add(srx, nrx, "RX"), add(srb, f$nu, "RB"), off(o$z, o$sig, nu0, "M1c"), off(o$e / srx, srx, nrx, "RXc"))
stopifnot(!anyNA(rows), uniqueN(rows$model) == 8L)
rows[, `:=`(panel = panel, year = year)]; q <- srx[o$targets, ] / o$sig[o$targets, ]; two <- vapply(G, `[[`, TRUE, "two")
P1 <- vapply(G, `[[`, numeric(5), "p1")
nll <- function(z, s, v) -mean(lf(z[tr, ], FM(v)[tr, ]) - log(s[tr, ]))
fits <- data.table(panel = panel, year = year, stocks = o$p, known_train = mean(is.finite(o$PK[tr, ])), rx_two = sum(two), rx_nonconv = sum(vapply(G, `[[`, 0L, "conv") != 0L),
  rx_alpha = median(P1[2, two]), rx_beta = median(P1[4, two]), rx_d = median(P1[5, two]), rx_d_zero = mean(P1[5, two] < 1e-6), rb_kappa = f$kappa, rb_theta = f$theta, rb_conv = f$conv, A_M3 = ab0[1], B_M3 = ab0[2], as.data.table(fit),
  train_nll_M1 = nll(o$z, o$sig, nu0), train_nll_RX = nll(o$e / srx, srx, nrx), train_nll_RB = nll(o$e / srb, srb, f$nu), min_ratio = min(q), max_ratio = max(q), seconds = unname(proc.time()[3] - t0))
dir.create(res, recursive = TRUE, showWarnings = FALSE); tmp <- paste0(path, ".partial-", Sys.getpid())
saveRDS(list(rows = rows, fits = fits), tmp); stopifnot(file.rename(tmp, path)); print(t(fits))
