# Part 3 oracle pilot (expansion/PROTOCOL-oracle-pilot.md). Run from the repository root.
#   Rscript --vanilla expansion/sim_oracle.R pop              population fixed nu* per A (200,000-day path)
#   Rscript --vanilla expansion/sim_oracle.R task iA iT iN rep
suppressPackageStartupMessages(library(data.table))
source("R/shape.R")
out <- Sys.getenv("EXP_OUT", "expansion/oracle-pilot-v1")
AS <- c(0, .1, .3, .7); TS <- c(500L, 1000L, 2500L); NS <- c(1L, 10L, 50L)
P <- list(mu = .05, omega = .02, alpha = .03, gamma = .09, beta = .90, B = .97, nubar = 6)
burn <- 500L; ntest <- 250L

atomic_save <- function(x, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  tmp <- paste0(path, ".partial-", Sys.getpid()); saveRDS(x, tmp)
  if (!file.rename(tmp, path)) stop("rename failed: ", path)
}

simulate <- function(n, N, A) {   # GJR-t with GAS shape; returns y, true sigma, true nu (n x N)
  y <- s <- v <- matrix(0, n, N); h <- rep(P$omega / (1 - P$alpha - P$gamma / 2 - P$beta), N)
  base <- eta(P$nubar); e <- rep(base, N)
  for (t in seq_len(n)) {
    nu <- shape(e); z <- rt(N, nu) * sqrt((nu - 2) / nu); sg <- sqrt(h)
    y[t, ] <- P$mu + sg * z; s[t, ] <- sg; v[t, ] <- nu
    eps <- sg * z; h <- P$omega + (P$alpha + P$gamma * (eps < 0)) * eps^2 + P$beta * h
    e <- (1 - P$B) * base + P$B * e + A * score(z, e)
  }
  list(y = y, s = s, v = v)
}

gjr_fit <- function(x) {   # same spec and admissibility as expansion/worker.R gjr()
  spec <- rugarch::ugarchspec(variance.model = list(model = "gjrGARCH", garchOrder = c(1, 1)),
    mean.model = list(armaOrder = c(0, 0), include.mean = TRUE), distribution.model = "std")
  for (solver in c("solnp", "nlminb")) {
    f <- tryCatch(suppressWarnings(rugarch::ugarchfit(spec, x, solver = solver)), error = function(e) NULL)
    if (!is.null(f) && f@fit$convergence == 0) {
      c <- rugarch::coef(f); g <- c[["gamma1"]]
      if (all(is.finite(c)) && c[["omega"]] > 0 && min(c[["alpha1"]], c[["alpha1"]] + g, c[["beta1"]]) >= 0 &&
          c[["alpha1"]] + g / 2 + c[["beta1"]] < 1) return(c)
    }
  }
  NULL
}
gjr_filter <- function(y, c) {   # sigma path over all of y with frozen coefficients, started at the unconditional variance
  n <- length(y); h <- numeric(n); h[1] <- c[["omega"]] / (1 - c[["alpha1"]] - c[["gamma1"]] / 2 - c[["beta1"]])
  for (t in 2:n) { e <- y[t - 1] - c[["mu"]]; h[t] <- c[["omega"]] + (c[["alpha1"]] + c[["gamma1"]] * (e < 0)) * e^2 + c[["beta1"]] * h[t - 1] }
  sqrt(h)
}
ewma_filter <- function(y, m, ntrain) { n <- length(y); h <- numeric(n); h[1] <- var(y[seq_len(ntrain)])
  for (t in 2:n) h[t] <- .94 * h[t - 1] + .06 * (y[t - 1] - m)^2; sqrt(h) }

if (commandArgs(TRUE)[1] == "pop") {
  set.seed(20261209L); pop <- vapply(AS, function(A) { d <- simulate(200000L, 1L, A); constant((d$y - P$mu) / d$s) }, 0.)
  atomic_save(data.table(A = AS, nu_star = pop), file.path(out, "population.rds")); print(pop); quit(save = "no")
}

a <- as.integer(commandArgs(TRUE)[-1]); iA <- a[1]; iT <- a[2]; iN <- a[3]; rep <- a[4]
A <- AS[iA]; Tn <- TS[iT]; N <- NS[iN]
path <- file.path(out, "tasks", sprintf("A%d-T%d-N%d-r%02d.rds", iA, iT, iN, rep))
if (file.exists(path)) quit(save = "no")
pop <- readRDS(file.path(out, "population.rds"))
set.seed(20261209L + 100000L * iA + 10000L * iT + 1000L * iN + rep)
t0 <- proc.time()[3]
d <- simulate(burn + Tn + ntest, N, A); keep <- (burn + 1L):(burn + Tn + ntest)
y <- d$y[keep, , drop = FALSE]; S <- d$s[keep, , drop = FALSE]; V <- d$v[keep, , drop = FALSE]
n <- nrow(y); train <- seq_len(Tn); targets <- (Tn + 1L):n
fits <- function(z) { v <- constant(z[train, , drop = FALSE]); ab <- tryCatch(fitgas(z[train, , drop = FALSE], eta(v)), error = function(e) c(0, 0))
  list(F = matrix(v, n, N, byrow = TRUE), D = gas(z, eta(v), ab[1], ab[2]), ab = ab) }
score_all <- function(mu, sg, models) rbindlist(lapply(names(models), function(k) {
  z <- (y - mu) / sg; e <- as.data.table(evaluate(z, mu, sg, models[[k]], targets))
  e[, .(model = k, log_density = mean(log_density), fz975 = mean(fz975), fz99 = mean(fz99), hit99 = mean(hit99))] }))
MU <- matrix(P$mu, n, N)
zt <- (y - MU) / S; ft <- fits(zt)
res <- list(score_all(MU, S, list(O = V, Fstar = matrix(pop$nu_star[match(A, pop$A)], n, N), FT = ft$F, DT = ft$D)))
# estimated GJR volatility (fallback to EWMA per asset if not admissible)
sg <- matrix(0, n, N); mg <- matrix(0, n, N); fb <- 0L
for (j in seq_len(N)) { c <- gjr_fit(y[train, j])
  if (is.null(c)) { fb <- fb + 1L; m <- mean(y[train, j]); sg[, j] <- ewma_filter(y[, j], m, Tn); mg[, j] <- m }
  else { sg[, j] <- gjr_filter(y[, j], c); mg[, j] <- c[["mu"]] } }
fg <- fits((y - mg) / sg); res[[2]] <- score_all(mg, sg, list(FG = fg$F, DG = fg$D))
me <- matrix(colMeans(y[train, , drop = FALSE]), n, N, byrow = TRUE); se <- vapply(seq_len(N), function(j) ewma_filter(y[, j], me[1, j], Tn), numeric(n))
fe <- fits((y - me) / matrix(se, n, N)); res[[3]] <- score_all(me, matrix(se, n, N), list(FE = fe$F, DE = fe$D))
r <- rbindlist(res)[, `:=`(A = A, T = Tn, N = N, rep = rep)]
atomic_save(list(scores = r, ab = rbind(T = ft$ab, G = fg$ab, E = fe$ab), gjr_fallbacks = fb,
  seconds = unname(proc.time()[3] - t0)), path)
cat(basename(path), round(proc.time()[3] - t0, 1), "s\n")
