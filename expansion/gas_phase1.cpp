// C++ versions of R/shape.R gas() and the pooled GAS objective -mean(lf(z, gas(z, base, a, b))), for expansion/sim_phase1.R.
// Same recursion: nu_t = shape(e_t); e_{t+1} = (1 - b) base + b e_t + a score(z_t, e_t).
// The e-only parts of the log density, lgamma((v+1)/2) - lgamma(v/2) - log(pi h)/2, and of the score,
// digamma((v+1)/2) - digamma(v/2) - 1/h, are tabulated on e in [-12, 12] (step 2.5e-4) and linearly interpolated;
// outside that range they are computed exactly. tests/test_phase1.R checks agreement with the R code to 1e-6.
#include <Rcpp.h>
#include <cmath>
#include <vector>
using namespace Rcpp;

static const double E0 = -12.0, E1 = 12.0, DE = 2.5e-4;
static std::vector<double> TA, TD;
static inline double shp(double e) { return 2.1 + 57.9 / (1.0 + std::exp(-e)); }
static inline double Aexact(double e) { double v = shp(e), h = v - 2.0;
  return R::lgammafn((v + 1.0) / 2.0) - R::lgammafn(v / 2.0) - 0.5 * std::log(M_PI * h); }
static inline double Dexact(double e) { double v = shp(e), h = v - 2.0;
  return R::digamma((v + 1.0) / 2.0) - R::digamma(v / 2.0) - 1.0 / h; }
static void init() {
  if (!TA.empty()) return;
  int m = (int)std::lround((E1 - E0) / DE) + 1; TA.resize(m); TD.resize(m);
  for (int k = 0; k < m; k++) { double e = E0 + k * DE; TA[k] = Aexact(e); TD[k] = Dexact(e); }
}
static inline void tab(double e, double &A, double &D) {
  if (e <= E0 || e >= E1 - DE) { A = Aexact(e); D = Dexact(e); return; }
  double u = (e - E0) / DE; int k = (int)u; double w = u - k;
  A = TA[k] + w * (TA[k + 1] - TA[k]); D = TD[k] + w * (TD[k + 1] - TD[k]);
}

// [[Rcpp::export]]
NumericMatrix gas_path_cpp(NumericMatrix z, NumericVector base, double a, double b) {
  init(); int n = z.nrow(), N = z.ncol(); NumericMatrix out(n, N);
  for (int j = 0; j < N; j++) {
    double bj = base[j % base.size()], e = bj;
    for (int i = 0; i < n; i++) {
      double v = shp(e), h = v - 2.0, x = z(i, j) * z(i, j), p = 1.0 / (1.0 + std::exp(-e)), A, D; tab(e, A, D);
      out(i, j) = v;
      e = (1.0 - b) * bj + b * e + a * 0.5 * (D - std::log1p(x / h) + (v + 1.0) * x / (h * (h + x))) * 57.9 * p * (1.0 - p);
    }
  }
  return out;
}

// [[Rcpp::export]]
double gas_nll_cpp(NumericMatrix z, NumericVector base, double a, double b) {
  init(); int n = z.nrow(), N = z.ncol(); double s = 0;
  for (int j = 0; j < N; j++) {
    double bj = base[j % base.size()], e = bj;
    for (int i = 0; i < n; i++) {
      double v = shp(e), h = v - 2.0, x = z(i, j) * z(i, j), p = 1.0 / (1.0 + std::exp(-e)), A, D; tab(e, A, D);
      double l1 = std::log1p(x / h);
      s += A - (v + 1.0) / 2.0 * l1;
      e = (1.0 - b) * bj + b * e + a * 0.5 * (D - l1 + (v + 1.0) * x / (h * (h + x))) * 57.9 * p * (1.0 - p);
    }
  }
  return -s / ((double)n * N);
}
