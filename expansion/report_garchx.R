# Report for expansion/PROTOCOL-garchx.md. Rscript --vanilla expansion/report_garchx.R
# Reads garchx and impdens stage files, the Part B network outputs and the stored v9-4/v9-5 scores. Writes aggregates only:
# expansion/garchx/{contrasts.csv, levels.csv, fits.csv, by-year.csv, RESULTS-garchx.md}. Parts that are not finished are left out and named.
source("R/shape.R"); suppressPackageStartupMessages(library(data.table))
res <- "expansion/garchx"; ms <- c("log_density", "fz975", "fz99", "hit99"); years <- 2021:2026
BI <- list()
boot <- function(v, block = 20L) {   # 95% from 2,000 reps as elsewhere, Bonferroni (0.05 / 8) from 20,000
  n <- length(v); k <- ceiling(n / block); key <- as.character(n)
  one <- function(reps) { set.seed(20261201L); cs <- c(0, cumsum(c(v, v)))   # block sums by cumulative sums, same draws as boot_ci
    last <- n - (k - 1L) * block
    vapply(seq_len(reps), function(r) { s <- sample.int(n, k, TRUE); (sum(cs[s[-k] + block] - cs[s[-k]]) + cs[s[k] + last] - cs[s[k]]) / n }, 0.) }
  c(quantile(one(2000L), c(.025, .975), names = FALSE), quantile(one(20000L), c(.05 / 16, 1 - .05 / 16), names = FALSE))
}
widen <- function(d) dcast(d, date + symbol + year ~ model, value.var = ms)
load_cpu <- function(lag) { sfx <- if (lag == 1L) "stage" else "stage-lag2"
  f <- file.path(res, sfx, sprintf("garchx-%d.rds", years)); if (!all(file.exists(f))) { cat("CPU lag", lag, "incomplete\n"); return(NULL) }
  G <- lapply(f, readRDS); I <- lapply(file.path("expansion/impdens", sfx, sprintf("impdens-%d.rds", years)), readRDS)
  g <- rbindlist(lapply(G, `[[`, "rows")); i <- rbindlist(lapply(I, `[[`, "rows"))[model %in% c("M1", "M3", "V2", "V2G")]
  w <- merge(widen(g), widen(i), by = c("date", "symbol", "year")); stopifnot(nrow(w) == g[model == "GX", .N], nrow(w) == i[model == "M1", .N], !anyNA(w))
  list(w = w, fits = rbindlist(lapply(G, `[[`, "fits"))) }
load_net <- function(loss, name) {   # network output is session-major over test sessions, seed mean first (lstm_v9.py)
  f <- sprintf("%s/lstm-%s/final/%d.nu.bin", res, loss, years); if (!all(file.exists(f))) { cat("network", loss, "incomplete\n"); return(NULL) }
  widen(rbindlist(lapply(seq_along(years), function(q) { o <- readRDS(sprintf("%s/lstm-inputs/%d.sig.rds", res, years[q])); n <- nrow(o$z); p <- ncol(o$z); nt <- n - 1000L
    raw <- readBin(f[q], "double", file.size(f[q]) / 8); stopifnot(length(raw) == 11L * nt * p)
    v <- matrix(NA_real_, n, p); v[1001:n, ] <- matrix(raw[seq_len(nt * p)], nt, p, byrow = TRUE)
    r <- as.data.table(evaluate(o$z, o$mu, o$sig, v, 1001:n))
    r[, .(date = o$dates[i - 1000L], symbol = o$symbols[asset], year = years[q], model = name, log_density, fz975, fz99, hit99)] }))) }
old_net <- function(root, name) { d <- fread(file.path("expansion/v9-lstm", root, "scores/matched.csv.gz"))[year >= 2021]
  k <- paste0(ms, "_M4E"); d <- d[, c("date", "symbol", "year", k), with = FALSE]; setnames(d, k, paste0(ms, "_", name)); d[, date := as.Date(date)] }

