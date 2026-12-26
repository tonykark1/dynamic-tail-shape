# Multi-horizon study report (PROTOCOL-horizons.md).
#   Rscript --vanilla expansion/report_horizons.R
# Writes expansion/horizons/{contrasts.csv, levels.csv, mcse.csv, finite-m.csv, RESULTS-horizons.md}.
suppressPackageStartupMessages(library(data.table))
res <- Sys.getenv("HZ_RES", "expansion/horizons"); dir.create(res, recursive = TRUE, showWarnings = FALSE)
panels <- c(us = "long-v1", setNames(paste0("intl-v1/", c("uk", "de", "fr", "ch", "nl", "es", "it")), c("uk", "de", "fr", "ch", "nl", "es", "it")))
cols <- c("model", "h", "symbol", "date", "year", "log_density", "fz975", "fz99", "hit975", "hit99", "nonoverlap")
load_stage <- function(dir, mk = names(panels)) rbindlist(lapply(mk, function(k) {
  f <- Sys.glob(file.path("expansion", panels[[k]], dir, "hz-*.rds")); if (!length(f)) return(NULL)
  rbindlist(lapply(f, function(x) readRDS(x)$rows[, ..cols]))[, market := k] }))
P <- load_stage("stageH"); P[, date := as.character(date)]
MC <- load_stage("stageH-mc", "us"); OV <- load_stage("stageH-ov", "us")
if (!nrow(MC)) MC <- NULL; if (!nrow(OV)) OV <- NULL
cat("primary rows", nrow(P), "mc", if (is.null(MC)) 0 else nrow(MC), "overlap", if (is.null(OV)) 0 else nrow(OV), "\n")
H <- sort(unique(P$h))

boot_idx <- function(n, block = 20L, reps = 2000L, seed = 20261201L) {   # identical to report_v8.R
  set.seed(seed); k <- ceiling(n / block)
  sapply(seq_len(reps), function(r) ((as.vector(outer(0:(block - 1L), sample.int(n, k, TRUE), "+")) - 1L) %% n + 1L)[seq_len(n)])
}
contr <- list(c("M3", "M1", "log_density"), c("M3", "M1", "fz975"), c("M3", "M1", "fz99"),
              c("FHS", "M1", "fz975"), c("FHS", "M1", "fz99"), c("FHS", "M3", "fz99"))
# matched cells for one contrast -> date-level series (stock- or market-weighted)
series <- function(X, a, b, m, weight) {
  d <- dcast(X[model %in% c(a, b)], market + symbol + date ~ model, value.var = m)
  d <- d[is.finite(get(a)) & is.finite(get(b))]; d[, v := get(a) - get(b)]
  if (weight == "stock") d[, .(v = mean(v), n = .N), by = date][order(date)]
  else d[, .(v = mean(v), n = .N), by = .(date, market)][, .(v = mean(v), n = sum(n)), by = date][order(date)]
}
ci_rows <- function(X, g, design, weight, blocks_sessions = c(60L, 120L)) {
  out <- list()
  for (hh in sort(unique(X$h))) for (k in contr) {
    s <- series(X[h == hh], k[1], k[2], k[3], weight); if (!nrow(s)) next
    step <- if (design == "primary") hh else 1L
    r <- data.table(group = g, design = design, weight = weight, h = hh, contrast = paste(k[1], "-", k[2]), measure = k[3],
                    estimate = mean(s$v), cells = sum(s$n), dates = nrow(s))
    for (B in blocks_sessions) { IX <- boot_idx(nrow(s), max(1L, as.integer(ceiling(B / step))))
      q <- quantile(colMeans(matrix(s$v[IX], nrow(IX))), c(.025, .975), names = FALSE)
      r[, paste0(c("lower_", "upper_"), B) := as.list(q)] }
    out[[length(out) + 1]] <- r
  }
  rbindlist(out)
}
eu <- setdiff(names(panels), "us")
groups <- list(US = P[market == "us"], Europe = P[market %in% eu], `US and Europe` = P)
groups <- Filter(function(x) nrow(x) > 0, groups); if (is.null(groups$Europe)) groups[["US and Europe"]] <- NULL
C <- list()
for (g in names(groups)) for (w in c("stock", if (g != "US") "market")) C[[length(C) + 1]] <- ci_rows(groups[[g]], g, "primary", w)
if (!is.null(OV)) C[[length(C) + 1]] <- ci_rows(OV[, date := as.character(date)], "US", "overlapping", "stock")
C <- rbindlist(C, fill = TRUE); fwrite(C, file.path(res, "contrasts.csv"))

