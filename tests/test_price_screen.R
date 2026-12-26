# Rscript --vanilla tests/test_price_screen.R            rule on constructed prices, no data needed
# Rscript --vanilla tests/test_price_screen.R gr 2024    also the scoring chain with planted errors (local archive)
source("expansion/price_screen.R"); LN <- 100 / sqrt(4 * log(2)); set.seed(1)
case <- function(r, g, at = 20) { y <- matrix(rnorm(60), 60, 1, dimnames = list(NULL, "A")); G <- matrix(2, 60, 1); i <- at + seq_along(r) - 1; y[i, 1] <- r; G[i, 1] <- g; v <- price_screen(y, (LN * G / 100)^2); paste(v$row, v$reason, collapse = " ") }
stopifnot(case(1, 2) == "", case(c(-230, 231), c(NA, 2)) == "20 spike 21 spike", case(c(271, 0, 0, -271), NA) == "20 spike 21 spike 22 spike 23 spike",   # errors that are undone
  case(-834, 1.6) == "20 step", case(-150, 3.2) == "20 step", case(234, 4.6) == "20 step",                                                               # changes of unit
  case(-148, 20.6) == "", case(-194, 38) == "", case(c(-110, -12), c(66, 30)) == "", case(c(-69, 69, -69), 22) == "",                                     # collapses and a penny stock
  case(c(85, -58, 52), c(80, 90, 50)) == "", case(60, 1) == "", case(-66, 3) == "", case(c(-95, 0, 0, 0, 0, 0, 94), 2) == "", case(c(-60, 45), 2) == "",  # squeeze, takeover, spin-off, late or partial reversal
  case(c(NA, -230, NA, 231), c(NA, NA, NA, 2)) == "21 spike 23 spike", case(-230, 2, at = 60) == "60 step", case(230, 2, at = 1) == "1 step")            # missing sessions, ends of the sample
cat("price rule: all constructed cases passed\n")
a <- commandArgs(TRUE)
if (length(a)) { source("expansion/forward_screen.R"); panel <- a[1]; yr <- as.integer(a[2]); dir <- file.path("expansion", RANGE_PANELS[[panel]])
  D <- fw_read(dir, file.path("expansion/range/data", paste0(basename(dir), ".csv.gz"))); base <- tempfile("fw"); Sys.setenv(FW_BASE = base); snap <- file.path(base, "end"); fits <- file.path(base, paste0("fits-", yr)); for (d in c(fits, file.path(snap, panel), file.path(snap, "range/data"))) dir.create(d, recursive = TRUE)
  F <- fw_fit(D, sprintf("%d-12-31", yr - 1L)); saveRDS(F, file.path(fits, sprintf("fit-%s.rds", panel))); fwrite(data.table(file = sprintf("fit-%s.rds", panel), sha256 = unname(tools::sha256sum(file.path(fits, sprintf("fit-%s.rds", panel))))), file.path(fits, "SHA256.csv"))
  te <- which(year(D$dates) == yr); clean <- fw_score(F, D, yr); s <- F$par$symbol; E <- D; E$y[te[50:51], s[1]] <- c(-230, 231) + D$y[te[50:51], s[1]]; E$PK[te[50:51], s[1]] <- NA; E$y[te[100], s[2]] <- -600; E$PK[te[100], s[2]] <- .5; E$y[te[70], s[3]] <- -120; E$PK[te[70], s[3]] <- (LN * .4)^2
  tab <- function(M) data.table(date = E$dates, as.data.table(`colnames<-`(M, E$symbols))); fwrite(tab(E$y), file.path(snap, panel, "returns-wide.csv")); fwrite(tab(E$flag), file.path(snap, panel, "adjflag-wide.csv")); fwrite(tab(E$PK), file.path(snap, "range/data", paste0(panel, ".csv.gz")))
  saveRDS(fw_score(F, E, yr), file.path(fits, sprintf("score-%s-%d.rds", panel, yr))); rs <- file.path(R.home("bin"), "Rscript"); run <- function() system2(rs, c("--vanilla", "expansion/forward_screen.R", yr, "end"), stdout = TRUE, stderr = TRUE)
  cat(run(), sep = "\n"); R <- readRDS(file.path(fits, "screened", sprintf("score-%s-%d.rds", panel, yr))); v <- fread(file.path(fits, "screened", sprintf("voided-%d.csv", yr))); own <- D; own$y <- D$y; print(v)
  stopifnot(nrow(v) == 3L, setequal(paste(v$symbol, v$date), paste(s[c(1, 1, 2)], D$dates[te[c(50, 51, 100)]])), R[symbol == s[3] & date == D$dates[te[70]], .N] == 6L,   # the real collapse stays in
    isTRUE(all.equal(R[!symbol %in% s[1:3]], clean[!symbol %in% s[1:3]])), isTRUE(all.equal(R[symbol == s[1] & date < D$dates[te[50]]], clean[symbol == s[1] & date < D$dates[te[50]]])))
  stopifnot(any(grepl("refusing to overwrite", run()))); unlink(file.path(fits, "screened"), recursive = TRUE); cat("x", file = file.path(fits, sprintf("fit-%s.rds", panel)), append = TRUE); stopifnot(any(grepl("differs from its published hash", run())))
  none <- fw_screen(D, yr, s); stopifnot(nrow(none$void) == 0L, identical(none$D$y, D$y)); unlink(base, recursive = TRUE); cat("screened scoring: all checks passed\n") }
