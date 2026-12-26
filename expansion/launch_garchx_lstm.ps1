# GPU part of PROTOCOL-garchx.md: LSTM on the implied-volatility scale, likelihood loss then FZ0 loss.
# 3 BelowNormal processes, sizes fixed to the v9-4 choice per year.
$repo = Split-Path $PSScriptRoot -Parent
$py = "$env:USERPROFILE\.venvs\dts-gpu\Scripts\python.exe"
$dir = Join-Path $repo 'expansion\garchx'; $log = Join-Path $dir 'launch-lstm.log'
(Get-Process -Id $PID).PriorityClass = 'BelowNormal'   # inherited by the children
$env:OMP_NUM_THREADS = '2'; $env:MKL_NUM_THREADS = '2'
$env:V9_INPUTS = Join-Path $dir 'lstm-inputs'; $env:V9_CONFIG_FROM = Join-Path $repo 'expansion\v9-lstm\gas'
Set-Location $repo
foreach ($loss in 'nll', 'fz') {
  $env:V9_LOSS = $loss; $env:V9_ROOT = Join-Path $dir "lstm-$loss"
  Add-Content $log "$loss start $(Get-Date -Format s)"
  & $py -u expansion/run_v9.py fz 3 | Add-Content $log
  Add-Content $log "$loss exit $LASTEXITCODE $(Get-Date -Format s)"
}
