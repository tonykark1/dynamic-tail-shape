# get_cboe_vol_data.R
# Downloads free Cboe volatility index histories, aligns them on dates,
# runs sanity gates, and writes cboe_vol_panel.csv + raw files.
# Usage: Rscript get_cboe_vol_data.R [output_dir]
# Base R only. No look-ahead handling here: lag the series in your own
# harness (forecast for day t must use value dated t-1).

out_dir <- commandArgs(trailingOnly = TRUE)[1]
if (is.na(out_dir)) out_dir <- "cboe_data"
dir.create(file.path(out_dir, "raw"), recursive = TRUE, showWarnings = FALSE)

base <- "https://cdn-api.cboe.com/api/global/us_indices/daily_prices/"
# Confirmed on Cboe's VIX historical-data page: VIX, VVIX, VIX9D, GVZ, OVX.
# Optional (NOT confirmed on that page; attempted, skipped if unavailable): SKEW, VIX3M, VIX6M.
confirmed <- c("VIX", "VVIX", "VIX9D", "GVZ", "OVX")
optional  <- c("SKEW", "VIX3M", "VIX6M")

fetch_one <- function(sym) {
  url  <- paste0(base, sym, "_History.csv")
  dest <- file.path(out_dir, "raw", paste0(sym, "_History.csv"))
  ok <- tryCatch({
    suppressWarnings(download.file(url, dest, mode = "wb", quiet = TRUE))
    file.exists(dest) && file.size(dest) > 100
  }, error = function(e) FALSE)
  if (!ok) return(NULL)
  d <- tryCatch(read.csv(dest, stringsAsFactors = FALSE), error = function(e) NULL)
  if (is.null(d) || nrow(d) == 0) return(NULL)
  names(d) <- toupper(trimws(names(d)))
  dcol <- names(d)[1]
  dt <- as.Date(d[[dcol]], tryFormats = c("%m/%d/%Y", "%Y-%m-%d"))
  # close = column named CLOSE if present, else the sym column, else last column
  vcol <- if ("CLOSE" %in% names(d)) "CLOSE" else if (sym %in% names(d)) sym else tail(names(d), 1)
  v <- suppressWarnings(as.numeric(d[[vcol]]))
  res <- data.frame(date = dt, v = v)
  names(res)[2] <- sym
  res[!is.na(res$date), ]
}

got <- list()
for (s in c(confirmed, optional)) {
  r <- fetch_one(s)
  if (is.null(r)) {
    cat(sprintf("[%s] %s: download/parse failed%s\n", if (s %in% confirmed) "FAIL" else "skip",
                s, if (s %in% confirmed) " (check network/URL)" else " (optional, not confirmed free)"))
  } else {
    got[[s]] <- r
    cat(sprintf("[ ok ] %-6s %s -> %s  n=%d  NA=%d\n", s, min(r$date), max(r$date), nrow(r), sum(is.na(r[[s]]))))
  }
}
if (length(got) == 0) stop("Nothing downloaded.")

# Validation gates
for (s in names(got)) {
  r <- got[[s]]
  stopifnot(!is.unsorted(r$date), !any(duplicated(r$date)))
  stopifnot(all(r[[s]] > 0, na.rm = TRUE))
}
cat("Gates passed: sorted dates, no duplicates, positive values.\n")

panel <- Reduce(function(a, b) merge(a, b, by = "date", all = TRUE), got)
panel <- panel[order(panel$date), ]
if (all(c("VIX9D", "VIX") %in% names(panel))) panel$VIX9D_VIX <- panel$VIX9D / panel$VIX
write.csv(panel, file.path(out_dir, "cboe_vol_panel.csv"), row.names = FALSE)

# Common sample report (all confirmed series non-NA)
cc <- panel[complete.cases(panel[, intersect(confirmed, names(panel))]), ]
cat(sprintf("Panel: %d rows. Common sample of confirmed series: %s -> %s (%d rows)\n",
            nrow(panel), min(cc$date), max(cc$date), nrow(cc)))
cat("Wrote:", file.path(out_dir, "cboe_vol_panel.csv"), "\n")
