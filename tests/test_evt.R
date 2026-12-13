# Checks for expansion/evt.R. Run from the repository root: Rscript --vanilla tests/test_evt.R
source("expansion/evt.R"); set.seed(7)
# 1. GPD MLE recovers known parameters
x <- (runif(20000)^(-.25) - 1) * 0.6 / .25          # GPD(xi = 0.25, beta = 0.6) by inversion
f <- gpd_fit(x); stopifnot(abs(f[["xi"]] - .25) < .03, abs(f[["beta"]] - .6) < .03)
# 2. pooled fit recovers a common xi with different betas
X <- lapply(c(.4, .8, 1.2), function(b) (runif(8000)^(-.2) - 1) * b / .2); pl <- gpd_fit_pooled(X)
stopifnot(abs(pl$xi - .2) < .03, max(abs(pl$beta - c(.4, .8, 1.2)) / c(.4, .8, 1.2)) < .06)
# 3. VaR/ES from the POT formulas agree with the true Student-t tail (unit variance, nu = 4) on a large sample
nu <- 4; z <- rt(400000, nu) * sqrt((nu - 2) / nu); e <- exceed(z, .95); g <- gpd_fit(e$x)
r <- gpd_risk(e$u, g[["xi"]], g[["beta"]], length(e$x), e$n, .01)
k <- sqrt((nu - 2) / nu); qv <- qt(.01, nu) * k; ev <- -((nu + qt(.01, nu)^2) / (nu - 1)) * dt(qt(.01, nu), nu) / .01 * k
cat("EVT VaR", r[["v"]], "true", qv, " ES", r[["e"]], "true", ev, "\n")
stopifnot(abs(r[["v"]] - qv) < .03, abs(r[["e"]] - ev) < .06, r[["e"]] < r[["v"]])
# 4. threshold choice runs and returns candidate values
Z <- matrix(rt(1000 * 6, 5) * sqrt(3 / 5), 1000, 6); ch <- evt_choose_q(Z, .01)
stopifnot(all(ch$q %in% QS_EVT), all(is.finite(ch$val)))
cat("test_evt: all checks passed\n")
