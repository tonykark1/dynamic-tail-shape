# Screened scoring of the forward test (PROTOCOL-forward-2027.md, Addendum 2). Run after `run_forward.py score`, with the same snapshots:
#   Rscript --vanilla expansion/forward_screen.R YEAR SNAPSHOT[,EARLIER...]   -> fits-YEAR/screened/score-PANEL-YEAR.rds and fits-YEAR/screened/voided-YEAR.csv
#   Rscript --vanilla expansion/report_forward.R expansion/forward/fits-YEAR/screened YEAR   evaluates it with the frozen report
# A void session of the test year is passed to the frozen fw_score() as a missing session: not scored, model state carried over it. Fits are not touched.
source("expansion/forward.R"); source("expansion/price_screen.R")
fw_screen <- function(D, year, symbols) {
  s <- intersect(symbols, D$symbols); v <- price_screen(D$y[, s, drop = FALSE], D$PK[, s, drop = FALSE]); v <- v[year(D$dates[v$row]) == year, , drop = FALSE]
  if (nrow(v)) D$y[cbind(v$row, match(v$symbol, D$symbols))] <- NA
  list(D = D, void = data.table(date = D$dates[v$row], symbol = v$symbol, reason = v$reason, return = v$return, range = v$range))
}
if (sys.nframe() == 0L) { a <- commandArgs(TRUE); yr <- as.integer(a[1]); base <- Sys.getenv("FW_BASE", "expansion/forward"); snaps <- file.path(base, strsplit(a[2], ",")[[1]]); fits <- file.path(base, paste0("fits-", yr)); out <- file.path(fits, "screened")
  h <- fread(file.path(fits, "SHA256.csv")); stopifnot("a parameter file differs from its published hash" = identical(unname(tools::sha256sum(file.path(fits, h$file))), h$sha256))
  if (dir.exists(out)) stop("refusing to overwrite ", out); dir.create(out); V <- list()
  for (f in list.files(fits, "^score-.*[.]rds$")) { if (!endsWith(f, sprintf("-%d.rds", yr))) next
    k <- sub("^score-([a-z]+)-.*", "\\1", f); F <- readRDS(file.path(fits, sprintf("fit-%s.rds", k))); rd <- function(s) fw_read(file.path(s, k), file.path(s, "range", "data", paste0(k, ".csv.gz")))
    D <- rd(snaps[1]); for (s in snaps[-1]) D <- fw_fill(D, rd(s), F$par$symbol)
    x <- fw_screen(D, yr, F$par$symbol); R <- fw_score(F, x$D, yr); old <- readRDS(file.path(fits, f)); stopifnot(!anyNA(R), nrow(old) - nrow(R) == uniqueN(old$model) * nrow(x$void)); saveRDS(R, file.path(out, f)); V[[k]] <- cbind(panel = rep(k, nrow(x$void)), x$void); cat(k, nrow(x$void), "sessions void\n") }
  fwrite(rbindlist(V), file.path(out, sprintf("voided-%d.csv", yr)))   # local: it contains returns. The published list has panel, date, symbol and reason only
}
