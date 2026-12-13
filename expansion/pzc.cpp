// Patton, Ziegel and Chen (2019) one-factor GAS and hybrid GAS/GARCH VaR/ES recursions (expansion/PROTOCOL-pzc.md).
// kappa_t = beta kappa_{t-1} + gamma H_{t-1}/ES_{t-1} + delta log max(|y_{t-1}|, floor);  VaR = a e^kappa, ES = b e^kappa
// H_{t-1} = (1/alpha) 1{y <= VaR} y - ES.  FZ0 = 1{y<=v}(v-y)/(-alpha e) + v/e + log(-e) - 1 (same as evaluate()).
#include <Rcpp.h>
#include <cmath>
using namespace Rcpp;

// [[Rcpp::export]]
double pzc_loss(NumericVector y, int nfit, double alpha, double beta, double gamma, double delta,
                double a, double b, double lfloor) {
  double k = 0, s = 0;
  for (int t = 0; t < nfit; t++) {
    double ek = std::exp(k), v = a * ek, e = b * ek, yt = y[t];
    double x = yt <= v ? v - yt : 0.0;
    s += x / (-alpha * e) + v / e + std::log(-e) - 1.0;
    double H = (yt <= v ? yt / alpha : 0.0) - e;
    k = beta * k + gamma * H / e + delta * std::max(std::log(std::fabs(yt)), lfloor);
    if (!std::isfinite(k) || std::fabs(k) > 30) return R_PosInf;
  }
  return std::isfinite(s) ? s / nfit : R_PosInf;
}

// [[Rcpp::export]]
List pzc_path(NumericVector y, double alpha, double beta, double gamma, double delta, double a, double b, double lfloor) {
  int n = y.size(); NumericVector v(n), e(n); double k = 0;
  for (int t = 0; t < n; t++) {
    double ek = std::exp(k); v[t] = a * ek; e[t] = b * ek;
    double yt = y[t], H = (yt <= v[t] ? yt / alpha : 0.0) - e[t];
    k = beta * k + gamma * H / e[t] + delta * std::max(std::log(std::fabs(yt)), lfloor);
    k = std::max(-30.0, std::min(30.0, k));
  }
  return List::create(_["v"] = v, _["e"] = e);
}
