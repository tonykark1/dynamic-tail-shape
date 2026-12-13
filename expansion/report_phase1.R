# Part 3 Phase 1 report (PROTOCOL-phase1.md). Run from the repository root: Rscript --vanilla expansion/report_phase1.R
suppressPackageStartupMessages(library(data.table))
source("expansion/sim_phase1.R")   # DGP table and constants only (no mode argument)
res <- out
load_dir <- function(sub) { fs <- Sys.glob(file.path(res, sub, "*.rds")); if (!length(fs)) return(NULL)
  lapply(fs, readRDS) }
A <- load_dir("tasks"); stopifnot(length(A) > 0)
SA <- rbindlist(lapply(A, `[[`, "scores")); SA[, nll := -log_density]
B <- load_dir("tasksB"); SB <- if (length(B)) rbindlist(lapply(B, `[[`, "scores"))[, nll := -log_density] else NULL
lab <- DGP[, .(iD, fam, a, b, label = fifelse(fam == "C", "C: constant nu = 6", fifelse(fam == "G", sprintf("G: GAS A = %.1f", a),
  fifelse(fam == "L", sprintf("L: phi = %.3f, s = %.2f", a, b), sprintf("R: p = %.3f", a)))))]
M <- c(fz99 = "fz99", fz975 = "fz975", log = "nll")

contr <- list(`Fstar - Ohist` = c("Fstar", "Ohist"), `Ohist - Ostate` = c("Ohist", "Ostate"), `Fstar - DT` = c("Fstar", "DT"),
  `DT - Dstar` = c("DT", "Dstar"), `Dstar - Ohist` = c("Dstar", "Ohist"), `Fstar - XT` = c("Fstar", "XT"), `XT - Xstar` = c("XT", "Xstar"),
  `Xstar - Ohist` = c("Xstar", "Ohist"), `Xstar - Dstar` = c("Xstar", "Dstar"), `FT - Fstar` = c("FT", "Fstar"),
  `DT - FT` = c("DT", "FT"), `XT - FT` = c("XT", "FT"), `RT - FT` = c("RT", "FT"), `DE - FE` = c("DE", "FE"))
cell_stats <- function(S, cs, extra = NULL) {
  rbindlist(lapply(names(M), function(m) {
    W <- dcast(S, iD + T + N + rep ~ model, value.var = M[[m]])
    rbindlist(lapply(names(cs), function(k) { x <- W[, .(iD, T, N, rep, d = get(cs[[k]][1]) - get(cs[[k]][2]))]
      x[, .(measure = m, contrast = k, mean = mean(d), mcse = sd(d) / sqrt(.N), reps = .N), by = .(iD, T, N)] }))
  }))
}
C <- cell_stats(SA, contr)
# misspecification interaction, paired within replication
W <- lapply(M, function(v) dcast(SA, iD + T + N + rep ~ model, value.var = v))
C <- rbind(C, rbindlist(lapply(names(M), function(m) W[[m]][, .(d = (DE - FE) - (DT - FT)), by = .(iD, T, N, rep)][,
  .(measure = m, contrast = "(DE - FE) - (DT - FT)", mean = mean(d), mcse = sd(d) / sqrt(.N), reps = .N), by = .(iD, T, N)])))
C[, class := fifelse(mean < -2 * mcse, "dynamic wins", fifelse(mean > 2 * mcse, "fixed wins", "comparable"))]
C <- merge(C, lab[, .(iD, label)], by = "iD")
if (!is.null(SB)) {
  CB <- cell_stats(SB, list(`DG - FG` = c("DG", "FG"), `XG - FG` = c("XG", "FG")))
  # interaction with stage A (different replications, so not paired): difference of means, MCSEs combined
  CA <- C[contrast == "DT - FT", .(iD, T, N, measure, mA = mean, sA = mcse)]
  CB <- merge(CB, lab[, .(iD, label)], by = "iD")
  CI <- merge(CB[contrast == "DG - FG"], CA, by = c("iD", "T", "N", "measure"))[, .(iD, T, N, measure, label,
    contrast = "(DG - FG) - (DT - FT), unpaired", mean = mean - mA, mcse = sqrt(mcse^2 + sA^2), reps)]
  CB <- rbind(CB, CI, fill = TRUE)
  CB[, class := fifelse(mean < -2 * mcse, "dynamic wins", fifelse(mean > 2 * mcse, "fixed wins", "comparable"))]
  fwrite(CB, file.path(res, "contrasts-stageB.csv"))
}
fwrite(C, file.path(res, "contrasts.csv"))
dec <- dcast(C[contrast %in% c("Fstar - Ohist", "Ohist - Ostate", "Fstar - DT", "DT - Dstar", "Dstar - Ohist", "Fstar - XT", "XT - Xstar", "Xstar - Ohist")],
  iD + label + T + N + measure ~ contrast, value.var = "mean")
fwrite(dec, file.path(res, "decomposition.csv"))
# GAS parameter recovery
AB <- rbindlist(lapply(A, function(o) { k <- 0; rbindlist(lapply(o$ab, function(r) { k <<- k + 1
  rbindlist(lapply(names(r), function(f) data.table(filt = f, Ahat = r[[f]][1], Bhat = r[[f]][2], Axhat = r[[f]][3], Bxhat = r[[f]][4]))) })) }))
