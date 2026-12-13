# Part 3 Phase 1 (expansion/PROTOCOL-phase1.md). Run from the repository root.
#   Rscript --vanilla expansion/sim_phase1.R pop  iD                 population nu*, (A*, B*) for DGP iD
#   Rscript --vanilla expansion/sim_phase1.R task iD iT iN r1 r2     stage A replications r1..r2 (true and EWMA volatility)
#   Rscript --vanilla expansion/sim_phase1.R taskB iD iT r1 r2        stage B replications (GJR-estimated volatility, N = 50)
suppressPackageStartupMessages(library(data.table))
source("R/shape.R")
Rcpp::sourceCpp("expansion/gas_phase1.cpp", cacheDir = "expansion/long-v1/cpp-cache", env = globalenv())   # gas_path_cpp, gas_nll_cpp (equal to R gas(); tested)
out <- Sys.getenv("EXP_OUT", "expansion/phase1-v1")
P <- list(mu = .05, omega = .02, alpha = .03, gamma = .09, beta = .90, nubar = 6, B = .97)
BASE <- eta(P$nubar); RS <- eta(c(4, 12))           # regime states: nu = 4 (fat) and nu = 12 (thin)
burn <- 500L; ntest <- 250L; NG <- 201L; NGH <- 20L; NBIN <- 50L
TS <- c(250L, 500L, 1000L, 2500L, 5000L); NS <- c(10L, 50L)
DGP <- rbind(data.table(fam = "C", a = 0, b = 0),
             data.table(fam = "G", a = c(.3, .7), b = P$B),                         # a = GAS A
             data.table(fam = "L", a = rep(c(.9, .97, .99, .998), each = 3), b = rep(c(.25, .5, 1), 4)),  # a = phi, b = sd(eta)
             data.table(fam = "R", a = c(.98, .995, .999), b = 0))                  # a = stay probability
DGP[, iD := .I]

atomic_save <- function(x, path) {
  dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
  tmp <- paste0(path, ".partial-", Sys.getpid()); saveRDS(x, tmp)
  if (!file.rename(tmp, path)) stop("rename failed: ", path)
}

simulate <- function(n, N, d) {   # GJR-t; shape per family. Returns y, true sigma, true nu, state (eta or regime index)
  y <- s <- v <- st <- matrix(0, n, N); h <- rep(P$omega / (1 - P$alpha - P$gamma / 2 - P$beta), N)
  if (d$fam == "L") { se <- d$b * sqrt(1 - d$a^2); e <- BASE + d$b * rnorm(N) }
  else if (d$fam == "R") { r <- sample(1:2, N, TRUE); e <- RS[r] }
  else e <- rep(BASE, N)
  for (t in seq_len(n)) {
    if (d$fam == "L") e <- BASE + d$a * (e - BASE) + se * rnorm(N)              # latent state for day t, drawn before z_t
    if (d$fam == "R") { sw <- runif(N) > d$a; r[sw] <- 3L - r[sw]; e <- RS[r] }
    nu <- shape(e); z <- rt(N, nu) * sqrt((nu - 2) / nu); sg <- sqrt(h)
    y[t, ] <- P$mu + sg * z; s[t, ] <- sg; v[t, ] <- nu; st[t, ] <- if (d$fam == "R") r else e
    eps <- sg * z; h <- P$omega + (P$alpha + P$gamma * (eps < 0)) * eps^2 + P$beta * h
    if (d$fam == "G") e <- (1 - d$b) * BASE + d$b * e + d$a * score(z, e)       # observation-driven: set for day t + 1
  }
  list(y = y, s = s, v = v, st = st)
}

fitgas_b <- function(z, base, bmax) {   # R/shape.R fitgas with the B upper bound as an argument
  objective <- function(ab) gas_nll_cpp(z, base, ab[1], ab[2])
  fits <- lapply(list(c(.25, .4), c(.7, .85)), function(start)
    tryCatch(optim(start, objective, method = "L-BFGS-B", lower = c(0, 0), upper = c(5, bmax)), error = function(e) NULL))
  ok <- Filter(function(f) !is.null(f) && f$convergence == 0 && is.finite(f$value), fits)
  if (!length(ok)) return(c(0, 0))
  best <- ok[[which.min(vapply(ok, function(f) f$value, 0.))]]
  if (objective(c(0, 0)) <= best$value) c(0, 0) else best$par
}

