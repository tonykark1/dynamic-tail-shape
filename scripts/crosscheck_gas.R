# External cross-check of the dynamic-shape filter in R/shape.R against the CRAN package GAS (Ardia, Boudt & Catania, 2019, doi:10.18637/jss.v088.i06).
#   Rscript --vanilla scripts/crosscheck_gas.R sim              known coefficients, no data needed
#   Rscript --vanilla scripts/crosscheck_gas.R PANEL YEAR OUT   stored GJR residuals of one panel-year (local archive) -> OUT/PANEL-YEAR.csv, aggregates only
#   Rscript --vanilla scripts/crosscheck_gas.R report OUT       -> crosscheck/gas.csv and a summary
# GAS "sstd" with location 0, scale 1 and skewness 1 is the unit-variance Student-t of R/shape.R. The packages differ in the range allowed for nu:
# [2.1, 60] here and [2, 50] in GAS. Two comparisons follow from that.
#   own range:  the recursion is rebuilt from the score of GAS (compiled code) and the link of R/shape.R, then compared with gas().
#   GAS range:  GAS runs its own link, score, recursion and likelihood. R/shape.R runs with only the two range constants replaced.
suppressPackageStartupMessages({library(data.table); library(GAS)})
source("R/shape.R"); N <- asNamespace("GAS")
src <- readLines("R/shape.R"); src <- gsub("57.9", "48", src, fixed = TRUE); src <- gsub("v-2.1", "v-2", src, fixed = TRUE); src <- gsub("2.1+48", "2+48", src, fixed = TRUE); src <- gsub("c(2.1,60)", "c(2,50)", src, fixed = TRUE)
stopifnot(!any(grepl("2.1|57.9", src, fixed = TRUE)), N$LowerNu("sstd") == 2, N$UpperNu("sstd") == 50); W <- new.env(); eval(parse(text = src), W)

gas_score <- function(z, e) { p <- plogis(e); N$Score_univ(z, c(0, 1, 1, shape(e)), "sstd")[4] * 57.9 * p * (1 - p) }
rebuilt <- function(z, base, a, b) { out <- z; for (j in seq_len(ncol(z))) { e <- base[j]; for (i in seq_len(nrow(z))) { out[i, j] <- shape(e); e <- (1 - b) * base[j] + b * e + a * gas_score(z[i, j], e) } }; out }
unit <- as.numeric(N$UnmapParameters_univ(c(0, 1, 1, 8), "sstd", 4L))[1:3]
native <- function(z, base, a, b) lapply(seq_len(ncol(z)), function(j) N$GASFilter_univ(z[, j], c(unit, (1 - b) * base[j]), diag(c(0, 0, 0, a)), diag(c(0, 0, 0, b)), nrow(z), 4L, "sstd", "Identity"))
native_nu <- function(z, base, a, b) vapply(native(z, base, a, b), function(f) f$mTheta[4, seq_len(nrow(z))], numeric(nrow(z)))
best <- function(fn, starts) { f <- lapply(starts, function(s) nlminb(s, fn, lower = c(0, 0), upper = c(5, .98))); f[[which.min(vapply(f, `[[`, 0., "objective"))]] }   # different optimiser and more starts than fitgas()
starts <- list(c(.1, .2), c(.7, .9), c(1.5, .5), c(.2, .97)); NFIT <- 30L   # the refits use at most 30 stocks, the filter and score comparisons use all

compare <- function(z, tr, ab, i = NULL, mu = NULL, sig = NULL) {
  zt <- z[tr, , drop = FALSE]; nu <- constant(zt); b <- eta(nu); ours <- gas(z, b, ab[1], ab[2]); theirs <- rebuilt(z, b, ab[1], ab[2])
  set.seed(1); k <- cbind(sample(nrow(z), 2000, TRUE), sample(ncol(z), 2000, TRUE)); e <- eta(ours[k]); u <- vapply(seq_len(2000), function(m) gas_score(z[k][m], e[m]), 0.)
  f <- seq_len(min(NFIT, ncol(z))); zf <- zt[, f, drop = FALSE]; bf <- b[f]; of <- fitgas(zf, bf); own <- best(function(q) -mean(lf(zf, gas(zf, bf, q[1], q[2]))), starts)
  nw <- W$constant(zt); bw <- W$eta(nw); fw <- W$fitgas(zt, bw); wf <- W$fitgas(zf, bw[f]); like <- function(q) -mean(vapply(native(zf, bw[f], q[1], q[2]), `[[`, 0., "dLLK")) / nrow(zf); fg <- best(like, starts)
  vw <- W$gas(z, bw, fw[1], fw[2]); vg <- native_nu(z, bw, fw[1], fw[2])
  r <- data.table(stocks = ncol(z), days = nrow(z), score_dev = max(abs(u - score(z[k], e))), nu_dev_own = max(abs(ours - theirs)), nu_dev_gas = max(abs(vw - vg)), A = ab[1], B = ab[2], A_gasrange = fw[1], B_gasrange = fw[2], fit_stocks = length(f), A_ours = of[1], B_ours = of[2], A_nlminb = own$par[1], B_nlminb = own$par[2],
    nll_gap_own = -mean(lf(zf, gas(zf, bf, of[1], of[2]))) - own$objective, A_ours_gasrange = wf[1], B_ours_gasrange = wf[2], A_gas = fg$par[1], B_gas = fg$par[2], nll_gap_gas = -mean(W$lf(zf, W$gas(zf, bw[f], wf[1], wf[2]))) - fg$objective)
  if (!is.null(i)) { FM <- function(v) matrix(v, nrow(z), ncol(z), byrow = TRUE); s <- function(v) evaluate(z, mu, sig, v, i)
    d <- function(dyn, fix) { x <- s(dyn); y <- s(fix); c(mean(x$log_density - y$log_density), mean(x$fz975 - y$fz975), mean(x$fz99 - y$fz99)) }
    a <- d(ours, FM(nu)); g <- d(theirs, FM(nu)); w <- d(vg, FM(nw))
    r[, `:=`(stock_days = length(i) * ncol(z), log_ours = a[1], log_rebuilt = g[1], log_gas = w[1], fz975_ours = a[2], fz975_rebuilt = g[2], fz975_gas = w[2], fz99_ours = a[3], fz99_rebuilt = g[3], fz99_gas = w[3])]
    f <- function(v) s(v)$fz99; do <- f(ours) - f(FM(nu)); dg <- f(vg) - f(FM(nw)); k <- which.max(abs(dg - do))   # the single stock-day on which the two ranges differ most
    r[, `:=`(top_day_gap = dg[k] - do[k], fz99_ours_wo_day = mean(do[-k]), fz99_gas_wo_day = mean(dg[-k]))] }
  r
}

