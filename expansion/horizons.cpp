// Multi-horizon forecasts (PROTOCOL-horizons.md). For each origin t the one-day model is simulated
// forward for h-1 days; the h-th day is integrated analytically (conditional Monte Carlo), so the
// h-day forecast is an equal-weight mixture of M location-scale components. At h = 1 the mixture has
// one component and the forecast equals R/shape.R evaluate() exactly.
#include <Rcpp.h>
#include <algorithm>
#include <cmath>
using namespace Rcpp;

static inline double shape_(double e) { return 2.1 + 57.9 / (1.0 + std::exp(-e)); }
static inline double score_(double z, double e) {   // R/shape.R score()
  double v = shape_(e), h = v - 2.0, x = z * z, p = 1.0 / (1.0 + std::exp(-e));
  double d = .5 * (R::digamma((v + 1) / 2) - R::digamma(v / 2) - 1 / h - std::log1p(x / h) + (v + 1) * x / (h * (h + x)));
  return d * 57.9 * p * (1 - p);
}

// Student-t mixture: components loc + sc * T_nu, with sc already including sqrt((nu-2)/nu).
struct Mix { std::vector<double> loc, sc, nu; };
static double mixcdf(const Mix& m, double q) {
  double s = 0; for (size_t j = 0; j < m.loc.size(); ++j) s += R::pt((q - m.loc[j]) / m.sc[j], m.nu[j], 1, 0);
  return s / m.loc.size();
}
static double mixquant(const Mix& m, double a) {   // bracket by component quantiles, then bisection/secant (Illinois)
  double lo = R_PosInf, hi = R_NegInf;
  if (m.nu.size()) {
    bool same = std::all_of(m.nu.begin(), m.nu.end(), [&](double v) { return v == m.nu[0]; });
    double t0 = R::qt(a, m.nu[0], 1, 0);
    for (size_t j = 0; j < m.loc.size(); ++j) {
      double t = same ? t0 : R::qt(a, m.nu[j], 1, 0), x = m.loc[j] + m.sc[j] * t;
      lo = std::min(lo, x); hi = std::max(hi, x);
    }
  }
  if (hi - lo < 1e-12 * (1 + std::fabs(lo))) return lo;
  double flo = mixcdf(m, lo) - a, fhi = mixcdf(m, hi) - a; int side = 0;
  for (int it = 0; it < 100; ++it) {
    double x = (lo * fhi - hi * flo) / (fhi - flo), f = mixcdf(m, x) - a;
    if (std::fabs(f) < 1e-11 || hi - lo < 1e-10 * (1 + std::fabs(x))) return x;
    if (f < 0) { lo = x; flo = f; if (side == -1) fhi /= 2; side = -1; }
    else { hi = x; fhi = f; if (side == 1) flo /= 2; side = 1; }
  }
  return .5 * (lo + hi);
}
static double mixes(const Mix& m, double q, double a) {   // ES = E[X 1{X<=q}] / a
  double s = 0;
  for (size_t j = 0; j < m.loc.size(); ++j) {
    double v = m.nu[j], c = (q - m.loc[j]) / m.sc[j];
    s += m.loc[j] * R::pt(c, v, 1, 0) - m.sc[j] * (v + c * c) / (v - 1) * R::dt(c, v, 0);
  }
  return s / m.loc.size() / a;
}

