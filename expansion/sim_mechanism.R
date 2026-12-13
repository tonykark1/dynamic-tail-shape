# Mechanism simulation (expansion/PROTOCOL-sim.md). One task = one DGP x one replication of 30 simulated stocks.
#   Rscript --vanilla expansion/sim_mechanism.R DGP REP      DGP in {const, dyn}
suppressPackageStartupMessages(library(data.table))
source("R/shape.R"); source("expansion/joint.R"); joint_load(tempfile("cpp"))
out <- Sys.getenv("EXP_OUT", "expansion/sim-mechanism-v1")
arg <- commandArgs(TRUE); dgp <- arg[1]; rep <- as.integer(arg[2])
path <- file.path(out, "tasks", sprintf("%s-%02d.rds", dgp, rep))
if (file.exists(path)) quit(save = "no")
n_train <- 1000L; n_test <- 250L; n <- n_train + n_test; K <- 30L
set.seed(9100L + 1000L * (dgp == "dyn") + rep)
ab_true <- if (dgp == "dyn") c(.5, .95) else c(0, 0)

gjr <- function(x) {   # identical specification and admissibility rules to expansion/worker.R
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
gjr_path <- function(y, f) {   # in-sample sigma, then one-step-ahead filtering through the test window with frozen parameters
  c <- f$coef; g <- c[["gamma1"]]; sig <- c(f$sigma, numeric(n_test)); h <- tail(f$sigma, 1)^2
  for (i in (n_train + 1L):n) { e1 <- y[i - 1L] - c[["mu"]]; h <- c[["omega"]] + (c[["alpha1"]] + g * (e1 < 0)) * e1^2 + c[["beta1"]] * h; sig[i] <- sqrt(h) }
  sig
}

t0 <- proc.time()[3]
truth <- lapply(seq_len(K), function(k) c(.04, log(runif(1, 1.1, 2.4)), runif(1, .96, .99), runif(1, .03, .06),
                                         runif(1, .01, .04), eta(runif(1, 4, 9)), ab_true, 0))
Y <- sapply(truth, function(p) joint_sim(p, n, p[2])$y)
test <- (n_train + 1L):n
# Oracle: the true model's predictive density
oracle <- sapply(seq_len(K), function(k) joint_path(Y[, k], truth[[k]], n_train)$logf[test])
# Two-stage: GJR scale, then fixed (M1) or pooled GAS (M3) shape on standardized residuals
G <- lapply(seq_len(K), function(k) gjr(Y[seq_len(n_train), k]))
okg <- !vapply(G, is.null, TRUE)
sig <- sapply(which(okg), function(k) gjr_path(Y[, k], G[[k]]))
mu <- matrix(vapply(G[okg], function(f) f$coef[["mu"]], 0), n, sum(okg), byrow = TRUE)
z <- (Y[, okg] - mu) / sig
v1 <- constant(z[seq_len(n_train), , drop = FALSE]); base <- eta(v1)
ab <- fitgas(z[seq_len(n_train), , drop = FALSE], base)
V <- list(M1 = matrix(v1, n, sum(okg), byrow = TRUE), M3 = gas(z, base, ab[1], ab[2]))
M <- lapply(V, function(v) evaluate(z, mu, sig, v, test))
# Joint: J1 per stock, then pooled (A, B) with each stock's J1 parameters (J3P)
J1 <- lapply(seq_len(K), function(k) { y <- Y[seq_len(n_train), k]; m <- mean(y); l <- log(sd(y))
  b <- function(phi, kappa, kstar, nu) c(m, l, phi, kappa, kstar, eta(nu), 0, 0, 0)
  fit_free(y, model_free$J1, list(b(.98, .05, .02, 6), b(.9, .1, 0, 12))) })
okj <- !vapply(J1, is.null, TRUE)
pool <- fit_pooled_ab(lapply(which(okj), function(k) Y[seq_len(n_train), k]), lapply(J1[okj], `[[`, "par"))
Jr <- function(k, p, lab) joint_rows(Y[, k], n_train, list(par = p), lab)
ok <- okg & okj; kk <- which(ok); gi <- match(kk, which(okg))
rows <- rbindlist(lapply(seq_along(kk), function(j) { k <- kk[j]; p3 <- J1[[k]]$par; p3[7:8] <- pool$par
  data.table(stock = k, day = seq_along(test), ORACLE = oracle[, k],
    M1 = M$M1$log_density[M$M1$asset == gi[j]], M3 = M$M3$log_density[M$M3$asset == gi[j]],
    J1 = Jr(k, J1[[k]]$par, "J1")$log_density, J3P = Jr(k, p3, "J3P")$log_density,
    fz_M1 = M$M1$fz99[M$M1$asset == gi[j]], fz_M3 = M$M3$fz99[M$M3$asset == gi[j]],
    fz_J1 = Jr(k, J1[[k]]$par, "J1")$fz99, fz_J3P = Jr(k, p3, "J3P")$fz99) }))
dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
tmp <- paste0(path, ".partial-", Sys.getpid())
saveRDS(list(dgp = dgp, rep = rep, rows = rows, gas_ab = ab, pooled_ab = pool$par, ab_true = ab_true,
             stocks_used = sum(ok), gjr_failed = sum(!okg), j1_failed = sum(!okj), seconds = unname(proc.time()[3] - t0)), tmp)
file.rename(tmp, path)
cat(dgp, rep, "stocks", sum(ok), "GAS a,b", round(ab, 3), "pooled joint A,B", round(pool$par, 3), "sec", round(proc.time()[3] - t0, 1), "\n")
