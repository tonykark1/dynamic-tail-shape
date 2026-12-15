# Quick start: fixed vs GAS Student-t shape on simulated returns. Run from the repository root:
#   Rscript --vanilla scripts/quickstart.R
source("R/shape.R")                                   # Student-t density, GAS shape filter, VaR/ES scoring
set.seed(1)
n <- 1500; p <- 10; train <- 1:1000; test <- 1001:n
z <- matrix(rt(n * p, df = 5) * sqrt(3 / 5), n, p)    # unit-variance t(5): the true shape is constant
nu <- constant(z[train, ])                            # fixed shape per series, by maximum likelihood
ab <- fitgas(z[train, ], eta(nu))                     # pooled GAS update coefficients (A, B)
mu <- matrix(0, n, p); sig <- matrix(1, n, p)         # mean and volatility known here
fixed <- evaluate(z, mu, sig, matrix(nu, n, p, byrow = TRUE), test)
dyn <- evaluate(z, mu, sig, gas(z, eta(nu), ab[1], ab[2]), test)
cat(sprintf("Fitted nu (median): %.2f   GAS (A, B): %.3f, %.3f\n", median(nu), ab[1], ab[2]))
cat(sprintf("Log score, GAS - fixed: %+.5f   (higher is better)\n", mean(dyn$log_density - fixed$log_density)))
cat(sprintf("99%% FZ0,   GAS - fixed: %+.5f   (lower is better)\n", mean(dyn$fz99 - fixed$fz99)))
cat(sprintf("99%% breach rate: fixed %.2f%%, GAS %.2f%%\n", 100 * mean(fixed$hit99), 100 * mean(dyn$hit99)))
