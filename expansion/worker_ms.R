# PROTOCOL-msgarch.md worker: Rscript --vanilla expansion/worker_ms.R PANEL YEAR -> expansion/msgarch/stage/PANEL-YEAR.rds (gitignored)
source("R/shape.R"); source("expansion/calib.R"); source("expansion/tailfix.R"); source("expansion/ivrv.R"); source("expansion/impdens.R"); source("expansion/garchx.R"); source("expansion/range.R"); source("expansion/ms.R"); setDTthreads(1)
a <- commandArgs(TRUE); panel <- a[1]; year <- as.integer(a[2]); nsym <- as.integer(Sys.getenv("MS_NSYM", "0")); res <- Sys.getenv("MS_OUT", "expansion/msgarch/stage")
path <- file.path(res, sprintf("%s-%d.rds", panel, year)); if (file.exists(path)) quit("no")
t0 <- proc.time()[3]; o <- range_origin(panel, year, nsym); dt <- o$test_dates[o$targets - length(o$train)]
one <- function(j) { e <- o$e[, j]; f <- ms_fit(e[o$train]); if (is.null(f)) return(list(bad = "fit"))
  r <- tryCatch(rbindlist(lapply(names(f), function(k) cbind(ms_score(e, o$mu[1, j], ms_path(k, f[[k]]$par, e), o$targets), data.table(date = dt, symbol = o$symbols[j], model = k)))), error = function(err) conditionMessage(err))
  if (is.character(r)) return(list(bad = r)); if (!all(is.finite(as.matrix(r[, .(log_density, fz975, fz99)])))) return(list(bad = "not finite"))
  g <- function(k, x) f[[k]]$par[[x]]
  list(rows = r, fit = data.table(symbol = o$symbols[j], ll_M1 = sum((lf(o$z[o$train, j], rep(nu0[j], length(o$train))) - log(o$sig[o$train, j]))[-1]), ll_SR = f$SR$ll, ll_MS = f$MS$ll, ll_MSN = f$MSN$ll, start_MS = f$MS$start, start_MSN = f$MSN$start,
    failed = f$SR$failed + f$MS$failed + f$MSN$failed, nu_SR = g("SR", "nu_1"), nu_MS = g("MS", "nu_1"), nu1 = g("MSN", "nu_1"), nu2 = g("MSN", "nu_2"), p11 = g("MS", "P_1_1"), p21 = g("MS", "P_2_1"))) }
nu0 <- constant(o$z[o$train, , drop = FALSE]); L <- lapply(seq_len(o$p), one); bad <- vapply(L, function(x) !is.null(x$bad), TRUE)
drop <- if (any(bad)) data.table(panel = panel, year = year, symbol = o$symbols[bad], reason = vapply(L[bad], `[[`, "", "bad"))
rows <- rbindlist(lapply(L[!bad], `[[`, "rows")); fits <- rbindlist(lapply(L[!bad], `[[`, "fit"))[, `:=`(panel = panel, year = year)]
old <- as.data.table(readRDS(sprintf("expansion/range/stage/%s-%d.rds", panel, year))$rows)[model %in% c("M1", "M3", "RX") & symbol %in% fits$symbol, .(log_density, fz975, fz99, hit99, date, symbol, model)]
rows[, date := as.character(date)]; old[, date := as.character(date)]; rows <- rbind(rows, old)
stopifnot(!anyNA(rows), rows[, .N, by = .(date, symbol)][, all(N == 6L)], !anyDuplicated(rows[, .(date, symbol, model)]))
rows[, `:=`(panel = panel, year = year)]; dir.create(res, recursive = TRUE, showWarnings = FALSE); tmp <- paste0(path, ".partial-", Sys.getpid())
saveRDS(list(rows = rows, fits = fits, dropped = drop), tmp); stopifnot(file.rename(tmp, path)); cat(nrow(fits), "stocks,", sum(bad), "dropped,", round(proc.time()[3] - t0), "s\n")
