# Recommended execution plan

Use 8 workers as the initial setting on this PC. The matched batch took 10.12 s at
that setting versus 23.41 s with one worker. The sampled aggregate working set was
5272 MiB. A 12-worker batch took 10.68 s
and used 7863 MiB. Larger asset jobs and storage patterns can change the ranking.

1. Keep the current estimation specifications. The production GJR pipeline estimates volatility parameters on the training
   period and advances variance each day. Freeze model and data hashes. Keep the existing rolling-250 shape rule and its
   separate 125/500 sensitivity variants. The 1,000-session and alternative cadence rows in the budget quantify hypothetical
   workloads. Periodic refitting changes the empirical procedure and requires a separate protocol.
2. Share fitted volatility, standardized innovations and fixed shape offsets across models. Persist results by asset
   and chronological block. Use one numerical-library thread per worker. Keep pooled fits separate from per-stock jobs.
3. Prioritize the native GAS kernel if runtime matters. The measured pooled GAS fit speedup was 4.6× in the
   compatibility benchmark. Before promotion, replay the frozen reference across all three volatility filters and
   adversarial parameter boundaries, compare fit parameters, shape paths, PITs and scores and version the output.
   The compiled variance update is a smaller optimization because the state loop is cheap.
4. Run a short 10-stock timing and restart gate before scheduling 100 or 500 stocks. Measure straggler fits, reject stale or
   corrupt checkpoints and verify completion manifests. Use 20-date batches for recurring jobs and a bounded timeout.
5. Benchmark portfolio simulation separately at target dimensions and simulation precision before budgeting a joint-risk run.
   The present CSVs cover marginal forecast operations. They do not authorize a wider empirical experiment.

## Budget interpretation

The model and shared-suite estimates scale independent operations by measured mixed-batch speedup. This is a capacity
planning assumption. Pooled M3, M4 and M5 time scales linearly from three stocks in the estimate and stays serial.
Startup and input cost are measured in the runtime data and omitted from the workload extrapolation. The gzip estimate
assumes serial per-row writing. Main-volatility alternate models have their own fit rows in the runtime CSV. Budget rows
assume shared Student-t GJR-GARCH scale and exclude portfolio simulation. Budget preserves the native R implementation
costs before any promotion of experimental C++.

Treat 125-session GJR budgets as conditional on obtaining an admissible fit. At that window, one of three ABBV fits
and two of three JPM fits failed both frozen solvers. Repeating those input cells in the pooled branch produced the same
three failures and blocked two pooled fits each for M3, M4 and M5. Estimates do not count the downstream work on
blocked cells or imply that a larger universe will converge at the observed rate.

## Optimizer telemetry and limitations

The CSV separates successful fits, failed fits, dependency blocks and rejected optimizer attempts. For volatility,
fallback events are retries with the second solver or the Gaussian constrained fallback. For GAS, a fallback event
means the fixed boundary won the likelihood comparison. SOLNP reports outer iterations and nlminb reports
iterations. R's optimize and L-BFGS-B wrappers expose objective evaluations or function counts for shape fits.
Adam steps and early-stopping epochs measure different work. A blank means the count was unavailable or mixed
with a different count type. The report includes actual peak worker working set. Each worker executes multiple
models, so those memory peaks cannot be attributed to a single model.

## Reproduce

Run `python work/run_dynamic_t_benchmark.py` with `1`, `4`, `8`, `12`, `repeat2`, `repeat3` and
`profiles` in that order. Run `work/benchmark_gas_native.R` with Rscript and the Rtools45 native compiler on PATH.
Run `python work/report_dynamic_t_benchmark.py`. Worker logs, per-fit observations and profiler samples are under
`measurements`. Raw solver counts retain their units since optimizer iterations, objective calls and Adam steps are
different quantities.