a <- commandArgs(TRUE)
if (a[1] == "sim") {
  set.seed(20261226); n <- 2000L; p <- 40L; A <- .7; B <- .9; e0 <- rep(eta(6), p); e <- e0; z <- matrix(0, n, p)
  for (i in seq_len(n)) { v <- shape(e); z[i, ] <- rt(p, v) * sqrt((v - 2) / v); e <- (1 - B) * e0 + B * e + A * vapply(seq_len(p), function(j) gas_score(z[i, j], e[j]), 0.) }   # data generated with the GAS score
  r <- compare(z, 1:n, fitgas(z, eta(constant(z)))); print(t(r)); stopifnot(r$score_dev < 1e-8, r$nu_dev_own < 1e-6, r$nu_dev_gas < 1e-6, abs(r$A - A) < .15, abs(r$B - B) < .05)
  # the comparison must fail on wrong filters: the score of a t without unit variance, and a slightly wrong B
  zs <- z[1:300, 1:10]; b <- e0[1:10]; ref <- rebuilt(zs, b, A, B); right <- score; dev <- function(q) max(abs(gas(zs, b, A, q) - ref)); d0 <- dev(B); d1 <- dev(B + .001)
  score <- function(z, e) { v <- shape(e); x <- z * z; p <- plogis(e); .5 * (digamma((v + 1) / 2) - digamma(v / 2) - 1 / v - log1p(x / v) + (v + 1) * x / (v * (v + x))) * 57.9 * p * (1 - p) }
  d2 <- dev(B); score <- right; cat("largest nu difference: correct", d0, "| B off by 0.001", d1, "| wrong score", d2, "\n"); stopifnot(d0 < 1e-6, d1 > 1e-3, d2 > 1e-1)
  cat("simulated data: all checks passed\n")
} else if (a[1] == "report") {
  f <- list.files(a[2], "\\.csv$", full.names = TRUE); x <- rbindlist(lapply(f, fread)); setorder(x, panel, year); fwrite(x, "crosscheck/gas.csv"); w <- x$stock_days / sum(x$stock_days)
  cat(nrow(x), "panel-years,", sum(x$stocks), "stock-years,", sum(x$stock_days), "test stock-days\n"); print(x[, lapply(.SD, function(v) max(abs(v))), .SDcols = c("score_dev", "nu_dev_own", "nu_dev_gas", "nll_gap_own", "nll_gap_gas")])
  print(x[, .(dA = max(abs(A_ours - A_nlminb)), dB = max(abs(B_ours - B_nlminb)), dA_gas = max(abs(A_ours_gasrange - A_gas)), dB_gas = max(abs(B_ours_gasrange - B_gas)))])
  for (m in c("log", "fz975", "fz99")) cat(sprintf("%-6s GAS minus fixed: ours %+.6f, rebuilt %+.6f, GAS package %+.6f\n", m, sum(w * x[[paste0(m, "_ours")]]), sum(w * x[[paste0(m, "_rebuilt")]]), sum(w * x[[paste0(m, "_gas")]])))
  cat(sprintf("fz99 without the most divergent stock-day of each panel-year: ours %+.6f, GAS package %+.6f\n", sum(w * x$fz99_ours_wo_day), sum(w * x$fz99_gas_wo_day)))
} else {
  for (s in c("calib", "tailfix", "ivrv", "impdens", "garchx", "range")) source(sprintf("expansion/%s.R", s))
  panel <- a[1]; yr <- as.integer(a[2]); o <- range_origin(panel, yr); ab <- readRDS(file.path(o$out, "stageB", sprintf("score-%d-gjr.rds", yr)))$ab
  r <- cbind(data.table(panel = panel, year = yr), compare(o$z, o$train, ab, o$targets, o$mu, o$sig)); dir.create(a[3], recursive = TRUE, showWarnings = FALSE); fwrite(r, file.path(a[3], sprintf("%s-%d.csv", panel, yr))); print(t(r))
}