key <- rbindlist(lapply(A, function(o) o$scores[model == "Ohist", .(iD, T, N, rep)]))
stopifnot(nrow(AB) == 2 * nrow(key)); AB <- cbind(key[rep(seq_len(.N), each = 2)], AB)
ABs <- AB[, .(Ahat = mean(Ahat), Bhat = mean(Bhat), zeroA = mean(Ahat == 0), Axhat = mean(Axhat), Bxhat = mean(Bxhat), zeroAx = mean(Axhat == 0)), by = .(iD, T, N, filt)]
pop <- rbindlist(lapply(Sys.glob(file.path(res, "population", "*.rds")), readRDS))
fwrite(merge(ABs, pop, by = "iD"), file.path(res, "ab-recovery.csv")); fwrite(pop, file.path(res, "population.csv"))

# ---- phase diagrams: rows = DGPs, columns = T, one figure per contrast, measure and N
cols <- c(`dynamic wins` = "#2a9d8f", comparable = "#e9e9e9", `fixed wins` = "#e76f51")
phase_fig <- function(k, m, n, file) {
  x <- C[contrast == k & measure == m & N == n]; labs <- lab$label; nr <- length(labs); Ts <- sort(unique(x$T))
  png(file, width = 1500, height = 300 + 60 * nr, res = 150); par(mar = c(4, 15, 4, 1))
  plot(NA, xlim = c(.5, length(Ts) + .5), ylim = c(nr + .5, .5), axes = FALSE, xlab = "training days T", ylab = "",
    main = sprintf("%s, %s, N = %d (cell text: mean x 1000)", k, if (m == "log") "log score (sign flipped)" else toupper(m), n))
  axis(1, at = seq_along(Ts), labels = Ts, tick = FALSE); axis(2, at = seq_len(nr), labels = labs, las = 1, tick = FALSE, cex.axis = .8)
  for (i in seq_len(nr)) for (j in seq_along(Ts)) { r <- x[iD == lab$iD[i] & T == Ts[j]]; if (!nrow(r)) next
    rect(j - .48, i - .45, j + .48, i + .45, col = cols[[r$class]], border = NA)
    text(j, i, sprintf("%+.2f", 1000 * r$mean), cex = .7) }
  # Keep the legend in the blank strip between the title and the heatmap.
  legend("top", inset = c(0, -.025), xpd = TRUE, horiz = TRUE, fill = cols, legend = names(cols), bty = "n", cex = .8)
  dev.off()
}
for (n in NS) for (m in c("fz99", "log")) for (k in c("DT - FT", "XT - FT", "DE - FE"))
  phase_fig(k, m, n, file.path(res, sprintf("phase-%s-%s-N%d.png", gsub("[^A-Za-z]", "", k), m, n)))

# ---- markdown
f3 <- function(m, s) sprintf("%+.4f (%.4f)%s", m, s, ifelse(abs(m) > 2 * s, "*", ""))
grid_md <- function(k, m, n) { x <- C[contrast == k & measure == m & N == n]; if (!nrow(x)) return("(no cells)")
  w <- dcast(x[, .(label, iD, T, v = f3(mean, mcse))], iD + label ~ T, value.var = "v")
  c(sprintf("| DGP | %s |", paste0("T = ", names(w)[-(1:2)], collapse = " | ")), sprintf("|---|%s|", paste(rep("---:", ncol(w) - 2), collapse = "|")),
    apply(w, 1, function(r) sprintf("| %s | %s |", r[["label"]], paste(r[-(1:2)], collapse = " | ")))) }
L <- c("# Part 3 Phase 1: oracle decomposition and phase diagram (generated by expansion/report_phase1.R)", "",
  sprintf("Known-truth simulation; see PROTOCOL-phase1.md. Stage A: %d cells, %d replications in total. Cells show mean (Monte Carlo SE over replications); * = |mean| > 2 MCSE. Positive = first model worse (log score sign-flipped).",
    uniqueN(SA[, .(iD, T, N)]), uniqueN(SA[, .(iD, T, N, rep)])), "",
  "## Phase-diagram counts (DT - FT)", "")
cnt <- dcast(C[contrast %in% c("DT - FT", "XT - FT", "DE - FE") & measure %in% c("fz99", "log")], contrast + measure + N ~ class, fun.aggregate = length)
L <- c(L, knitr_free <- c(paste("|", paste(names(cnt), collapse = " | "), "|"), paste0("|", paste(rep("---", ncol(cnt)), collapse = "|"), "|"),
  apply(cnt, 1, function(r) paste("|", paste(r, collapse = " | "), "|"))), "")
for (n in NS) for (m in c("fz99", "log")) for (k in c("DT - FT", "XT - FT", "DE - FE", "Fstar - Ohist", "Ohist - Ostate", "Dstar - Ohist", "Xstar - Dstar"))
  L <- c(L, sprintf("## %s, %s, N = %d", k, m, n), "", grid_md(k, m, n), "")
if (!is.null(SB)) { L <- c(L, "## Stage B (GJR-estimated volatility, N = 50)", "", "| DGP | T | measure | contrast | mean (MCSE) | reps |", "|---|---:|---|---|---:|---:|",
  CB[order(iD, T, measure, contrast), sprintf("| %s | %d | %s | %s | %s | %d |", label, T, measure, contrast, f3(mean, mcse), reps)], "",
  sprintf("GJR fits that fell back to EWMA: %d.", sum(vapply(B, function(o) as.numeric(o$fb), 0.)))) }
L <- c(L, "", "Population parameters (4 x 50,000 days, true sigma):", "", "| DGP | nu* | A* | B* (cap 0.98) | A*x | B*x (cap 0.999) |", "|---|---:|---:|---:|---:|---:|",
  merge(pop, lab, by = "iD")[order(iD), sprintf("| %s | %.3f | %.3f | %.4f | %.3f | %.4f |", label, nu_star, A_star, B_star, Ax_star, Bx_star)])
writeLines(L, file.path(res, "RESULTS-phase1.md"))
cat("report written:", nrow(C), "contrast cells\n")