# ---- oracle predictive distributions: K-component scaled-t mixtures (nu matrix V, weight matrix W; rows = forecasts)
grid_of <- function(d) BASE + d$b * seq(-6, 6, length.out = NG)
oracle_L <- function(z, st, d, idx) {   # z, st: n x N; idx: rows to forecast. Returns list(state = , hist = ) of (V, W)
  n <- nrow(z); N <- ncol(z); se <- d$b * sqrt(1 - d$a^2); g <- grid_of(d)
  K <- outer(g, g, function(i, j) dnorm(j, BASE + d$a * (i - BASE), se)); K <- K / rowSums(K)   # K[i, j] = P(j | i)
  pred <- matrix(dnorm(g, BASE, d$b), NG, N); pred <- sweep(pred, 2, colSums(pred), "/")
  vg <- shape(g); hg <- vg - 2; cg <- lgamma((vg + 1) / 2) - lgamma(vg / 2) - .5 * log(pi * hg)   # lf(z, v) = cg - (v+1)/2 log1p(z^2/h)
  dens <- function(zt) exp(cg - (vg + 1) / 2 * log1p(outer(1 / hg, zt^2)))
  keep <- vector("list", length(idx)); names(keep) <- idx
  for (t in seq_len(n)) {
    if (t %in% idx) keep[[as.character(t)]] <- pred
    post <- pred * dens(z[t, ]); post <- sweep(post, 2, colSums(post), "/")
    pred <- crossprod(K, post)
  }
  # history oracle: compress the 201-node predictive into NBIN bins (weighted mean eta per bin)
  bin <- cut(seq_len(NG), NBIN, labels = FALSE)
  hist <- lapply(keep, function(p) { w <- rowsum(p, bin); m <- rowsum(p * g, bin) / pmax(w, 1e-300)
    m[w <= 0] <- BASE; list(V = t(shape(m)), W = t(w)) })
  Vh <- do.call(rbind, lapply(hist, `[[`, "V")); Wh <- do.call(rbind, lapply(hist, `[[`, "W"))
  # state oracle: knows eta_{t-1}; Gauss-Hermite over eta_t
  gh <- gauss_hermite(NGH); prev <- as.vector(t(st[idx - 1L, , drop = FALSE]))
  m <- BASE + d$a * (prev - BASE)
  Vs <- shape(outer(m, se * sqrt(2) * gh$x, "+")); Ws <- matrix(gh$w / sqrt(pi), length(m), NGH, byrow = TRUE)
  list(state = list(V = Vs, W = Ws), hist = list(V = Vh, W = Wh))
}
oracle_R <- function(z, st, d, idx) {   # Hamilton filter (exact); state oracle knows the regime on t - 1
  n <- nrow(z); N <- ncol(z); p <- d$a; Pm <- matrix(c(p, 1 - p, 1 - p, p), 2)
  pred <- matrix(.5, 2, N); nu <- shape(RS); keep <- list()
  for (t in seq_len(n)) {
    if (t %in% idx) keep[[length(keep) + 1]] <- t(pred)
    post <- pred * rbind(exp(lf(z[t, ], nu[1])), exp(lf(z[t, ], nu[2]))); post <- sweep(post, 2, colSums(post), "/")
    pred <- crossprod(Pm, post)
  }
  Wh <- do.call(rbind, keep); prev <- as.vector(t(st[idx - 1L, , drop = FALSE]))
  Ws <- cbind(ifelse(prev == 1, p, 1 - p), ifelse(prev == 2, p, 1 - p))
  V <- matrix(nu, nrow(Wh), 2, byrow = TRUE)
  list(state = list(V = V, W = Ws), hist = list(V = V, W = Wh))
}
gauss_hermite <- function(k) {   # Golub-Welsch nodes and weights for exp(-x^2)
  i <- seq_len(k - 1); J <- matrix(0, k, k); J[cbind(i, i + 1)] <- J[cbind(i + 1, i)] <- sqrt(i / 2)
  e <- eigen(J, symmetric = TRUE); list(x = e$values, w = sqrt(pi) * e$vectors[1, ]^2)
}

