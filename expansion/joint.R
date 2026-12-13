# Expansion v3 joint models J1/J3/J4/J5 (see expansion/PROTOCOL-v3.md). Requires R/shape.R.
joint_load <- function(cache = "expansion/long-v1/cpp-cache") {
  dir.create(cache, recursive = TRUE, showWarnings = FALSE)
  Rcpp::sourceCpp("expansion/joint.cpp", cacheDir = cache, env = globalenv())
}

par_names <- c("mu", "omega", "phi", "kappa", "kstar", "etabar", "A", "B", "xi")
par_lower <- c(-5, -5, 0, 0, -.5, -8, 0, 0, -.9)
par_upper <- c(5, 5, .999, .5, .5, 8, 5, .98, .9)
model_free <- list(J1 = 1:6, J3 = 1:8, J4 = c(1:6, 9), J5 = 1:9)

fit_free <- function(y_fit, free, starts) {
  n <- length(y_fit); best <- NULL
  for (s in starts) {
    obj <- function(p) { q <- s; q[free] <- p; -joint_path(y_fit, q, n)$ll / n }
    st <- pmin(pmax(s[free], par_lower[free] + 1e-6), par_upper[free] - 1e-6)
    o <- tryCatch(optim(st, obj, method = "L-BFGS-B", lower = par_lower[free], upper = par_upper[free],
                        control = list(maxit = 500)), error = function(e) NULL)
    if (!is.null(o) && is.finite(o$value) && o$value < 1e9 && (is.null(best) || o$value < best$value)) {
      q <- s; q[free] <- o$par; best <- list(par = q, value = o$value, convergence = o$convergence)
    }
  }
  best
}

fit_joint_all <- function(y_fit) {
  m <- mean(y_fit); l <- log(sd(y_fit))
  base <- function(phi, kappa, kstar, nu) c(m, l, phi, kappa, kstar, eta(nu), 0, 0, 0)
  out <- list(); nested <- character()
  out$J1 <- fit_free(y_fit, model_free$J1, list(base(.98, .05, .02, 6), base(.9, .1, 0, 12)))
  if (is.null(out$J1)) return(NULL)
  ab <- function(p, A, B) { p[7] <- A; p[8] <- B; p }
  xs <- function(p, x) { p[9] <- x; p }
  out$J3 <- fit_free(y_fit, model_free$J3, list(ab(out$J1$par, .3, .5), ab(out$J1$par, .8, .9)))
  out$J4 <- fit_free(y_fit, model_free$J4, list(xs(out$J1$par, -.1), xs(out$J1$par, .1)))
  for (k in c("J3", "J4")) if (is.null(out[[k]]) || out[[k]]$value > out$J1$value) { out[[k]] <- out$J1; nested <- c(nested, k) }
  out$J5 <- fit_free(y_fit, model_free$J5, list(ab(out$J4$par, .3, .5), ab(out$J4$par, .8, .9)))
  if (is.null(out$J5) || out$J5$value > out$J4$value) { out$J5 <- out$J4; nested <- c(nested, "J5") }
  attr(out, "nested") <- nested
  out
}

skt_ab <- function(nu, xi) {
  c <- exp(lgamma((nu + 1) / 2) - lgamma(nu / 2) - .5 * log(pi * (nu - 2)))
  a <- 4 * xi * c * (nu - 2) / (nu - 1); list(a = a, b = sqrt(1 + 3 * xi^2 - a^2))
}
skt_var_es <- function(alpha, nu, xi) {   # standardized left-tail quantile and ES (valid for alpha < (1-xi)/2)
  k <- skt_ab(nu, xi); p <- alpha / (1 - xi); q <- qt(p, nu); r <- sqrt((nu - 2) / nu)
  est <- -((nu + q * q) / (nu - 1)) * dt(q, nu) / p
  list(q = ((1 - xi) * r * q - k$a) / k$b, e = ((1 - xi) * r * est - k$a) / k$b)
}

joint_rows <- function(y_all, n_fit, fit, model) {
  p <- fit$par; r <- joint_path(y_all, p, n_fit); i <- (n_fit + 1L):length(y_all)
  s <- exp(r$lam[i]); nu <- shape(r$eta[i]); y <- y_all[i]; m <- p[1]; xi <- p[9]
  out <- data.frame(i = i, nu = nu, mu = m, sigma = s, realized = y, log_density = r$logf[i], pit = NA_real_)
  for (alpha in c(.025, .01)) {
    z <- skt_var_es(alpha, nu, xi); q <- m + s * z$q; e <- m + s * z$e
    x <- pmax(q - y, 0); lab <- if (alpha == .01) "99" else "975"
    ok <- e < 0; fz <- rep(NA_real_, length(e)); fz[ok] <- x[ok] / (-alpha * e[ok]) + q[ok] / e[ok] + log(-e[ok]) - 1
    out[[paste0("q", lab)]] <- q; out[[paste0("e", lab)]] <- e; out[[paste0("hit", lab)]] <- y <= q
    out[[paste0("fz", lab)]] <- fz
  }
  out$model <- model
  out
}

# v3.1 (PROTOCOL-v3.1.md): one (A, B) per year shared by all stocks, other parameters held at each stock's J1 values.
fit_pooled_ab <- function(Ys, pars) {
  obj <- function(ab) {
    v <- vapply(seq_along(Ys), function(j) { p <- pars[[j]]; p[7:8] <- ab; n <- length(Ys[[j]])
      -joint_path(Ys[[j]], p, n)$ll / n }, 0)
    if (all(is.finite(v))) mean(v) else 1e10
  }
  fits <- lapply(list(c(.25, .4), c(.7, .85)), function(s)
    tryCatch(optim(s, obj, method = "L-BFGS-B", lower = c(0, 0), upper = c(5, .98)), error = function(e) NULL))
  ok <- Filter(function(f) !is.null(f) && f$convergence == 0 && is.finite(f$value) && f$value < 1e9, fits)
  zero <- obj(c(0, 0))
  if (!length(ok)) return(list(par = c(0, 0), value = zero, zero = zero, fallback = "no converged start"))
  best <- ok[[which.min(vapply(ok, function(f) f$value, 0))]]
  if (zero <= best$value) return(list(par = c(0, 0), value = zero, zero = zero, fallback = "zero better"))
  list(par = best$par, value = best$value, zero = zero, fallback = "")
}
