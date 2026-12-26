# Is the neural 99% gain neural, or only tail training? (addendum to PROTOCOL-garchx.md, frozen before scoring)

## Status

Retrospective. User request (2026-12-24), made after the PROTOCOL-garchx.md results were read. There, an LSTM shape trained on FZ0 beat a likelihood-trained fixed ν on the implied-volatility scale V2 at 99% (N2, −0.00653, dependent on April 2025). That contrast mixes two things, the training objective and the network. This addendum separates them. The test years 2021 to 2026 have been inspected many times.

## Models

All use the stored V2 scale and residuals (`expansion/garchx/lstm-inputs/YEAR.sig.rds`), the same stocks and days.

- F99, F975, Flog and D99, D975, Dlog: the v8 tuned fixed and tuned dynamic shape layers (`tune()` in `expansion/tune.R`, unchanged), with nested validation 750/250 inside the training window, tuned for 99% FZ0, 97.5% FZ0 and log score.
- V2c and V2Gc: the fixed ν of V2, or the V2G shape path, plus one constant offset on the logit scale of ν per year, common to all stocks. The offset minimises the exact loss of the network, FZ0 at 97.5% plus 99% with the 0.01 shrinkage penalty, on training days 1 to 1,000. V2Gc is the network with its inputs removed.
- V2, V2G and Lfz are read from stored outputs.

## Hypotheses (99% FZ0, all matched stock-days, 95% interval excluding 0)

- T1. Lfz − F99 < 0: the network beats a tail-trained fixed shape.
- T2. F99 − V2 < 0: tail training of a fixed shape helps on the V2 scale.
- T3. Lfz − V2Gc < 0: the network beats its own input-free version.
- T4. D99 − F99, two-sided: tuned dynamics against tuned fixed.

Bonferroni intervals (0.05/4) are reported beside the 95% ones. Because N2 depended on 3 and 4 April 2025, every contrast is also reported without April 2025, and T1 and T3 are called robust only if they hold there too. If T1 and T3 are not supported, the reading is that no evidence remains that the network adds anything to tail training at 99%. Other contrasts are reported as found.

## Inference and checks

Date-level means, 20-session circular block bootstrap, 2,000 replications (20,000 for Bonferroni), seed 20261201. The V2 and V2G scores rebuilt here must reproduce the stored ones. The offset fit is tested on simulated data and its FZ0 is checked against an independent formula.

Code: `expansion/worker_tailfix.R`, `expansion/report_tailfix.R`, `tests/test_tailfix.R`. At most 4 BelowNormal R workers, no GPU.

## Deviations and outcome

1. **2026-12-24, V2 definition (before any test score was read).** The first run stopped in 2022, 2024 and 2025 at the parity check against the stored V2 scores. In each of these years one stock has a fitted nu at the lower limit 2.1, and passing it through the clamped logit moved its log score by up to 0.0005. V2 now uses the fitted nu directly, as in the stored run. The tolerance is unchanged. With this definition V2 matches in all six years. The completed years 2021, 2023 and 2026 already matched and were not rerun. The offset models keep the clamped base, as the network does. The parity check now runs before tuning.

**Outcome (2026-12-24).** 688,322 stock-days, 0 refit failures. All on 99% FZ0.

- **T1 not supported.** Lfz - F99 = +0.00155 [-0.00340, +0.00717], and -0.00049 [-0.00407, +0.00339] without April 2025.
- **T2 supported at 95% only.** F99 - V2 = -0.00808 [-0.01878, -0.00059]. It fails Bonferroni and includes zero without April 2025.
- **T3 not supported.** Lfz - V2Gc = +0.00122 [-0.00177, +0.00485].
- **T4 no difference.** D99 - F99 = +0.00278 [-0.00061, +0.00765].

Under the frozen reading rule, no evidence remains that the network adds anything to tail training at 99%. One offset per year, trained on the same loss, recovers the whole gain over V2 (V2c - V2 = -0.00698 [-0.01266, -0.00230], and -0.00463 [-0.00783, -0.00174] without April 2025). That contrast was reported but was not a predeclared hypothesis. An interval that includes zero is not proof of equality.
