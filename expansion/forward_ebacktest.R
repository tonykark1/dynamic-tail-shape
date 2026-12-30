# E-backtest of the forward test (PROTOCOL-forward-2027.md, Addendum 3). Secondary: it decides none of F1-F3 and T1-T4. Run after forward_screen.R.
#   Rscript --vanilla expansion/forward_ebacktest.R stat YEAR SNAPSHOT[,EARLIER...]   -> fits-YEAR/screened/estat-PANEL-YEAR.rds (local)
#   Rscript --vanilla expansion/forward_ebacktest.R report YEARS                      -> ebacktest-YEARS.csv, ebacktest-stocks-YEARS.csv. YEARS such as 2027 or 2027-2031
# The frozen fw_score() keeps scores only. Here it runs again with an evaluate() that also returns the e-statistic, and its 99% FZ0 must equal the stored screened score.
source("expansion/forward_screen.R")
# ev: daily e-statistics. lambda_t maximises the log growth over the previous `window` days (none before day 2).
ebacktest <- function(ev, window = 500L, grid = seq(0, .5, .01), level = 20) {
  n <- length(ev); LG <- log1p(outer(ev - 1, grid))              # n x grid
  CS <- rbind(0, apply(LG, 2, cumsum)); lam <- numeric(n)
  for (t in 2:n) { a <- max(1, t - window); s <- CS[t, ] - CS[a, ]; lam[t] <- grid[which.max(s)] }
  logcap <- cumsum(log1p(lam * (ev - 1)))
  c(max_log_cap = max(logcap), final_log_cap = logcap[n], reject = max(logcap) >= log(level), day_reject = if (any(logcap >= log(level))) which(logcap >= log(level))[1] else NA) }
EB_MODELS <- c("M1", "M3", "RX", "RXG"); evaluate_frozen <- evaluate
fw_estat <- function(F, D, year) {   # log_density carries the e-statistic for the 99% ES, (v - y)+ / (0.01 (v - e))
  assign("evaluate", function(...) { r <- evaluate_frozen(...); r$log_density <- pmax(r$q99 - r$realized, 0) / (.01 * (r$q99 - r$e99)); r }, envir = globalenv()); on.exit(assign("evaluate", evaluate_frozen, envir = globalenv()))
  fw_score(F, D, year)[model %in% EB_MODELS, .(date, symbol, model, ev = log_density, fz99)]
}
eb_run <- function(A) {   # A: panel, date, symbol, model, ev. Bets use the last 500 earlier sessions of the forward test only and start at zero
  one <- function(x) { r <- ebacktest(x); list(days = length(x), mean_e = mean(x), max_capital = exp(r[["max_log_cap"]]), final_capital = exp(r[["final_log_cap"]]), rejected = r[["reject"]] == 1) }
  P <- A[, .(ev = mean(ev)), by = .(model, date)][order(model, date)][, one(ev), by = model][, scope := "all"]
  M <- A[, .(ev = mean(ev)), by = .(panel, model, date)][order(panel, model, date)][, one(ev), by = .(scope = panel, model)]
  S <- A[order(date)][, if (.N >= 250L) one(ev), by = .(panel, symbol, model)]
  list(series = rbind(P, M, use.names = TRUE)[, .(scope, model, days, mean_e, max_capital, final_capital, rejected)], stocks = if (nrow(S)) S[, .(stocks = .N, share_rejected = mean(rejected)), by = model])
}
if (sys.nframe() == 0L) { a <- commandArgs(TRUE); base <- Sys.getenv("FW_BASE", "expansion/forward")
  if (a[1] == "stat") { yr <- as.integer(a[2]); snaps <- file.path(base, strsplit(a[3], ",")[[1]]); fits <- file.path(base, paste0("fits-", yr)); out <- file.path(fits, "screened")
    h <- fread(file.path(fits, "SHA256.csv")); stopifnot("a parameter file differs from its published hash" = identical(unname(tools::sha256sum(file.path(fits, h$file))), h$sha256))
    for (f in list.files(out, sprintf("^score-.*-%d[.]rds$", yr))) { k <- sub("^score-([a-z]+)-.*", "\\1", f); F <- readRDS(file.path(fits, sprintf("fit-%s.rds", k))); rd <- function(s) fw_read(file.path(s, k), file.path(s, "range", "data", paste0(k, ".csv.gz")))
      D <- rd(snaps[1]); for (s in snaps[-1]) D <- fw_fill(D, rd(s), F$par$symbol)
      R <- fw_estat(F, fw_screen(D, yr, F$par$symbol)$D, yr); old <- readRDS(file.path(out, f))[model %in% EB_MODELS]; x <- merge(R, old[, .(date, symbol, model, b = fz99)], by = c("date", "symbol", "model"))
      stopifnot(nrow(x) == nrow(old), nrow(x) == nrow(R), max(abs(x$fz99 - x$b)) < 1e-10, all(is.finite(R$ev)), all(R$ev >= 0)); saveRDS(R[, .(panel = k, date, symbol, model, ev)], file.path(out, sprintf("estat-%s-%d.rds", k, yr))); cat(k, nrow(R), "e-statistics\n") } }
  if (a[1] == "report") { y <- as.integer(strsplit(a[2], "-")[[1]]); y <- min(y):max(y); f <- unlist(lapply(y, function(v) { g <- Sys.glob(file.path(base, paste0("fits-", v), "screened", "estat-*.rds")); if (!length(g)) stop("no e-statistics for ", v); g }))
    A <- rbindlist(lapply(f, readRDS)); stopifnot(!anyDuplicated(A[, .(panel, date, symbol, model)])); r <- eb_run(A); fwrite(r$series, file.path(base, sprintf("ebacktest-%s.csv", a[2]))); if (!is.null(r$stocks)) fwrite(r$stocks, file.path(base, sprintf("ebacktest-stocks-%s.csv", a[2]))); print(r$series); print(r$stocks) }
}
