# Simulation v2 (expansion/PROTOCOL-sim2.md). One task = one cell x one replication of 30 simulated stocks.
#   Rscript --vanilla expansion/sim2.R FAMILY STRENGTH NTRAIN CELL REP      FAMILY in {E, G}
suppressPackageStartupMessages(library(data.table))
source("R/shape.R"); source("expansion/joint.R"); joint_load(tempfile("cpp"))
out <- Sys.getenv("EXP_OUT", "expansion/sim2-v1")
arg <- commandArgs(TRUE); fam <- arg[1]; strength <- as.numeric(arg[2]); n_train <- as.integer(arg[3])
cell <- as.integer(arg[4]); rep <- as.integer(arg[5])
path <- file.path(out, "tasks", sprintf("c%02d-r%03d.rds", cell, rep))
if (file.exists(path)) quit(save = "no")
n_test <- 250L; burn <- 250L; n <- n_train + n_test; K <- 30L; B_true <- .95
set.seed(400000L + 1000L * cell + rep)

gjr <- function(x) {   # identical specification and admissibility rules to expansion/worker.R and sim_mechanism.R
  spec <- rugarch::ugarchspec(variance.model = list(model = "gjrGARCH", garchOrder = c(1, 1)),
    mean.model = list(armaOrder = c(0, 0), include.mean = TRUE), distribution.model = "std")
  for (solver in c("solnp", "nlminb")) {
    f <- tryCatch(suppressWarnings(rugarch::ugarchfit(spec, x, solver = solver)), error = function(e) NULL)
    if (!is.null(f) && f@fit$convergence == 0) {
      c <- rugarch::coef(f); g <- c[["gamma1"]]
      if (all(is.finite(c)) && c[["omega"]] > 0 && min(c[["alpha1"]], c[["alpha1"]] + g, c[["beta1"]]) >= 0 &&
          c[["alpha1"]] + g / 2 + c[["beta1"]] < 1) return(list(coef = c, sigma = as.numeric(rugarch::sigma(f))))
    }
  }
  NULL
}
gjr_path <- function(y, f) {
  c <- f$coef; g <- c[["gamma1"]]; sig <- c(f$sigma, numeric(n_test)); h <- tail(f$sigma, 1)^2
  for (i in (n_train + 1L):n) { e1 <- y[i - 1L] - c[["mu"]]; h <- c[["omega"]] + (c[["alpha1"]] + g * (e1 < 0)) * e1^2 + c[["beta1"]] * h; sig[i] <- sqrt(h) }
  sig
}
sim_G <- function(N) {   # GJR-GARCH variance, unit-variance t innovations with two-stage GAS shape (same score() and link as M3)
  s <- runif(1, 1.1, 2.4); a1 <- runif(1, .02, .06); g1 <- runif(1, .05, .15); pers <- runif(1, .95, .99)
  b1 <- pers - a1 - g1 / 2; om <- s^2 * (1 - pers); eb <- eta(runif(1, 4, 9)); mu <- .04
  y <- numeric(N); logf <- numeric(N); h <- s^2; e <- eb
  for (t in seq_len(N)) {
    v <- shape(e); z <- rt(1, v) * sqrt((v - 2) / v); y[t] <- mu + sqrt(h) * z
    logf[t] <- lf(z, v) - .5 * log(h)
    h <- om + (a1 + g1 * (z < 0)) * h * z^2 + b1 * h
    e <- (1 - B_true) * eb + B_true * e + strength * score(z, e)
  }
  list(y = y, logf = logf)
}

