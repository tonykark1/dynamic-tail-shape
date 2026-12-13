# Model specifications

The return equation is $r_t = \mu_t+\sigma_t z_t$, with returns in percentage log units. Given degrees of freedom $\nu>2$, $z$ is unit-variance Student-t. Its log density is the difference of log gamma functions at $(\nu+1)/2$ and $\nu/2$, minus $\log(\pi(\nu-2))/2$, minus $(\nu+1)\log(1+z^2/(\nu-2))/2$. Raw-return log density subtracts $\log \sigma_t$.

M0 uses a unit normal with the same scale and mean as the other models. M1 fits each security's fixed degrees of freedom by training likelihood on $[2.1,60]$. M2 fits shape from the previous 250 standardized observations, with 125 and 500 as sensitivity cases. For all three volatility specifications, the volatility filter advances with lagged realized returns while its training parameters remain frozen. Under GJR, the standard one-step variance recursion uses the lagged squared innovation and a separate coefficient on negative innovations. Symmetric GARCH sets the asymmetry coefficient to zero. EWMA uses persistence 0.94 and the training mean. M0 is a Gaussian shape contrast on a common scale path estimated under Student-t. A separately estimated Gaussian volatility model answers a different question.

M3 uses the bounded link $\nu=2.1+57.9\operatorname{logit}^{-1}(\eta)$. Let $h=\nu-2$ and $x=z^2$. Differentiating the standardized log density with respect to shape gives
```math
\frac{\partial \ell}{\partial \nu}
=\tfrac12\left[
\psi((\nu+1)/2)-\psi(\nu/2)-1/h
-\log(1+x/h)+(\nu+1)x/(h(h+x))
\right].
```
The unscaled state score multiplies this by $57.9p(1-p)$ where $p=\operatorname{logit}^{-1}(\eta)$. The update is $\eta_{t+1}=(1-B)\bar\eta+B\eta_t+A s_t$. Independent states share trained coefficients $0\le A\le5$, $0\le B\le0.98$. Each asset starts at its fixed M1 offset. The observation on date $t$ updates the forecast for date $t+1$. Two training optimizer starts are compared with the nested fixed model.

M4 reuses the Milestone 8 one-layer, eight-unit LSTM and its standardized likelihood and shape shrinkage. It uses 20 lagged standardized innovations with fixed clipping, a 0.01 shrinkage coefficient, CPU seed 6810, and up to 18 epochs with four-epoch validation patience. The validated epoch is scored once on the chronological evaluation interval. Bounds are the same as M3.

M5 maps a 0.90 exponentially smoothed series of lagged clipped absolute standardized innovations through a hyperbolic tangent. A shared regularized likelihood fits its coefficient and intercept relative to the M1 offsets. M6 fits generalized Pareto excesses of standardized losses above the training 90th percentile, under the shared GJR scales.

At lower-tail probability $\alpha$, Student-t quantiles use the standard t quantile multiplied by $\sqrt{(\nu-2)/\nu}$. Analytic ES uses the truncated first moment of the same scaled distribution. Report return quantiles and ES as negative tail values where applicable. Loss VaR and ES reverse the sign. Evaluate paired FZ0 only when predicted return ES is negative, with the matched tail probability. Portfolio risk uses weighted simple returns and a single pretest Gaussian copula across model specifications.
