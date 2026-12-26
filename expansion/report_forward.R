# Evaluation for PROTOCOL-forward-2027.md: Rscript --vanilla expansion/report_forward.R DIR[,DIR...] YEARS -> DIR1/../forward-results-YEARS.csv
# DIR holds score-PANEL-YEAR.rds files. YEARS such as 2027 or 2027-2031.
suppressPackageStartupMessages(library(data.table)); a <- commandArgs(TRUE); dirs <- strsplit(a[1], ",")[[1]]; y <- as.integer(strsplit(a[2], "-")[[1]]); y <- min(y):max(y)
f <- unlist(lapply(dirs, function(d) Sys.glob(file.path(d, "score-*.rds")))); f <- f[as.integer(sub(".*-(\\d{4})[.]rds$", "\\1", f)) %in% y]; stopifnot(length(f) > 0)
A <- rbindlist(lapply(f, function(x) { r <- readRDS(x); stopifnot(r[, .N, by = model][, uniqueN(N)] == 1L, !anyNA(r)); r[, .(ld = sum(log_density), f99 = sum(fz99), f975 = sum(fz975), hit = sum(hit99), n = .N), by = .(date = as.character(date), model)][, panel := sub("^score-([a-z]+)-.*", "\\1", basename(x))] }))
K <- list(F1 = list("ld", c(M3 = 1, M1 = -1), 1), F2 = list("ld", c(RXG = 1, RX = -1, M3 = -1, M1 = 1), -1), F3 = list("ld", c(RX = 1, M1 = -1), 1),
  T1 = list("f99", c(RX = 1, M1 = -1), -1), T2 = list("f99", c(M3 = 1, M1 = -1), 1), T3 = list("f99", c(RXG = 1, RX = -1, M3 = -1, M1 = 1), -1), T4 = list("f99", c(RXc = 1, RX = -1), -1))
boot <- function(v, reps = 20000L, block = 20L) { n <- length(v); set.seed(20261201L); k <- ceiling(n / block); vapply(seq_len(reps), function(r) mean(v[((as.vector(outer(0:(block - 1L), sample.int(n, k, TRUE), "+")) - 1L) %% n + 1L)[seq_len(n)]]), 0.) }
O <- rbindlist(lapply(names(K), function(k) { q <- K[[k]]; w <- dcast(A, panel + date + n ~ model, value.var = q[[1]]); w[, s := as.vector(as.matrix(w[, names(q[[2]]), with = FALSE]) %*% q[[2]])]
  rbindlist(lapply(c("stock", "market"), function(wt) { v <- w[, .(x = if (wt == "stock") sum(s) / sum(n) else mean(s / n)), by = date][order(date)]$x; b <- boot(v); ci <- quantile(b, c(.025, .975), names = FALSE); d <- b - mean(b)
    data.table(id = k, weighting = wt, predicted_sign = q[[3]], estimate = mean(v), lower = ci[1], upper = ci[2], p_two_sided = (1 + sum(abs(d) >= abs(mean(v)))) / (length(b) + 1), dates = length(v)) })) }))
O[, family := substr(id, 1, 1)][, p_holm := p.adjust(p_two_sided, "holm"), by = .(family, weighting)][, supported := p_holm < .05 & sign(estimate) == predicted_sign]
fwrite(O, file.path(dirname(dirs[1]), sprintf("forward-results-%s.csv", a[2]))); print(O); cat(A[model == "M1", sum(n)], "stock-days\n")