# levels and breach rates on the cells matched across all three models
lev <- rbindlist(lapply(names(groups), function(g) { X <- groups[[g]]
  ok <- X[, .(ok = all(is.finite(fz99) & is.finite(fz975)) && .N == 3L), by = .(market, symbol, date, h)][ok == TRUE]
  X <- merge(X, ok[, .(market, symbol, date, h)], by = c("market", "symbol", "date", "h"))
  X[, .(cells = .N, log_density = mean(log_density), fz975 = mean(fz975), fz99 = mean(fz99),
        breach975 = mean(hit975), breach99 = mean(hit99)), by = .(h, model)][, group := g] }))
fwrite(lev, file.path(res, "levels.csv"))

# Monte Carlo error from the replicate years (US): per-cell variance of each contrast, then the pooled MCSE
mcse <- NULL; fm <- NULL
if (!is.null(MC)) {
  MC[, date := as.character(date)]
  mcse <- rbindlist(lapply(sort(unique(MC$h)), function(hh) rbindlist(lapply(contr, function(k) {
    cell <- function(X) { d <- dcast(X[h == hh & model %in% k[1:2]], symbol + date ~ model, value.var = k[3])
      d[is.finite(get(k[1])) & is.finite(get(k[2])), .(symbol, date, v = get(k[1]) - get(k[2]))] }
    m <- merge(cell(P[market == "us" & year %in% unique(MC$year)]), cell(MC), by = c("symbol", "date"))
    var_mc <- mean((m$v.x - m$v.y)^2) / 2
    s <- series(P[market == "us" & h == hh], k[1], k[2], k[3], "stock")
    data.table(h = hh, contrast = paste(k[1], "-", k[2]), measure = k[3], replicate_cells = nrow(m),
               cell_mc_sd = sqrt(var_mc), mcse = sqrt(var_mc * sum(1 / s$n)) / nrow(s),
               rep_years_primary = mean(m$v.x), rep_years_replicate = mean(m$v.y)) }))))
  fwrite(mcse, file.path(res, "mcse.csv"))
}
if (!is.null(OV)) {   # finite-M gauge: M = 250 (overlapping run) minus M = 1000 (primary) on the same non-overlapping origins
  OV[, date := as.character(date)]
  m <- merge(P[market == "us" & h > 1], OV[nonoverlap == TRUE], by = c("model", "h", "symbol", "date"))
  fm <- m[is.finite(fz99.x) & is.finite(fz99.y), .(cells = .N, log_density = mean(log_density.y - log_density.x),
           fz975 = mean(fz975.y - fz975.x), fz99 = mean(fz99.y - fz99.x)), by = .(h, model)]
  fwrite(fm, file.path(res, "finite-m.csv"))
}