// Simulate the one-day model forward. type 0 = fixed nu (nu0 per origin, b = a = 0), 1 = GAS nu.
// Returns a list of per-origin forecasts at horizon h. y, sig are indexed like the stage A2 span (0-based here).
// [[Rcpp::export]]
DataFrame horizon_t(NumericVector y, NumericVector sig, double mu, NumericVector gjr, IntegerVector origins, int h,
                    int M, NumericVector e0, double base, double A, double B) {
  double om = gjr[0], al = gjr[1], ga = gjr[2], be = gjr[3];
  int n = origins.size();
  NumericVector Y(n), ld(n), pit(n), q975(n), e975(n), q99(n), e99(n);
  Mix m; m.loc.resize(M); m.sc.resize(M); m.nu.resize(M);
  for (int r = 0; r < n; ++r) {
    int t = origins[r] - 1; double yy = 0; for (int k = 0; k < h; ++k) yy += y[t + k]; Y[r] = yy;
    for (int j = 0; j < M; ++j) {
      double S = 0, hh = sig[t] * sig[t], e = e0[t];
      for (int k = 0; k < h - 1; ++k) {
        double v = shape_(e), T = R::norm_rand() / std::sqrt(R::rchisq(v) / v), z = T * std::sqrt((v - 2) / v);
        double eps = std::sqrt(hh) * z; S += mu + eps;
        if (A != 0 || B != 0) e = (1 - B) * base + B * e + A * score_(z, e);
        hh = om + (al + ga * (eps < 0)) * eps * eps + be * hh;
      }
      double v = shape_(e); m.loc[j] = S + mu; m.nu[j] = v; m.sc[j] = std::sqrt(hh) * std::sqrt((v - 2) / v);
      if (h == 1) { m.loc.resize(1); m.sc.resize(1); m.nu.resize(1); break; }
    }
    int K = m.loc.size(); double mx = R_NegInf; std::vector<double> lj(K); double p = 0;
    for (int j = 0; j < K; ++j) { double c = (yy - m.loc[j]) / m.sc[j]; lj[j] = R::dt(c, m.nu[j], 1) - std::log(m.sc[j]); mx = std::max(mx, lj[j]); p += R::pt(c, m.nu[j], 1, 0); }
    double s = 0; for (int j = 0; j < K; ++j) s += std::exp(lj[j] - mx);
    ld[r] = mx + std::log(s / K); pit[r] = p / K;
    q975[r] = mixquant(m, .025); e975[r] = mixes(m, q975[r], .025);
    q99[r] = mixquant(m, .01); e99[r] = mixes(m, q99[r], .01);
    if (K != M) { m.loc.resize(M); m.sc.resize(M); m.nu.resize(M); }
  }
  return DataFrame::create(_["realized"] = Y, _["log_density"] = ld, _["pit"] = pit,
                           _["q975"] = q975, _["e975"] = e975, _["q99"] = q99, _["e99"] = e99);
}

// Filtered historical simulation: shocks resampled from the training standardised residuals zs (sorted),
// GJR recursion as above; the h-th day is integrated exactly over the n_train empirical atoms.
// [[Rcpp::export]]
DataFrame horizon_fhs(NumericVector y, NumericVector sig, double mu, NumericVector gjr, IntegerVector origins, int h,
                      int M, NumericVector zs) {
  double om = gjr[0], al = gjr[1], ga = gjr[2], be = gjr[3];
  int n = origins.size(), nz = zs.size();
  std::vector<double> pre(nz + 1, 0.); for (int i = 0; i < nz; ++i) pre[i + 1] = pre[i] + zs[i];
  NumericVector Y(n), q975(n), e975(n), q99(n), e99(n);
  std::vector<double> loc(M), sc(M);
  for (int r = 0; r < n; ++r) {
    int t = origins[r] - 1; double yy = 0; for (int k = 0; k < h; ++k) yy += y[t + k]; Y[r] = yy;
    int K = h == 1 ? 1 : M;
    for (int j = 0; j < K; ++j) {
      double S = 0, hh = sig[t] * sig[t];
      for (int k = 0; k < h - 1; ++k) {
        int i = std::min(nz - 1, (int)(unif_rand() * nz)); double eps = std::sqrt(hh) * zs[i]; S += mu + eps;
        hh = om + (al + ga * (eps < 0)) * eps * eps + be * hh;
      }
      loc[j] = S + mu; sc[j] = std::sqrt(hh);
    }
    auto cnt = [&](double q, std::vector<int>& c) { double s = 0;
      for (int j = 0; j < K; ++j) { c[j] = std::upper_bound(zs.begin(), zs.end(), (q - loc[j]) / sc[j]) - zs.begin(); s += c[j]; }
      return s / ((double)K * nz); };
    std::vector<int> c(K);
    for (int w = 0; w < 2; ++w) {
      double a = w == 0 ? .025 : .01, lo = R_PosInf, hi = R_NegInf;
      for (int j = 0; j < K; ++j) { lo = std::min(lo, loc[j] + sc[j] * zs[0]); hi = std::max(hi, loc[j] + sc[j] * zs[nz - 1]); }
      for (int it = 0; it < 200 && hi - lo > 1e-12 * (1 + std::fabs(lo)); ++it) { double x = .5 * (lo + hi); if (cnt(x, c) >= a) hi = x; else lo = x; }
      double q = hi, F = cnt(q, c), P = 0;
      for (int j = 0; j < K; ++j) P += (c[j] * loc[j] + sc[j] * pre[c[j]]) / nz;
      P /= K; double es = (P - q * (F - a)) / a;
      if (w == 0) { q975[r] = q; e975[r] = es; } else { q99[r] = q; e99[r] = es; }
    }
  }
  return DataFrame::create(_["realized"] = Y, _["q975"] = q975, _["e975"] = e975, _["q99"] = q99, _["e99"] = e99);
}