lab <- function(k) if (length(k) == 5) sprintf("(%s - %s) - (%s - %s)", k[2], k[3], k[4], k[5]) else paste(k[2], "-", k[3])
contrast <- function(w, K, set) rbindlist(lapply(seq_along(K), function(j) { k <- K[[j]]; id <- names(K)[j]
  col <- function(m) w[[paste0(k[1], "_", m)]]; x <- col(k[2]) - col(k[3]); if (length(k) == 5) x <- x - (col(k[4]) - col(k[5]))
  rbindlist(lapply(c("all", "2024-2026"), function(s) { sel <- s == "all" | w$year >= 2024
    d <- data.table(date = w$date, x = x)[sel, .(x = mean(x)), by = date][order(date)]; q <- boot(d$x)
    data.table(set = set, id = id, measure = k[1], contrast = lab(k), subset = s, estimate = mean(d$x), lower = q[1], upper = q[2], lower_bonf = q[3], upper_bonf = q[4], dates = nrow(d)) })) }))
levels_of <- function(w, set) { m <- sub("^log_density_", "", grep("^log_density_", names(w), value = TRUE))
  data.table(set = set, model = m, stock_days = nrow(w), t(vapply(m, function(k) vapply(ms, function(q) mean(w[[paste0(q, "_", k)]]), 0.), numeric(4)))) }
L <- "log_density"
KA <- list(G1 = c(L, "GX", "M1"), G2 = c(L, "V2R", "V2"), G3 = c(L, "GX", "V2"), G4 = c(L, "GXG", "GX", "M3", "M1"), G5 = c("fz99", "GXG", "GX", "M3", "M1"),
  c(L, "V2RG", "V2R", "M3", "M1"), c("fz99", "V2RG", "V2R", "M3", "M1"), c(L, "M3", "M1"), c(L, "GXG", "GX"), c(L, "V2RG", "V2R"), c(L, "V2", "M1"),
  c("fz99", "M3", "M1"), c("fz99", "GXG", "GX"), c("fz99", "V2RG", "V2R"), c("fz99", "GX", "M1"), c("fz99", "V2", "M1"), c("fz99", "GX", "V2"), c("fz99", "V2R", "V2"),
  c("fz975", "GX", "M1"), c("fz975", "GX", "V2"), c("fz975", "V2R", "V2"), c("fz975", "GXG", "GX"), c("fz975", "V2RG", "V2R"))
KB <- list(N1 = c(L, "Lnll", "V2G"), N2 = c("fz99", "Lfz", "V2"), N3 = c("fz99", "Lfz", "V2G", "M4F", "M3"),
  c("fz99", "Lfz", "V2G"), c("fz99", "M4F", "M3"), c("fz99", "M4F", "M1"), c("fz99", "Lnll", "V2G"), c("fz99", "Lnll", "V2"), c("fz99", "Lfz", "Lnll"), c("fz99", "V2G", "V2"),
  c(L, "Lnll", "V2"), c(L, "V2G", "V2"), c(L, "Lfz", "V2"), c(L, "Lfz", "V2G"), c(L, "M4G", "M3"), c("fz975", "Lfz", "V2"), c("fz975", "Lfz", "V2G"), c("fz975", "Lnll", "V2G"))
C <- list(); V <- list(); F <- list(); Y <- list()
for (lag in 1:2) { a <- load_cpu(lag); if (is.null(a)) next
  C[[lag]] <- contrast(a$w, KA, paste("A lag", lag)); V[[lag]] <- levels_of(a$w, paste("A lag", lag)); F[[lag]] <- a$fits; if (lag == 1L) A1 <- a$w }
n1 <- load_net("nll", "Lnll"); n2 <- load_net("fz", "Lfz")
if (!is.null(n1) && !is.null(n2)) {
  k <- c("date", "symbol", "year"); I <- widen(rbindlist(lapply(sprintf("expansion/impdens/stage/impdens-%d.rds", years), function(f) readRDS(f)$rows))[model %in% c("M1", "M3", "V2", "V2G")])
  w <- Reduce(function(a, b) merge(a, b, by = k), list(I, n1, n2, old_net("gas", "M4G"), old_net("gas-fz", "M4F")))
  cat("Part B matched", nrow(w), "of", nrow(I), "stock-days\n"); stopifnot(!anyNA(w), nrow(w) >= .99 * nrow(I))
  C[[3]] <- contrast(w, KB, "B"); V[[3]] <- levels_of(w, "B"); B1 <- w }
