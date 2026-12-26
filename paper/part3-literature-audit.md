# Part 3 literature and novelty audit (Phase 0, started 2026-12-09)

These are the citations the external review proposed for positioning. I checked each against public bibliographic records (publisher, RePEc, repository) on 2026-12-09. **Checked** means the title, authors and venue match a public record. I have not read the full texts. Before any of these go into `paper/literature_review.md`, check each DOI and the volume and page numbers directly.

| Citation as given in the review | What the records show | Status |
|---|---|---|
| Patton, Ziegel & Chen (2019), *Dynamic semiparametric models for expected shortfall (and value-at-risk)*, J. Econometrics | Already in the bibliography, checked against its DOI on 2026-12-01 | Checked |
| *Anticipating extreme losses using score-driven shape filters* (2022) | Ayala, Blazsek & Escribano, *Studies in Nonlinear Dynamics & Econometrics* **27(4), 449–484 (2023)**, published online 10 Oct 2022, open access, DOI 10.1515/snde-2021-0102 | Checked against the publisher page (2026-12-11). **Cite as 2023, 27(4)** |
| *Modeling extreme events: time-varying extreme tail shape* (2023) | D'Innocenzo, Lucas, Schwaab & Zhang, *Journal of Business & Economic Statistics* **42(3), 903–917, 2024**. Earlier versions: ECB WP 2524 (2021), Riksbank WP 399 (updated June 2023) | Checked. **Cite the 2024 JBES version, not "2023".** |
| *Testing and modelling time-varying (a)symmetric tails* (2026) | Palumbo, *Quantitative Finance* (2026; proof id RQUF A 2667881). The Cambridge working paper version (CWPE 2111) is titled *Testing and Modelling Time Series with Time Varying Tails* | Checked. **The title wording differs from the review's**, and the DOI is not yet confirmed |
| Gneiting & Ranjan (2011) | *Comparing density forecasts using threshold- and quantile-weighted scoring rules*, JBES 29(3), 411–422, DOI 10.1198/jbes.2010.08110 | Checked |

Also found:
- Li & Peng (2026), *Time-Varying Tails: Estimation, Inference, and Risk Measurement*, arXiv 2611.06005. It models the extreme value index as a smooth function of time and gives a tail-stability test.
- Mazur & Pipień (2018), SNDE 22(5). It finds that tail thickness and asymmetry in long S&P 500 series vary over time.

## What this means for novelty

