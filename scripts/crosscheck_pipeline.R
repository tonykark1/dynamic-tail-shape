# Pipeline side of the external cross-check (see scripts/crosscheck_arch.py).
# Fits the study's GJR-GARCH(1,1)-t with rugarch (specification of expansion/worker.R), takes the
# fixed Student-t shape by ML on standardized residuals (R/shape.R constant()), and scores one-day
# 99% VaR/ES with R/shape.R evaluate(). Needs data/prices-decade-panel.csv (scripts/fetch_prices.py).
# Writes per-stock aggregates to crosscheck/pipeline.csv and test-year sigma paths to a gitignored file.
suppressPackageStartupMessages(library(data.table))
source("R/shape.R")
symbols <- c("AAPL", "MSFT", "JPM", "XOM", "PFE"); test_year <- "2023"; n_train <- 1000L
px <- fread("data/prices-decade-panel.csv")
dates <- as.Date(px$date)
gjr_spec <- rugarch::ugarchspec(variance.model = list(model = "gjrGARCH", garchOrder = c(1, 1)),
  mean.model = list(armaOrder = c(0, 0), include.mean = TRUE), distribution.model = "std")
rows <- list(); paths <- list()
for (s in symbols) {
  y <- c(NA, 100 * diff(log(px[[s]])))
  test <- which(format(dates, "%Y") == test_year); train <- (test[1] - n_train):(test[1] - 1L)
  t0 <- proc.time()[3]
  f <- rugarch::ugarchfit(gjr_spec, y[train], solver = "solnp")
  fit_sec <- unname(proc.time()[3] - t0)
  c <- rugarch::coef(f); g <- c[["gamma1"]]
  sig <- c(as.numeric(rugarch::sigma(f)), numeric(length(test))); h <- tail(sig[seq_along(train)], 1)^2
  for (k in seq_along(test)) {                       # same recursion as expansion/worker.R stage_vol
    e1 <- y[test[k] - 1L] - c[["mu"]]
    h <- c[["omega"]] + (c[["alpha1"]] + g * (e1 < 0)) * e1^2 + c[["beta1"]] * h
    sig[n_train + k] <- sqrt(h)
  }
  span <- c(train, test); z <- matrix((y[span] - c[["mu"]]) / sig, ncol = 1)
  nu <- constant(z[seq_along(train), , drop = FALSE])
  n <- length(span); ev <- evaluate(z, matrix(c[["mu"]], n, 1), matrix(sig, n, 1), matrix(nu, n, 1), n_train + seq_along(test))
  rows[[s]] <- data.table(symbol = s, test_year = test_year, n_test = length(test),
    mu = c[["mu"]], omega = c[["omega"]], alpha1 = c[["alpha1"]], gamma1 = g, beta1 = c[["beta1"]],
    garch_nu = c[["shape"]], loglik = rugarch::likelihood(f), nu = nu,
    log_score = mean(ev$log_density), fz99 = mean(ev$fz99), fz975 = mean(ev$fz975),
    hit99 = mean(ev$hit99), fit_seconds = fit_sec)
  paths[[s]] <- data.table(symbol = s, k = seq_along(test), sigma = sig[n_train + seq_along(test)])
}
dir.create("crosscheck", showWarnings = FALSE)
fwrite(rbindlist(rows), "crosscheck/pipeline.csv")
fwrite(rbindlist(paths), "crosscheck/pipeline-sigma.local.csv")   # gitignored: sigma paths reveal returns
cat(sprintf("R %s, rugarch %s\n", getRversion(), packageVersion("rugarch")))
print(rbindlist(rows)[, .(symbol, beta1, garch_nu, nu, fz99, hit99)])