# Deviation 1 (post hoc): Richardson-corrected US contrasts and the M = 250 / 1,000 / 4,000 ladder
M4 <- load_stage("stageH-m4000", "us"); if (!nrow(M4)) M4 <- NULL
rich <- NULL; ladder <- NULL
if (!is.null(OV)) {
  cellv <- function(X, k, hh) { d <- dcast(X[h == hh & model %in% k[1:2]], symbol + date ~ model, value.var = k[3])
    d[is.finite(get(k[1])) & is.finite(get(k[2])), .(symbol, date, v = get(k[1]) - get(k[2]))] }
  Pus <- P[market == "us" & h > 1]; Ov <- OV[nonoverlap == TRUE]
  rich <- rbindlist(lapply(sort(unique(Pus$h)), function(hh) rbindlist(lapply(contr, function(k) {
    m <- merge(cellv(Pus, k, hh), cellv(Ov, k, hh), by = c("symbol", "date"))[, vc := v.x - (v.y - v.x) / 3]
    s <- m[, .(v = mean(vc), n = .N), by = date][order(date)]
    IX <- boot_idx(nrow(s), max(1L, as.integer(ceiling(60 / hh)))); q <- quantile(colMeans(matrix(s$v[IX], nrow(IX))), c(.025, .975), names = FALSE)
    data.table(h = hh, contrast = paste(k[1], "-", k[2]), measure = k[3], cells = nrow(m),
               m1000 = m[, mean(v.x)], m250 = m[, mean(v.y)], estimate = mean(s$v), lower_60 = q[1], upper_60 = q[2]) }))))
  fwrite(rich, file.path(res, "richardson.csv"))
  if (!is.null(M4)) {
    M4[, date := as.character(date)]; yrs <- unique(M4$year)
    ladder <- rbindlist(lapply(sort(unique(M4$h)), function(hh) rbindlist(lapply(contr, function(k) {
      m <- Reduce(function(a, b) merge(a, b, by = c("symbol", "date")),
                  list(cellv(Pus[year %in% yrs], k, hh)[, .(symbol, date, v1000 = v)], cellv(Ov[year %in% yrs], k, hh)[, .(symbol, date, v250 = v)],
                       cellv(M4, k, hh)[, .(symbol, date, v4000 = v)]))
      data.table(h = hh, contrast = paste(k[1], "-", k[2]), measure = k[3], cells = nrow(m), v250 = mean(m$v250), v1000 = mean(m$v1000),
                 v4000 = mean(m$v4000), v4000_pred = mean(m$v1000 - (m$v250 - m$v1000) / 4), limit_pred = mean(m$v1000 - (m$v250 - m$v1000) / 3),
                 mcse_4000_vs_pred = sd(m$v4000 - m$v1000) / sqrt(nrow(m))) }))))
    lv <- rbindlist(lapply(c(250, 1000, 4000), function(M) { X <- switch(as.character(M), `250` = Ov[year %in% yrs], `1000` = Pus[year %in% yrs], `4000` = M4)
      X[, .(M = M, cells = .N, log_density = mean(log_density), fz975 = mean(fz975), fz99 = mean(fz99), breach99 = mean(hit99)), by = .(h, model)] }))
    ladder <- list(contrasts = ladder, levels = lv)
    fwrite(ladder$contrasts, file.path(res, "m-ladder-contrasts.csv")); fwrite(lv, file.path(res, "m-ladder-levels.csv"))
  }
}

f5 <- function(x) sprintf("%+.5f", x)
fcell <- function(r, B = 60) if (!nrow(r)) "" else { lo <- r[[paste0("lower_", B)]]; hi <- r[[paste0("upper_", B)]]
  sprintf("%s [%s, %s]%s", f5(r$estimate), f5(lo), f5(hi), if (lo > 0 || hi < 0) "*" else "") }
tab <- function(g, dsg, w) {
  X <- C[group == g & design == dsg & weight == w]; if (!nrow(X)) return(character())
  hs <- sort(unique(X$h)); key <- unique(X[, .(contrast, measure)])
  c(paste0("| Contrast | Measure | ", paste0("h = ", hs, collapse = " | "), " |"), paste0("|---|---|", strrep("---|", length(hs))),
    vapply(seq_len(nrow(key)), function(i) paste0("| ", key$contrast[i], " | ", key$measure[i], " | ",
      paste(vapply(hs, function(hh) fcell(X[h == hh & contrast == key$contrast[i] & measure == key$measure[i]]), ""), collapse = " | "), " |"), ""),
    "", sprintf("Matched cells by h: %s. Dates by h: %s.",
      paste(vapply(hs, function(hh) format(max(X[h == hh]$cells), big.mark = ","), ""), collapse = ", "),
      paste(vapply(hs, function(hh) format(max(X[h == hh]$dates), big.mark = ","), ""), collapse = ", ")), "")
}
L <- c("# Multi-horizon study: results (tables generated by expansion/report_horizons.R)", "",
  "Retrospective: every stock-year was scored before at h = 1. See PROTOCOL-horizons.md. Differences are A − B; negative favours A for FZ0, positive favours A for log score. 95% circular block bootstrap of date means (60-session blocks, 2,000 reps, seed 20261201); * = interval excludes 0. 120-session intervals are in `contrasts.csv`. FZ0 values at different h are h-day losses, not per-day quantities.", "")
