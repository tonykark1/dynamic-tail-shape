# Constant logit offset trained on the network's loss (PROTOCOL-tailfix.md). Source R/shape.R and expansion/calib.R first.
# base: matrix of eta conformable with z. Loss as expansion/lstm_v9.py: FZ0 97.5% + FZ0 99% + 0.01 (log(nu - 2) - log(nu0 - 2))^2.
offset_loss <- function(c, z, base) { v <- shape(base + c)
  mean(fz0(z, v, .025) + fz0(z, v, .01) + .01 * (log(v - 2) - log(shape(base) - 2))^2) }
fit_offset <- function(z, base) {   # FZ0 need not be convex in the offset: grid, then a local search
  g <- seq(-4, 4, by = .25); val <- vapply(g, offset_loss, 0., z = z, base = base); i <- which.min(val)
  o <- optimize(offset_loss, c(g[max(1, i - 1)], g[min(length(g), i + 1)]), z = z, base = base, tol = 1e-5)
  c(offset = if (o$objective <= val[i]) o$minimum else g[i], edge = i %in% c(1L, length(g)))
}
