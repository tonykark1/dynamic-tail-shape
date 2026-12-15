# Line coverage of the core model code by the fast numerical tests (covr). Run from the repository root:
#   Rscript --vanilla scripts/coverage.R            prints the coverage and checks docs/coverage.json
#   Rscript --vanilla scripts/coverage.R --write    also rewrites docs/coverage.json (shields.io endpoint for the README badge)
srcs <- c("R/shape.R", "expansion/evt.R", "expansion/ivrv.R")
tests <- c("tests/test_shape.R", "tests/test_evt.R", "tests/test_ivrv.R")
# The tests source() the model files themselves; skip those calls so the instrumented copies stay in use.
wrap <- tempfile(fileext = ".R")
writeLines(c(sprintf("source <- function(file, ...) if (!(file %%in%% c(%s))) base::source(file, ...)",
  paste0('"', srcs, '"', collapse = ", ")), sprintf('local(base::source("%s", local = TRUE))', tests)), wrap)
cov <- covr::file_coverage(srcs, wrap)
pct <- covr::percent_coverage(cov)
print(cov)
badge <- sprintf('{"schemaVersion": 1, "label": "coverage", "message": "%.0f%%", "color": "%s"}', pct,
  if (pct >= 80) "brightgreen" else if (pct >= 60) "yellow" else "orange")
if ("--write" %in% commandArgs(TRUE)) writeLines(badge, "docs/coverage.json")
summ <- Sys.getenv("GITHUB_STEP_SUMMARY")
if (nzchar(summ)) cat(sprintf("Core model line coverage: %.1f%%\n", pct), file = summ, append = TRUE)
shown <- as.numeric(sub(".*\"message\": \"([0-9.]+)%.*", "\\1", paste(readLines("docs/coverage.json"), collapse = "")))
cat(sprintf("Coverage %.1f%%; README badge shows %.0f%%\n", pct, shown))
if (abs(pct - shown) > 2) stop("docs/coverage.json is out of date: rerun with --write")