**Already done by others; do not claim:**
- Score-driven dynamic Student-t or other shape filters (Ayala et al.; Palumbo).
- Separate dynamics for the upper and lower tails (Palumbo).
- An LM test for tail-index dynamics (Palumbo).
- Dynamic GPD tail shape with recovery under misspecification (D'Innocenzo et al.).
- Tail-weighted proper scoring (Gneiting & Ranjan).
- The FZ0 joint VaR/ES loss and semiparametric dynamic VaR/ES (Patton et al.).

Ayala et al. and Palumbo both report that dynamic shape **improves** VaR/ES. That looked like the opposite of our 99% result; see the reconciliation below. Candidate reasons: their scoring rules and samples; FZ0 versus coverage tests; one series versus 1,800 stocks; and whether volatility is modelled jointly or in two stages.

**Defensible contributions, still to verify against the full texts:**
1. **Scale.** The log-versus-99%-FZ0 disagreement for dynamic shape, measured on matched out-of-sample stock-days in 17 equity markets (7.4M stock-days in the v8 report). It is stable across block lengths and crisis exclusion; see `expansion/v8/inference/`.
2. **Two-stage versus joint filtering.** Joint scale–shape filtering absorbs most of the two-stage density gain in every region.
3. **Tuning that nests fixed inside dynamic.** Nested validation, with the dynamic model able to switch itself off, turns dynamics off at the 99% target in about half of panel-years, and tuned dynamic still loses to tuned fixed at 99%.
4. **Part 3 (planned).** An oracle, specification, estimation and volatility decomposition of when the tail predictability that exists can actually be exploited.

## Reconciliation with Ayala et al. and Palumbo (read 2026-12-11)

**Sources read:**
- Ayala, Blazsek & Escribano, full open-access text on the De Gruyter page.
- Palumbo, the Cambridge working paper CWPE 2111 (January 2021; repository DOI 10.17863/CAM.65414). The 2026 *Quantitative Finance* proof could not be retrieved (HTTP 403), so the points below rest on the working paper and should be rechecked against the published version before citing details. The journal DOI 10.1080/14697688.2026.2667881 comes from a search snippet and is not yet confirmed.

| | Ayala et al. (2023) | Palumbo (CWPE 2111) | This study |
|---|---|---|---|
| Data | One series: S&P 500, daily, Feb 1990–Oct 2021 | Dow Jones index (in-sample) and 5-year Italy CDS; the out-of-sample exercise uses **CDS only**, 730 days | 1,621 single stocks in 17 equity markets (7.4M matched stock-days), plus ETFs and crypto |
| Model | Score-driven EGARCH with dynamic location, scale and **shape (skew, tail, peakedness)**: EGB2, NIG, Skew-Gen-t | DCS / Beta-t-EGARCH scale with dynamic symmetric or **separate upper and lower** tail indices (generalised t) | Symmetric Student-t; GJR or EWMA scale; pooled GAS ν |
| Scale–shape estimation | **Joint**, one likelihood; expanding window | **Joint**, one likelihood; re-estimated daily | Mainly **two-stage** (GJR first, then ν); joint variants in v3 and v3.1 |
| Targets | 1-day VaR at 99% (Monte Carlo) in three crisis windows (dot-com, 2008–09, COVID) | 1-day VaR and ES in both tails at several quantile levels | 1-day VaR and ES at 97.5% and 99%, plus log score |
| Evaluation | Kupiec, Christoffersen and the Basel traffic light: **absolute coverage tests per model** | Christoffersen coverage and independence; Du–Escanciano unconditional ES backtest; predictive likelihood | **Comparative strictly consistent loss**: FZ0 differences on matched stock-days with block-bootstrap intervals; MCS |
| Claim | Dynamic shape "improves the VaR measurements": better coverage in all three windows | Dynamic (especially asymmetric) tails fit CDS ES better; equity-index tail movements are "not particularly persistent" | Two-stage dynamic ν improves density but worsens 99% FZ0 in 13 of 16 markets |

**Why the results do not contradict each other:**

1. **Different questions.** Coverage tests ask whether a model's violations are consistent with the nominal level. FZ0 differences ask which model's VaR and ES pair scores better. A model can pass more coverage tests and still lose on FZ0, for example by being conservative. Neither paper reports a comparative VaR/ES loss, and neither uses FZ0.
2. **Joint versus two-stage.** Both papers estimate scale and shape jointly. Our own joint result points the same way as theirs: in v3.1 pooled joint filtering, J3P − J1 at 99% FZ0 is −0.00129 [−0.00194, −0.00069] before 2013 and −0.00076 [−0.00118, −0.00040] over all years (`expansion/long-v1/v3/pooled/RESULTS-pooled.md`). That is a small gain. The 99% penalty we report belongs to the **two-stage** setup, where ν partly absorbs volatility misspecification. The Phase 1 pilot reproduces this under known truth (O3: EWMA volatility with constant ν gives spurious dynamics that improve log score and worsen 99% FZ0).
3. **Persistence.** Palumbo's out-of-sample gains come from CDS, where both tails are "very persistent", while his equity-index tail dynamics are not persistent. In the oracle pilot, a 99% gain appears only with strong, persistent dynamics (A = 0.7, B = 0.97, with enough data), and the effect at A = 0.3 is indistinguishable from 0. Single-stock tails may sit in the second regime. Phase 1 (running) maps this boundary.
4. **Skewness.** Ayala et al. let skewness vary over time, and Palumbo separates the two tails. Our forecasters are symmetric, so part of their gain may come from asymmetry, which we do not model. This is a gap: the planned asymmetric-tails simulation, Phase 2.
5. **Sample size and selection.** One index over three crisis windows, or 730 CDS days, against millions of stock-days with paired inference. Crisis-window backtests reward a model that adapts fast in crises. Our A4 sweep shows the 99% penalty survives excluding the crises (+0.00298, 15 panels).

**Positioning sentence for the paper (draft):** "Score-driven shape filters have been reported to improve VaR coverage for single equity indices and CDS when scale and shape are estimated jointly (Ayala et al., 2023; Palumbo, 2026). We find that the same idea, implemented two-stage on 1,621 individual stocks and scored with a strictly consistent joint VaR/ES loss, improves density forecasts but worsens 99% FZ0. Joint estimation removes the penalty and leaves a small gain, consistent with those studies."

## Still to do in Phase 0

- Check the Palumbo points above against the published *Quantitative Finance* version, and confirm its DOI, volume and pages.
- Confirm the volume and pages of the remaining entries before adding them to the bibliography.
