// Joint score-driven scale and shape with Hansen (1994) skewed-t innovations (expansion v3).
// y_t = mu + exp(lam_t) eps_t, eps_t ~ standardized skewed-t(nu_t, xi) (zero mean, unit variance)
// lam_{t+1} = omega(1-phi) + phi lam_t + kappa s_lam + kstar sgn(-eps)(s_lam + 1)   [Beta-t-EGARCH, Harvey 2013]
// eta_{t+1} = (1-B) etabar + B eta_t + A s_eta,  nu = 2.1 + 57.9 logistic(eta)    [same link as R/shape.R]
#include <Rcpp.h>
#include <cmath>
using namespace Rcpp;

struct Skt { double nu, xi, logbc, a, b; };

static inline double shape_nu(double e) { return 2.1 + 57.9 / (1.0 + std::exp(-e)); }

static inline Skt skt_const(double nu, double xi) {
  Skt k; k.nu = nu; k.xi = xi;
  double logc = std::lgamma((nu + 1) / 2) - std::lgamma(nu / 2) - 0.5 * std::log(M_PI * (nu - 2));
  double c = std::exp(logc);
  k.a = 4 * xi * c * (nu - 2) / (nu - 1);
  k.b = std::sqrt(1 + 3 * xi * xi - k.a * k.a);
  k.logbc = std::log(k.b) + logc;
  return k;
}

// log density of the standardized skewed-t at eps; also returns d log f / d eps via grad
static inline double skt_logpdf(double eps, const Skt& k, double* grad) {
  double side = (eps < -k.a / k.b) ? (1 - k.xi) : (1 + k.xi);
  double w = (k.b * eps + k.a) / side, h = k.nu - 2;
  if (grad) *grad = -(k.nu + 1) * w * k.b / (side * (h + w * w));
  return k.logbc - (k.nu + 1) / 2 * std::log1p(w * w / h);
}

// [[Rcpp::export]]
List joint_path(NumericVector y, NumericVector par, int n_fit) {
  // par: mu, omega, phi, kappa, kstar, etabar, A, B, xi
  double mu = par[0], omega = par[1], phi = par[2], kappa = par[3], kstar = par[4];
  double etabar = par[5], A = par[6], B = par[7], xi = par[8];
  int n = y.size();
  NumericVector lam(n), eta(n), ll(n);
  double sd = 0, m = 0;
  for (int t = 0; t < n_fit; t++) m += y[t];
  m /= n_fit;
  for (int t = 0; t < n_fit; t++) sd += (y[t] - m) * (y[t] - m);
  lam[0] = 0.5 * std::log(sd / (n_fit - 1));
  eta[0] = etabar;
  double total = 0; bool ok = true; const double hh = 1e-5;
  for (int t = 0; t < n; t++) {
    double nu = shape_nu(eta[t]);
    Skt k = skt_const(nu, xi);
    double s = std::exp(lam[t]), eps = (y[t] - mu) / s, g;
    double lf = skt_logpdf(eps, k, &g);
    ll[t] = lf - lam[t];
    if (t < n_fit) total += ll[t];
    if (!std::isfinite(ll[t]) || std::fabs(lam[t]) > 10) { ok = false; break; }
    if (t + 1 == n) break;
    double s_lam = -1 - eps * g;
    double sgn = (eps < 0) ? 1.0 : ((eps > 0) ? -1.0 : 0.0);
    lam[t + 1] = omega * (1 - phi) + phi * lam[t] + kappa * s_lam + kstar * sgn * (s_lam + 1);
    double s_eta = 0;
    if (A > 0) {
      Skt kp = skt_const(shape_nu(eta[t] + hh), xi), km = skt_const(shape_nu(eta[t] - hh), xi);
      s_eta = (skt_logpdf(eps, kp, nullptr) - skt_logpdf(eps, km, nullptr)) / (2 * hh);
    }
    eta[t + 1] = (1 - B) * etabar + B * eta[t] + A * s_eta;
  }
  return List::create(_["ll"] = ok ? total : -1e10, _["lam"] = lam, _["eta"] = eta, _["logf"] = ll, _["ok"] = ok);
}

// Simulate the symmetric joint model (xi = 0) for recovery tests; returns y, lam and nu paths.
// [[Rcpp::export]]
List joint_sim(NumericVector par, int n, double lam0) {
  RNGScope scope;
  double mu = par[0], omega = par[1], phi = par[2], kappa = par[3], kstar = par[4];
  double etabar = par[5], A = par[6], B = par[7];
  NumericVector y(n), lam(n), nuv(n); double l = lam0, e = etabar; const double hh = 1e-5;
  for (int t = 0; t < n; t++) {
    double nu = shape_nu(e); Skt k = skt_const(nu, 0.0);
    double eps = R::rt(nu) * std::sqrt((nu - 2) / nu), g;
    y[t] = mu + std::exp(l) * eps; lam[t] = l; nuv[t] = nu;
    skt_logpdf(eps, k, &g);
    double s_lam = -1 - eps * g, sgn = (eps < 0) ? 1.0 : ((eps > 0) ? -1.0 : 0.0);
    Skt kp = skt_const(shape_nu(e + hh), 0.0), km = skt_const(shape_nu(e - hh), 0.0);
    double s_eta = (skt_logpdf(eps, kp, nullptr) - skt_logpdf(eps, km, nullptr)) / (2 * hh);
    l = omega * (1 - phi) + phi * l + kappa * s_lam + kstar * sgn * (s_lam + 1);
    e = (1 - B) * etabar + B * e + A * s_eta;
  }
  return List::create(_["y"] = y, _["lam"] = lam, _["nu"] = nuv);
}

// [[Rcpp::export]]
NumericVector skt_logpdf_vec(NumericVector z, double nu, double xi) {
  Skt k = skt_const(nu, xi); NumericVector out(z.size());
  for (int i = 0; i < z.size(); i++) out[i] = skt_logpdf(z[i], k, nullptr);
  return out;
}
