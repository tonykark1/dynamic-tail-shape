# Price-error screen of the forward test (PROTOCOL-forward-2027.md, Addendum 2). It sees prices only, never a forecast or a score.
#   step   a move of more than 100 log points (a factor of 2.7) on a session whose high-low range is below 5% or unusable. That session is void.
#          A real collapse trades through a wide range, a change of price units does not.
#   spike  a move of more than 50 log points is undone within 5 sessions by one opposite move, to within 10% of the first, and the high-low
#          range of both sessions is below 10% or unusable. All sessions from the first to the second are void.
# y: returns in log points (dates x stocks). PK: (LN x log range)^2 from range_export.py, NA where the range is unusable.
price_screen <- function(y, PK, jump = 50, step = 100, quiet = 5, within = 5L, undone = .1, quiet_spike = 10) {
  stopifnot(identical(dim(y), dim(PK)), !is.null(colnames(y))); LN <- 100 / sqrt(4 * log(2)); out <- list()
  for (s in which(colSums(abs(y) > jump, na.rm = TRUE) > 0)) {
    i <- which(is.finite(y[, s])); r <- y[i, s]; g <- 100 * sqrt(PK[i, s]) / LN; small <- is.na(g) | g < quiet_spike; void <- character(length(r))   # i: sessions with a return
    for (t in which(abs(r) > jump & small)) { k <- t + seq_len(within); k <- k[k <= length(r)]
      k <- k[abs(r[k]) > jump & small[k] & abs(r[k] + r[t]) < undone * abs(r[t])]; if (length(k)) void[t:k[1]] <- "spike" }
    void[void == "" & abs(r) > step & (is.na(g) | g < quiet)] <- "step"; v <- which(void != "")
    if (length(v)) out[[length(out) + 1L]] <- data.frame(row = i[v], symbol = colnames(y)[s], reason = void[v], return = r[v], range = g[v])
  }
  if (length(out)) do.call(rbind, out) else data.frame(row = integer(), symbol = character(), reason = character(), return = numeric(), range = numeric())
}