# ---- scoring a mixture forecast on raw returns (same FZ0 and log score definitions as R/shape.R evaluate())
mix_score <- function(zt, mu, sg, V, W) {
  if (ncol(V) == 1L) {   # single Student-t: closed form, identical to R/shape.R evaluate()
    v <- V[, 1]; k <- sqrt((v - 2) / v); y <- mu + sg * zt; res <- list(log_density = lf(zt, v) - log(sg))
    for (al in c(.025, .01)) { q0 <- qt(al, v); e0 <- -((v + q0^2) / (v - 1)) * dt(q0, v) / al
      q <- mu + sg * k * q0; e <- mu + sg * k * e0; xx <- pmax(q - y, 0); lab <- if (al == .01) "99" else "975"
      res[[paste0("fz", lab)]] <- xx / (-al * e) + q / e + log(-e) - 1; res[[paste0("hit", lab)]] <- y <= q }
    return(as.data.table(res))
  }
  cc <- sqrt((V - 2) / V)
  pdfz <- function(x) rowSums(W * dt(x / cc, V) / cc); cdfz <- function(x) rowSums(W * pt(x / cc, V))
  res <- list(log_density = log(pdfz(zt)) - log(sg)); y <- mu + sg * zt
  for (al in c(.025, .01)) {
    v0 <- rowSums(W * V); x <- qt(al, v0) * sqrt((v0 - 2) / v0); lo <- rep(-60, length(x)); hi <- rep(0, length(x))
    for (k in 1:30) {   # safeguarded Newton
      f <- cdfz(x) - al; lo <- ifelse(f < 0, x, lo); hi <- ifelse(f > 0, x, hi)
      xn <- x - f / pdfz(x); bad <- !is.finite(xn) | xn <= lo | xn >= hi; xn[bad] <- (lo[bad] + hi[bad]) / 2
      if (max(abs(xn - x)) < 1e-10) { x <- xn; break }; x <- xn
    }
    a <- x / cc; ez <- rowSums(W * cc * (-((V + a^2) / (V - 1)) * dt(a, V))) / al
    q <- mu + sg * x; e <- mu + sg * ez; xx <- pmax(q - y, 0); lab <- if (al == .01) "99" else "975"
    res[[paste0("fz", lab)]] <- xx / (-al * e) + q / e + log(-e) - 1; res[[paste0("hit", lab)]] <- y <= q
  }
  as.data.table(res)
}
single <- function(v) list(V = matrix(as.vector(t(v)), ncol = 1), W = matrix(1, length(v), 1))   # n_f x 1 from an idx x N nu matrix

pop_path <- function(iD) file.path(out, "population", sprintf("D%02d.rds", iD))

args <- commandArgs(TRUE)
if (length(args) && args[1] == "pop") {   # population fixed nu* and population GAS (A*, B*) on true sigma, 4 x 50,000 days
  iD <- as.integer(args[2]); d <- DGP[iD]; set.seed(20261211L + 1000L * iD)
  x <- simulate(50000L, 4L, d); z <- (x$y - P$mu) / x$s
  nus <- optimize(function(v) -mean(lf(z, v)), c(2.1, 60), tol = 1e-8)$minimum
  ab <- fitgas_b(z, eta(nus), .98); abx <- fitgas_b(z, eta(nus), .999)
  atomic_save(data.table(iD = iD, nu_star = nus, A_star = ab[1], B_star = ab[2], Ax_star = abx[1], Bx_star = abx[2]), pop_path(iD))
  cat("D", iD, nus, ab, abx, "\n"); quit(save = "no")
}