for (g in names(groups)) for (w in c("stock", if (g != "US") "market"))
  L <- c(L, sprintf("## %s, primary design (non-overlapping blocks), %s-weighted", g, w), "", tab(g, "primary", w))
if (!is.null(OV)) L <- c(L, "## US, secondary design (every daily origin, M = 250), stock-weighted", "", tab("US", "overlapping", "stock"))
L <- c(L, "## Breach rates and score levels (cells matched across M1, M3 and FHS)", "",
  "| Group | h | Model | Cells | Breach 97.5% | Breach 99% | FZ0 97.5% | FZ0 99% |", "|---|---|---|---|---|---|---|---|",
  lev[order(group, h, model), sprintf("| %s | %d | %s | %s | %.2f%% | %.2f%% | %.4f | %.4f |", group, h, model, format(cells, big.mark = ","),
    100 * breach975, 100 * breach99, fz975, fz99)], "")
if (!is.null(mcse)) L <- c(L, "## Monte Carlo error (US, replicate years divisible by 4, second seed stream)", "",
  "| h | Contrast | Measure | Replicate cells | Per-cell MC sd | MCSE of pooled estimate | Rep. years, seed 0 | Rep. years, seed 2 |", "|---|---|---|---|---|---|---|---|",
  mcse[, sprintf("| %d | %s | %s | %s | %.5f | %.6f | %s | %s |", h, contrast, measure, format(replicate_cells, big.mark = ","), cell_mc_sd, mcse,
    f5(rep_years_primary), f5(rep_years_replicate))], "")
if (!is.null(fm)) L <- c(L, "## Finite-path gauge (US): M = 250 minus M = 1,000 on the same non-overlapping origins", "",
  "| h | Model | Cells | Log score | FZ0 97.5% | FZ0 99% |", "|---|---|---|---|---|---|",
  fm[order(h, model), sprintf("| %d | %s | %s | %s | %s | %s |", h, model, format(cells, big.mark = ","), f5(log_density), f5(fz975), f5(fz99))], "")
if (!is.null(rich)) L <- c(L, "## Deviation 1 (post hoc): US contrasts corrected for finite-path bias", "",
  "Cell by cell, v_corr = v_1000 − (v_250 − v_1000)/3 (Richardson extrapolation assuming bias proportional to 1/M), on primary origins, stock-weighted, 60-session block bootstrap.", "",
  "| h | Contrast | Measure | Cells | M = 250 | M = 1,000 | Corrected [95% CI] |", "|---|---|---|---|---|---|---|",
  rich[, sprintf("| %d | %s | %s | %s | %s | %s | %s [%s, %s]%s |", h, contrast, measure, format(cells, big.mark = ","), f5(m250), f5(m1000),
    f5(estimate), f5(lower_60), f5(upper_60), ifelse(lower_60 > 0 | upper_60 < 0, "*", ""))], "")
if (!is.null(ladder)) L <- c(L, "## Deviation 1 (post hoc): M = 250 / 1,000 / 4,000 ladder on US 2000, 2008, 2016, 2024", "",
  "Cell means (not date means). 'Predicted' is v_1000 − (v_250 − v_1000)/4, the M = 4,000 value implied by a 1/M bias.", "",
  "| h | Contrast | Measure | Cells | M = 250 | M = 1,000 | M = 4,000 | Predicted 4,000 | MCSE (4,000 − 1,000) |", "|---|---|---|---|---|---|---|---|---|",
  ladder$contrasts[, sprintf("| %d | %s | %s | %s | %s | %s | %s | %s | %.5f |", h, contrast, measure, format(cells, big.mark = ","), f5(v250), f5(v1000), f5(v4000), f5(v4000_pred), mcse_4000_vs_pred)], "",
  "| h | Model | M | Log score | FZ0 97.5% | FZ0 99% | Breach 99% |", "|---|---|---|---|---|---|---|",
  ladder$levels[order(h, model, M), sprintf("| %d | %s | %d | %.5f | %.5f | %.5f | %.2f%% |", h, model, M, log_density, fz975, fz99, 100 * breach99)], "")
writeLines(L, file.path(res, "RESULTS-horizons.md")); cat("written", file.path(res, "RESULTS-horizons.md"), "\n")