t0 <- proc.time()[3]
if (fam == "E") {
  truth <- lapply(seq_len(K), function(k) c(.04, log(runif(1, 1.1, 2.4)), runif(1, .96, .99), runif(1, .03, .06),
                                           runif(1, .01, .04), eta(runif(1, 4, 9)), strength, B_true, 0))
  Y <- sapply(truth, function(p) tail(joint_sim(p, burn + n, p[2])$y, n))
  oracle <- sapply(seq_len(K), function(k) joint_path(Y[, k], truth[[k]], n_train)$logf[(n_train + 1L):n])
} else {
  S <- lapply(seq_len(K), function(k) sim_G(burn + n))
  Y <- sapply(S, function(s) tail(s$y, n)); oracle <- sapply(S, function(s) tail(s$logf, n_test))
}
test <- (n_train + 1L):n; tr <- seq_len(n_train)
G <- lapply(seq_len(K), function(k) gjr(Y[tr, k])); okg <- !vapply(G, is.null, TRUE)
sig <- sapply(which(okg), function(k) gjr_path(Y[, k], G[[k]]))
mu <- matrix(vapply(G[okg], function(f) f$coef[["mu"]], 0), n, sum(okg), byrow = TRUE)
z <- (Y[, okg] - mu) / sig
v1 <- constant(z[tr, , drop = FALSE]); base <- eta(v1)
ab <- fitgas(z[tr, , drop = FALSE], base)
lr_two <- 2 * (sum(lf(z[tr, ], gas(z[tr, , drop = FALSE], base, ab[1], ab[2]))) - sum(lf(z[tr, ], gas(z[tr, , drop = FALSE], base, 0, 0))))
V <- list(M1 = matrix(v1, n, sum(okg), byrow = TRUE), M3 = gas(z, base, ab[1], ab[2]))
M <- lapply(V, function(v) evaluate(z, mu, sig, v, test))
J1 <- lapply(seq_len(K), function(k) { y <- Y[tr, k]; m <- mean(y); l <- log(sd(y))
  b <- function(phi, kappa, kstar, nu) c(m, l, phi, kappa, kstar, eta(nu), 0, 0, 0)
  fit_free(y, model_free$J1, list(b(.98, .05, .02, 6), b(.9, .1, 0, 12))) })
okj <- !vapply(J1, is.null, TRUE)
pool <- fit_pooled_ab(lapply(which(okj), function(k) Y[tr, k]), lapply(J1[okj], `[[`, "par"))
lr_joint <- 2 * n_train * sum(okj) * (pool$zero - pool$value)
ok <- okg & okj; kk <- which(ok); gi <- match(kk, which(okg))
rows <- rbindlist(lapply(seq_along(kk), function(j) { k <- kk[j]; p3 <- J1[[k]]$par; p3[7:8] <- pool$par
  r1 <- joint_rows(Y[, k], n_train, list(par = J1[[k]]$par), "J1"); r3 <- joint_rows(Y[, k], n_train, list(par = p3), "J3P")
  a1 <- M$M1$asset == gi[j]; a3 <- M$M3$asset == gi[j]
  data.table(stock = k, day = seq_along(test), ORACLE = oracle[, k],
    M1 = M$M1$log_density[a1], M3 = M$M3$log_density[a3], J1 = r1$log_density, J3P = r3$log_density,
    fz_M1 = M$M1$fz99[a1], fz_M3 = M$M3$fz99[a3], fz_J1 = r1$fz99, fz_J3P = r3$fz99,
    fz975_M1 = M$M1$fz975[a1], fz975_M3 = M$M3$fz975[a3], fz975_J1 = r1$fz975, fz975_J3P = r3$fz975) }))
dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
tmp <- paste0(path, ".partial-", Sys.getpid())
saveRDS(list(family = fam, strength = strength, n_train = n_train, cell = cell, rep = rep, rows = rows,
             gas_ab = ab, lr_two = lr_two, pooled_ab = pool$par, lr_joint = lr_joint, pooled_fallback = pool$fallback,
             stocks_used = sum(ok), gjr_failed = sum(!okg), j1_failed = sum(!okj), seconds = unname(proc.time()[3] - t0)), tmp)
file.rename(tmp, path)
cat(fam, strength, n_train, "rep", rep, "stocks", sum(ok), "GAS a,b", round(ab, 3), "LR", round(lr_two, 1),
    "joint A,B", round(pool$par, 3), "LR", round(lr_joint, 1), "sec", round(proc.time()[3] - t0, 1), "\n")