run_rep <- function(d, Tn, N, seed, stageB = FALSE) {
  set.seed(seed); t0 <- proc.time()[3]
  x <- simulate(burn + Tn + ntest, N, d); n <- nrow(x$y); train <- (burn + 1L):(burn + Tn); idx <- (burn + Tn + 1L):n
  pop <- readRDS(pop_path(d$iD)); y <- x$y; zt <- (y - P$mu) / x$s
  rows_of <- function(M) as.vector(t(M[idx, , drop = FALSE]))   # forecasts ordered day-major, asset-minor
  ztrue <- rows_of(zt); mu0 <- rep(P$mu, length(ztrue)); sg0 <- rows_of(x$s)
  s0 <- train[1]; gp <- function(z, base, a, b) gas_path_cpp(z[s0:n, , drop = FALSE], base, a, b)[idx - s0 + 1L, , drop = FALSE]   # filters start at training start
  sc <- list()
  add <- function(k, mu, sg, zz, f) sc[[k]] <<- mix_score(zz, mu, sg, f$V, f$W)[, model := k]
  fixdyn <- function(z, tag, mu, sg, withX = TRUE) {   # fixed, two-stage pooled GAS (B <= .98) and GAS with B <= .999 on standardised z
    v <- constant(z[train, , drop = FALSE]); base <- eta(v)
    ab <- fitgas_b(z[train, , drop = FALSE], base, .98); abx <- if (withX) fitgas_b(z[train, , drop = FALSE], base, .999) else c(NA, NA)
    zz <- rows_of(z)
    add(paste0("F", tag), mu, sg, zz, single(matrix(v, n, N, byrow = TRUE)[idx, , drop = FALSE]))
    add(paste0("D", tag), mu, sg, zz, single(gp(z, base, ab[1], ab[2])))
    if (withX) add(paste0("X", tag), mu, sg, zz, single(gp(z, base, abx[1], abx[2])))
    rbind(c(ab, abx))
  }
  abl <- list()
  if (!stageB) {
    # oracles (true sigma)
    if (d$fam %in% c("C", "G")) { o <- single(x$v[idx, , drop = FALSE]); add("Ostate", mu0, sg0, ztrue, o); add("Ohist", mu0, sg0, ztrue, o) }
    else { o <- if (d$fam == "L") oracle_L(zt, x$st, d, idx) else oracle_R(zt, x$st, d, idx)
      add("Ostate", mu0, sg0, ztrue, o$state); add("Ohist", mu0, sg0, ztrue, o$hist) }
    # population-parameter models (true sigma)
    add("Fstar", mu0, sg0, ztrue, single(matrix(pop$nu_star, length(idx), N)))
    add("Dstar", mu0, sg0, ztrue, single(gp(zt, eta(pop$nu_star), pop$A_star, pop$B_star)))
    add("Xstar", mu0, sg0, ztrue, single(gp(zt, eta(pop$nu_star), pop$Ax_star, pop$Bx_star)))
    # estimated: true sigma (T), rolling 250-day fixed nu refitted every 21 test days (RT), EWMA volatility (E)
    abl$T <- fixdyn(zt, "T", mu0, sg0)
    rv <- matrix(0, length(idx), N); for (k in seq(1L, length(idx), by = 21L)) {
      w <- (idx[k] - 250L):(idx[k] - 1L); rv[k:min(k + 20L, length(idx)), ] <- matrix(constant(zt[w, , drop = FALSE]), min(21L, length(idx) - k + 1L), N, byrow = TRUE) }
    add("RT", mu0, sg0, ztrue, single(rv))
    me <- matrix(colMeans(y[train, , drop = FALSE]), n, N, byrow = TRUE); se <- matrix(0, n, N)
    for (j in seq_len(N)) { h <- numeric(n); h[train[1]] <- var(y[train, j])
      for (t in (train[1] + 1L):n) h[t] <- .94 * h[t - 1] + .06 * (y[t - 1, j] - me[1, j])^2; se[, j] <- sqrt(h) }
    se[seq_len(burn), ] <- 1
    abl$E <- fixdyn((y - me) / se, "E", rows_of(me), rows_of(se), withX = FALSE)
  } else {
    sg <- matrix(1, n, N); mg <- matrix(0, n, N); fb <- 0L
    for (j in seq_len(N)) { cf <- gjr_fit(y[train, j])
      if (is.null(cf)) { fb <- fb + 1L; m <- mean(y[train, j]); h <- numeric(n); h[train[1]] <- var(y[train, j])
        for (t in (train[1] + 1L):n) h[t] <- .94 * h[t - 1] + .06 * (y[t - 1, j] - m)^2; sg[, j] <- sqrt(pmax(h, 1e-12)); mg[, j] <- m }
      else { sg[train[1]:n, j] <- gjr_filter(y[train[1]:n, j], cf); mg[, j] <- cf[["mu"]] } }
    abl$G <- fixdyn((y - mg) / sg, "G", rows_of(mg), rows_of(sg)); attr(abl, "fb") <- fb
  }
  r <- rbindlist(sc)[, .(log_density = mean(log_density), fz975 = mean(fz975), fz99 = mean(fz99), hit99 = mean(hit99)), by = model]
  list(scores = r, ab = abl, fb = attr(abl, "fb"), seconds = unname(proc.time()[3] - t0))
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
gjr_filter <- function(y, c) { n <- length(y); h <- numeric(n); h[1] <- c[["omega"]] / (1 - c[["alpha1"]] - c[["gamma1"]] / 2 - c[["beta1"]])
  for (t in 2:n) { e <- y[t - 1] - c[["mu"]]; h[t] <- c[["omega"]] + (c[["alpha1"]] + c[["gamma1"]] * (e < 0)) * e^2 + c[["beta1"]] * h[t - 1] }
  sqrt(h) }

if (length(args) && args[1] %in% c("task", "taskB")) {
  B <- args[1] == "taskB"; a <- as.integer(args[-1])
  if (B) { iD <- a[1]; iT <- a[2]; iN <- 2L; r1 <- a[3]; r2 <- a[4] } else { iD <- a[1]; iT <- a[2]; iN <- a[3]; r1 <- a[4]; r2 <- a[5] }
  d <- DGP[iD]; Tn <- TS[iT]; N <- NS[iN]
  path <- file.path(out, if (B) "tasksB" else "tasks", sprintf("D%02d-T%d-N%d-r%03d-%03d.rds", iD, iT, iN, r1, r2))
  if (file.exists(path)) quit(save = "no")
  res <- lapply(r1:r2, function(rep) { seed <- 20261211L + 10000000L * B + 100000L * iD + 10000L * iT + 1000L * iN + rep
    o <- run_rep(d, Tn, N, seed, B); o$scores[, `:=`(iD = iD, T = Tn, N = N, rep = rep)]; o })
  atomic_save(list(scores = rbindlist(lapply(res, `[[`, "scores")), ab = lapply(res, `[[`, "ab"),
    fb = sum(unlist(lapply(res, `[[`, "fb"))), seconds = vapply(res, `[[`, 0., "seconds")), path)
  cat(basename(path), round(sum(vapply(res, `[[`, 0., "seconds")), 1), "s\n")
}