C <- rbindlist(C); V <- rbindlist(V)
old <- fread("expansion/impdens/contrasts.csv")[subset == "all"]   # contrasts shared with the impdens report must reproduce it
old[, `:=`(set = fifelse(stage == "stage", "A lag 1", "A lag 2"), measure = fifelse(measure == "log", "log_density", measure))]
chk <- merge(C[subset == "all"], old[, .(set, measure, contrast, e0 = estimate, l0 = lower, u0 = upper)], by = c("set", "measure", "contrast"))
cat("shared contrasts", nrow(chk), "max deviation", chk[, max(abs(c(estimate - e0, lower - l0, upper - u0)))], "\n")
stopifnot(nrow(chk) > 0, chk[, max(abs(c(estimate - e0, lower - l0, upper - u0)))] < 1e-9)
 fwrite(C, file.path(res, "contrasts.csv")); fwrite(V, file.path(res, "levels.csv"))
if (length(F)) { F <- rbindlist(F); fwrite(F, file.path(res, "fits.csv")) }
yr <- function(w, k) w[, .(contrast = lab(k), measure = k[1], x = { a <- get(paste0(k[1], "_", k[2])) - get(paste0(k[1], "_", k[3])); mean(a) }), by = year]
Y <- rbindlist(c(if (exists("A1")) lapply(list(c(L, "GX", "V2"), c(L, "V2R", "V2"), c("fz99", "GX", "V2"), c("fz99", "GXG", "GX"), c("fz99", "V2RG", "V2R")), yr, w = A1),
  if (exists("B1")) lapply(list(c("fz99", "Lfz", "V2"), c("fz99", "Lfz", "V2G"), c("fz99", "M4F", "M3"), c(L, "Lnll", "V2G")), yr, w = B1)))
if (nrow(Y)) fwrite(Y, file.path(res, "by-year.csv"))

f <- function(r) sprintf("%+.5f [%+.5f, %+.5f]%s", r$estimate, r$lower, r$upper, ifelse(r$lower > 0 | r$upper < 0, "\\*", ""))
md <- c("# Refitted GARCH-X and a neural shape on the implied-volatility scale (generated by expansion/report_garchx.R)", "",
  "US stocks, test years 2021 to 2026, all inspected before, so retrospective (PROTOCOL-garchx.md). Log score: higher is better. FZ0: lower is better. Date-level means, 20-session circular block bootstrap. \\* marks a 95% interval that excludes zero.")
for (s in unique(C$set)) { d <- C[set == s]; md <- c(md, "", sprintf("## %s (%s stock-days, %d dates)", s, format(V[set == s]$stock_days[1], big.mark = ","), d$dates[1]), "",
  "| Id | Measure | Contrast | All years | Bonferroni interval | 2024 to 2026 |", "|---|---|---|---:|---:|---:|")
  a <- d[subset == "all"]; b <- d[subset != "all"]
  md <- c(md, sprintf("| %s | %s | %s | %s | %s | %s |", a$id, a$measure, a$contrast, f(a), ifelse(a$id == "", "", sprintf("[%+.5f, %+.5f]", a$lower_bonf, a$upper_bonf)), f(b)), "",
    "| Model | Log score | FZ0 97.5% | FZ0 99% | Breach 99% |", "|---|---:|---:|---:|---:|", V[set == s, sprintf("| %s | %.5f | %.5f | %.5f | %.2f%% |", model, log_density, fz975, fz99, 100 * hit99)]) }
if (is.data.table(F)) md <- c(md, "", "## Fits (`fits.csv`)", "", "```", capture.output(print(t(F[, lapply(.SD, round, 4)]))), "```")
writeLines(md, file.path(res, "RESULTS-garchx.md")); cat("garchx report written\n")
