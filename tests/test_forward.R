# Replay check for expansion/forward.R: Rscript --vanilla tests/test_forward.R PANEL YEAR   (needs the local archive and expansion/range/stage)
# Fitting with data only up to the end of YEAR - 1 and scoring YEAR must reproduce the published range-study scores for the same stocks.
source("expansion/forward.R"); a <- commandArgs(TRUE); panel <- a[1]; yr <- as.integer(a[2]); dir <- file.path("expansion", RANGE_PANELS[[panel]])
D <- fw_read(dir, file.path("expansion/range/data", paste0(basename(dir), ".csv.gz"))); past <- D$dates < as.IDate(sprintf("%d-01-01", yr))
S <- readRDS(sprintf("expansion/range/stage/%s-%d.rds", panel, yr))$rows; keep <- unique(S$symbol)
D0 <- list(dates = D$dates[past], symbols = keep, y = D$y[past, keep, drop = FALSE], flag = D$flag[past, keep, drop = FALSE], PK = D$PK[past, keep, drop = FALSE])   # the fit cannot see the test year; same stock set, so pooled coefficients agree
F <- fw_fit(D0, sprintf("%d-12-31", yr - 1L)); cat("fitted", nrow(F$par), "of", length(keep), "\n"); stopifnot(nrow(F$par) == length(keep))
R <- fw_score(F, D, yr); x <- merge(R, S[, .(date = as.IDate(date), symbol, model, b = log_density, b9 = fz99)], by = c("date", "symbol", "model"))
cat(panel, yr, "rows", nrow(x), "max log-score deviation", max(abs(x$log_density - x$b)), "max 99% FZ0 deviation", max(abs(x$fz99 - x$b9)), "\n"); print(x[, .(log_dev = max(abs(log_density - b))), by = model])
stopifnot(nrow(x) == S[model %in% R$model, .N], max(abs(x$log_density - x$b)) < 1e-5, max(abs(x$fz99 - x$b9)) < 1e-3)
# a stock that stops trading is scored to its last session, and the others do not change
D1 <- D; te <- which(year(D$dates) == yr); s <- keep[1]; D1$y[te[31:length(te)], s] <- NA; R1 <- fw_score(F, D1, yr)
stopifnot(R1[symbol == s & model == "RXG", .N] == 30L, isTRUE(all.equal(R1[symbol != s], R[symbol != s])), isTRUE(all.equal(R1[symbol == s & model == "RXG"], R[symbol == s & model == "RXG"][1:30])))
cat("test_forward: all checks passed\n")
