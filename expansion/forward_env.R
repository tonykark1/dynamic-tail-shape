# Records the software used by the forward test: Rscript --vanilla expansion/forward_env.R > expansion/forward/environment.txt   (same R_LIBS as run_forward.py)
source("R/shape.R"); for (s in c("calib", "tailfix", "ivrv", "impdens", "garchx", "range")) source(sprintf("expansion/%s.R", s))
invisible(loadNamespace("rugarch"))
cat(R.version.string, "|", R.version$platform, "|", osVersion, "\n"); cat("BLAS:", basename(extSoftVersion()[["BLAS"]]), "| LAPACK", La_version(), "\n")
cat("compiler:", tryCatch(system2(Sys.which("g++"), "--version", stdout = TRUE)[1], error = function(e) "not found on PATH"), "\n\n")
p <- sort(setdiff(loadedNamespaces(), rownames(installed.packages(priority = "base")))); for (k in p) cat(sprintf("%-16s %s\n", k, packageVersion(k)))
cat("\nsource files (SHA-256, line endings normalised to LF)\n")
for (f in c("R/shape.R", sprintf("expansion/%s.R", c("calib", "tailfix", "ivrv", "impdens", "garchx", "range", "forward", "report_forward")), "expansion/run_forward.py", "expansion/fetch_long.py", "expansion/range_export.py")) {
  x <- readBin(f, "raw", file.size(f)); x <- x[x != as.raw(13)]; cat(sprintf("%s  %s\n", tools::sha256sum(bytes = x), f)) }
