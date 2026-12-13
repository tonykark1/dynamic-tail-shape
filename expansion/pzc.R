# Part 3 PZC benchmark (expansion/PROTOCOL-pzc.md): FHS, PZC one-factor GAS and hybrid GAS/GARCH VaR/ES models.
pzc_load <- function(cache = "expansion/long-v1/cpp-cache") {
  dir.create(cache, recursive = TRUE, showWarnings = FALSE)
  Rcpp::sourceCpp("expansion/pzc.cpp", cacheDir = cache, env = globalenv())
}
LFLOOR <- log(.01)   # log|y| floor at 0.01% (returns are in percent; about 1% of daily returns are exactly 0)

fz0_raw <- function(y, v, e, alpha) { x <- pmax(v - y, 0); x / (-alpha * e) + v / e + log(-e) - 1 }

fhs_ab <- function(z, alpha) { a <- quantile(z, alpha, names = FALSE, type = 7); c(a = a, b = mean(z[z <= a])) }

unpack <- function(p, hybrid) list(beta = .999 * plogis(p[1]), gamma = .5 * plogis(p[2]),
  delta = if (hybrid) tanh(p[3]) else 0, a = -exp(p[length(p) - 1]), b = -exp(p[length(p) - 1]) - exp(p[length(p)]))

pzc_fit <- function(y, nfit, alpha, hybrid, nest = NULL) {   # returns list(par, loss, ok); nest = PZC-1F fit, a start for PZC-H
  yt <- y[seq_len(nfit)]; q <- quantile(yt, alpha, names = FALSE); es <- mean(yt[yt <= q])
  if (!(q < 0) || !(es < q)) return(list(ok = FALSE))
  f <- function(p) { u <- unpack(p, hybrid); pzc_loss(y, nfit, alpha, u$beta, u$gamma, u$delta, u$a, u$b, LFLOOR) }
  g <- expand.grid(beta = c(.9, .97, .995), gamma = c(.001, .005, .02), delta = if (hybrid) c(0, .05) else 0)
  starts <- lapply(seq_len(nrow(g)), function(i) c(qlogis(g$beta[i] / .999), qlogis(g$gamma[i] / .5),
    if (hybrid) atanh(g$delta[i]), log(-q), log(q - es)))
  # the kappa level is absorbed by (a, b): with delta != 0 re-centre a, b at the implied mean log-scale
  val <- vapply(starts, f, 0.)
  if (hybrid) for (i in seq_along(starts)) {
    u <- unpack(starts[[i]], TRUE); kbar <- u$delta * mean(pmax(log(abs(yt)), LFLOOR)) / (1 - u$beta)
    s2 <- starts[[i]]; s2[length(s2) - 1] <- log(-q) - kbar
    v2 <- f(s2); if (is.finite(v2) && (!is.finite(val[i]) || v2 < val[i])) { starts[[i]] <- s2; val[i] <- v2 }
  }
  if (!any(is.finite(val))) return(list(ok = FALSE))
  ord <- head(order(val), 3)
  if (hybrid && !is.null(nest) && isTRUE(nest$ok)) {   # the 1F optimum (delta = 0) is always tried, so PZC-H >= PZC-1F in-sample
    u <- nest$par; starts[[length(starts) + 1]] <- c(qlogis(min(u$beta / .999, 1 - 1e-9)), qlogis(max(u$gamma / .5, 1e-9)), 0, log(-u$a), log(u$a - u$b))
    val <- c(val, f(starts[[length(starts)]])); ord <- c(ord, length(starts))
  }
  best <- list(value = Inf)
  for (i in ord) {
    if (!is.finite(val[i])) next
    o <- tryCatch(optim(starts[[i]], f, method = "Nelder-Mead", control = list(maxit = 2000, reltol = 1e-10)), error = function(e) NULL)
    if (!is.null(o) && is.finite(o$value) && o$value < best$value) best <- o
  }
  if (!is.finite(best$value)) return(list(ok = FALSE))
  list(par = unpack(best$par, hybrid), loss = best$value, ok = TRUE)
}
