# Post hoc check for PROTOCOL-msgarch.md: Rscript --vanilla expansion/report_ms_nested.R -> expansion/msgarch/nested-check.csv
# "nested": a fit whose training likelihood is below that of a model nested in it takes the forecasts of the nested model. "excluded": those stock-years are left out.
suppressPackageStartupMessages(library(data.table)); setDTthreads(4)
MET <- c("fz99", "fz975", "log_density"); files <- Sys.glob("expansion/msgarch/stage/*.rds"); stopifnot(length(files) == 420L)
L <- lapply(files, function(p) { x <- readRDS(p); r <- as.data.table(x$rows); f <- as.data.table(x$fits)
  a <- f[ll_SR - ll_MS > .01, symbol]; b <- f[pmax(ll_SR, ll_MS) - ll_MSN > .01, symbol]
  w <- dcast(r, date + symbol ~ model, value.var = MET); bad <- w$symbol %in% union(a, b); out <- list()
  for (m in MET) { g <- function(k) w[[paste(m, k, sep = "_")]]
    ms <- g("MS"); i <- w$symbol %in% a; ms[i] <- g("SR")[i]; msn <- g("MSN"); j <- w$symbol %in% b; msn[j] <- ms[j]
    out[[m]] <- data.table(date = w$date, metric = m, bad = bad, n = 1, M1 = g("M1"), MS = g("MS"), MSN = g("MSN"), MSr = ms, MSNr = msn) }
  list(d = rbindlist(out)[, lapply(.SD, sum), by = .(date, metric, bad)][, panel := x$rows$panel[1]], c = c(length(a), length(b), length(union(a, b)), nrow(f))) })
D <- rbindlist(lapply(L, `[[`, "d")); print(Reduce(`+`, lapply(L, `[[`, "c")))
crisis <- function(d) (d >= "2008-01-01" & d <= "2009-12-31") | (d >= "2020-02-01" & d <= "2020-12-31")
boot <- function(v, reps = 2000L, block = 20L) { n <- length(v); set.seed(20261201L); k <- ceiling(n / block)
  vapply(seq_len(reps), function(r) mean(v[((as.vector(outer(0:(block - 1L), sample.int(n, k, TRUE), "+")) - 1L) %% n + 1L)[seq_len(n)]]), 0.) }
R <- rbindlist(lapply(c("as fitted", "nested", "excluded"), function(ver) rbindlist(lapply(MET, function(m) rbindlist(lapply(list(c("MS", "M1"), c("MSN", "MS"), c("MSN", "M1")), function(k) {
  nm <- if (ver == "nested") sub("^(MSN|MS)$", "\\1r", k) else k; x <- D[metric == m & (ver != "excluded" | !bad)]; x[, s := get(nm[1]) - get(nm[2])]
  rbindlist(lapply(c("stock", "market"), function(wt) rbindlist(lapply(c("in", "out"), function(cr) { y <- if (cr == "out") x[!crisis(date)] else x
    y <- y[, .(s = sum(s), n = sum(n)), by = .(panel, date)][, .(v = if (wt == "stock") sum(s) / sum(n) else mean(s / n)), by = date][order(date)]$v
    q <- quantile(boot(y), c(.025, .975), names = FALSE); o <- order(-abs(y)); data.table(version = ver, contrast = paste(k, collapse = " - "), metric = m, weighting = wt, crisis = cr, estimate = mean(y), lower = q[1], upper = q[2], without_top10_days = mean(y[-o[1:10]]), dates = length(y)) })))) }))))))
fwrite(R, "expansion/msgarch/nested-check.csv"); print(R[weighting == "stock" | metric != "fz975", .(version, contrast, metric, weighting, crisis, e = round(estimate, 5), lo = round(lower, 5), hi = round(upper, 5), t10 = round(without_top10_days, 5))], nrows = 200)