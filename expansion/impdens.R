# Option-implied density forecasts (expansion/PROTOCOL-impdens.md). Source R/shape.R and expansion/ivrv.R first.
suppressPackageStartupMessages(library(data.table))

# Panel with ATM IV and smile curvature; same cleaning as ivrv_panel, plus bf25_rel.
impdens_panel <- function(path = IVRV_PANEL) {
  con <- gzfile(path); p <- fread(text = readLines(con), select = c("symbol", "date", "dte", "atm", "bf25_rel")); close(con)
  p[, symbol := gsub("/", ".", symbol, fixed = TRUE)][, date := as.IDate(date)]
  p <- p[is.finite(atm) & atm > 0 & atm < 5 & is.finite(bf25_rel)]
  unique(p, by = c("symbol", "date"))[order(symbol, date)]
}

# Smile covariate b: winsorise at pooled training 1/99%, centre by stock (>= 50 training quotes) else pooled, scale by pooled sd.
smile_x <- function(B, train) {
  lim <- quantile(B[train, ], c(.01, .99), na.rm = TRUE); B <- pmin(pmax(B, lim[1]), lim[2])
  pooled <- mean(B[train, ], na.rm = TRUE)
  ctr <- apply(B[train, , drop = FALSE], 2, function(v) if (sum(!is.na(v)) >= 50) mean(v, na.rm = TRUE) else pooled)
  Bc <- sweep(B, 2, ctr); s <- sd(Bc[train, ], na.rm = TRUE); Bc <- Bc / s; Bc[is.na(Bc)] <- 0
  list(x = Bc, lim = lim, sd = s)
}

# V2 scale: s* = sigma * exp(kappa + theta * d) where d is known, sigma otherwise; per-stock nu refitted given (kappa, theta).
v2_mult <- function(D, known, k, th) { m <- matrix(1, nrow(D), ncol(D)); m[known] <- exp(k + th * D[known]); m }
fit_v2 <- function(z, D, known) {
  prof <- function(p) { m <- v2_mult(D, known, p[1], p[2]); zs <- z / m; v <- constant(zs)
    -mean(lf(zs, matrix(v, nrow(z), ncol(z), byrow = TRUE)) - log(m)) }
  starts <- list(c(0, 0), c(0, .5), c(-.2, 1))
  fits <- lapply(starts, function(s) optim(s, prof, method = "L-BFGS-B", lower = c(-1, -.5), upper = c(1, 1.5)))
  ok <- Filter(function(f) is.finite(f$value), fits); best <- ok[[which.min(vapply(ok, `[[`, 0., "value"))]]
  m <- v2_mult(D, known, best$par[1], best$par[2])
  list(kappa = best$par[1], theta = best$par[2], nu = constant(z / m), conv = best$convergence)
}
