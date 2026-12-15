"""Independent side of the external cross-check.

Refits the same GJR-GARCH(1,1) with Student-t innovations using the Python `arch` package, takes
the fixed Student-t shape by ML with scipy, and scores one-day 99% VaR/ES and FZ0 with scipy's
Student-t, sharing no code with R/shape.R or rugarch. Run scripts/crosscheck_pipeline.R first.
Writes crosscheck/comparison.csv (aggregates only) and prints the differences.
"""
import time
from pathlib import Path

import numpy as np
import pandas as pd
import scipy
from arch import __version__ as arch_version
from arch import arch_model
from scipy import optimize, stats

ROOT = Path(__file__).resolve().parents[1]
pipe = pd.read_csv(ROOT / "crosscheck/pipeline.csv")
pipe_sig = pd.read_csv(ROOT / "crosscheck/pipeline-sigma.local.csv")
px = pd.read_csv(ROOT / "data/prices-decade-panel.csv", index_col="date", parse_dates=True)
N_TRAIN = 1000


def std_t_logpdf(z, nu):
    """Log density of a unit-variance Student-t."""
    k = np.sqrt((nu - 2) / nu)
    return stats.t.logpdf(z / k, nu) - np.log(k)


def var_es_fz(y, mu, sigma, nu, alpha):
    k = np.sqrt((nu - 2) / nu)
    q_std = stats.t.ppf(alpha, nu)
    es_std = -stats.t.pdf(q_std, nu) / alpha * (nu + q_std**2) / (nu - 1)
    q, e = mu + sigma * k * q_std, mu + sigma * k * es_std
    hit = (y <= q).astype(float)
    fz = hit * (q - y) / (-alpha * e) + q / e + np.log(-e) - 1  # FZ0 (Patton, Ziegel and Chen 2019)
    return fz, hit


rows = []
for _, r in pipe.iterrows():
    s, year = r["symbol"], str(r["test_year"])
    y = 100 * np.log(px[s]).diff()
    test = np.flatnonzero(px.index.year == int(year))
    train = np.arange(test[0] - N_TRAIN, test[0])
    t0 = time.perf_counter()
    res = arch_model(y.iloc[train].to_numpy(), mean="Constant", vol="GARCH", p=1, o=1, q=1,
                     dist="t", rescale=False).fit(disp="off")
    fit_sec = time.perf_counter() - t0
    p = res.params
    mu, om, a, g, b = p["mu"], p["omega"], p["alpha[1]"], p["gamma[1]"], p["beta[1]"]
    h = res.conditional_volatility[-1] ** 2
    yv = y.to_numpy()
    sig = np.empty(len(test))
    for i, t in enumerate(test):
        e1 = yv[t - 1] - mu
        h = om + (a + g * (e1 < 0)) * e1**2 + b * h
        sig[i] = np.sqrt(h)
    z_train = (yv[train] - mu) / res.conditional_volatility
    nu = optimize.minimize_scalar(lambda v: -std_t_logpdf(z_train, v).mean(), bounds=(2.1, 60),
                                  method="bounded", options={"xatol": 1e-8}).x
    yt = yv[test]
    logs = std_t_logpdf((yt - mu) / sig, nu) - np.log(sig)
    fz99, hit99 = var_es_fz(yt, mu, sig, nu, 0.01)
    fz975, _ = var_es_fz(yt, mu, sig, nu, 0.025)
    ps = pipe_sig.loc[pipe_sig.symbol == s, "sigma"].to_numpy()
    # Scoring-code check: scipy formulas applied to the pipeline's own mu, sigma and nu.
    fz99_same_inputs, _ = var_es_fz(yt, r["mu"], ps, r["nu"], 0.01)
    rows.append(dict(symbol=s, test_year=year, beta1_arch=b, beta1_rugarch=r["beta1"],
                     garch_nu_arch=p["nu"], garch_nu_rugarch=r["garch_nu"],
                     loglik_arch=res.loglikelihood, loglik_rugarch=r["loglik"],
                     sigma_max_rel_diff=np.max(np.abs(sig / ps - 1)),
                     sigma_mean_rel_diff=np.mean(np.abs(sig / ps - 1)),
                     nu_arch=nu, nu_rugarch=r["nu"],
                     log_score_arch=logs.mean(), log_score_rugarch=r["log_score"],
                     fz99_arch=fz99.mean(), fz99_rugarch=r["fz99"],
                     fz99_scoring_diff=fz99_same_inputs.mean() - r["fz99"],
                     fz975_arch=fz975.mean(), fz975_rugarch=r["fz975"],
                     hit99_arch=hit99.mean(), hit99_rugarch=r["hit99"],
                     fit_seconds_arch=fit_sec, fit_seconds_rugarch=r["fit_seconds"]))

out = pd.DataFrame(rows)
out["fz99_diff"] = out.fz99_arch - out.fz99_rugarch
out["log_score_diff"] = out.log_score_arch - out.log_score_rugarch
out["loglik_diff"] = out.loglik_arch - out.loglik_rugarch
out.to_csv(ROOT / "crosscheck/comparison.csv", index=False, float_format="%.8g")
print(f"arch {arch_version}, scipy {scipy.__version__}, numpy {np.__version__}")
cols = ["symbol", "beta1_arch", "beta1_rugarch", "sigma_mean_rel_diff", "sigma_max_rel_diff",
        "nu_arch", "nu_rugarch", "fz99_arch", "fz99_rugarch", "fz99_diff", "log_score_diff", "fz99_scoring_diff"]
print(out[cols].to_string(index=False, float_format=lambda v: f"{v:.6f}" if abs(v) > 1e-6 or v == 0 else f"{v:.1e}"))
print(f"Mean 99% FZ0: arch {out.fz99_arch.mean():.5f}, rugarch pipeline {out.fz99_rugarch.mean():.5f}, "
      f"difference {out.fz99_diff.mean():+.5f}")
