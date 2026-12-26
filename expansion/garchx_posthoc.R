# Post hoc checks for expansion/PROTOCOL-garchx.md (written after the scores were read). Rscript --vanilla expansion/garchx_posthoc.R
# How concentrated are N2 (Lfz - V2) and G5 in a few dates? Writes expansion/garchx/posthoc-concentration.csv.
ex <- parse("expansion/report_garchx.R"); nm <- vapply(ex, function(x) deparse(x)[1], "")
for (i in grep("^(source|suppress|res <-|ms <-|years <-|boot <-|widen <-|load_net <-)", nm)) eval(ex[[i]])
I <- rbindlist(lapply(2021:2026, function(y) readRDS(sprintf("expansion/impdens/stage/impdens-%d.rds", y))$rows))[model %in% c("M1", "M3", "V2", "V2G"), .(date, symbol, model, fz99)]
G <- rbindlist(lapply(2021:2026, function(y) readRDS(sprintf("expansion/garchx/stage/garchx-%d.rds", y))$rows))[model %in% c("GX", "GXG"), .(date, symbol, model, fz99)]
w <- dcast(rbind(I, G), date + symbol ~ model, value.var = "fz99")
N <- load_net("fz", "Lfz")[, .(date, symbol, Lfz = fz99_Lfz)]; w <- merge(w, N, by = c("date", "symbol")); stopifnot(!anyNA(w), nrow(w) == 688322L)
d <- w[, .(N2 = mean(Lfz - V2), G5 = mean((GXG - GX) - (M3 - M1))), by = date][order(date)]
out <- rbindlist(lapply(c("N2", "G5"), function(k) { x <- d[[k]]; r <- order(x)   # most favourable dates are the most negative
  f <- function(name, keep) { q <- boot(x[keep]); data.table(id = k, sample = name, dates = sum(keep), estimate = mean(x[keep]), lower = q[1], upper = q[2]) }
  a <- rep(TRUE, length(x)); t5 <- t15 <- a; t5[r[1:5]] <- FALSE; t15[r[1:15]] <- FALSE; s <- a; s[c(r[1:15], rev(r)[1:15])] <- FALSE
  rbind(f("all", a), f("without April 2025", format(d$date, "%Y-%m") != "2025-04"), f("without 2025", format(d$date, "%Y") != "2025"),
        f("without the 5 best dates", t5), f("without the 15 best dates", t15), f("without the 15 best and 15 worst", s)) }))
fwrite(out, "expansion/garchx/posthoc-concentration.csv"); print(out); print(d[order(N2)][1:6, .(date, N2)]); print(d[order(-N2)][1:4, .(date, N2)])
