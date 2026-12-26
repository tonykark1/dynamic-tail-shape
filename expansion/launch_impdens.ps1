# Option-implied density launcher (PROTOCOL-impdens.md): test years 2021-2026 at lag 1 and lag 2,
# at most 4 BelowNormal Rscript workers, then the report. No GPU.
$repo = Split-Path $PSScriptRoot -Parent
$rscript = 'C:\Program Files\R\R-4.6.1\bin\x64\Rscript.exe'
$dir = Join-Path $repo 'expansion\impdens'; $log = Join-Path $dir 'launch-impdens.log'
New-Item -ItemType Directory -Force $dir | Out-Null
Add-Content $log "start $(Get-Date -Format s)"
$queue = [System.Collections.Queue]::new()
foreach ($lag in 1, 2) { 2026..2021 | ForEach-Object { $queue.Enqueue(@($lag, $_)) } }
$running = @()
while ($queue.Count -or $running.Count) {
  $running = @($running | Where-Object { -not $_.HasExited })
  while ($queue.Count -and $running.Count -lt 4) {
    $t = $queue.Dequeue(); $lag = $t[0]; $y = $t[1]
    $stage = if ($lag -eq 1) { 'stage' } else { 'stage-lag2' }
    if (Test-Path (Join-Path $dir "$stage\impdens-$y.rds")) { continue }
    $env:IMPD_LAG = "$lag"
    $p = Start-Process -FilePath $rscript -ArgumentList '--vanilla', 'expansion/worker_impdens.R', "$y" -WorkingDirectory $repo -NoNewWindow -PassThru `
      -RedirectStandardOutput (Join-Path $dir "worker-$lag-$y.out") -RedirectStandardError (Join-Path $dir "worker-$lag-$y.err")
    try { $p.PriorityClass = 'BelowNormal' } catch {}
    Add-Content $log "lag $lag year $y pid $($p.Id) started $(Get-Date -Format s)"; $running += $p
  }
  Start-Sleep 10
}
Add-Content $log "workers done $(Get-Date -Format s)"
$p = Start-Process -FilePath $rscript -ArgumentList '--vanilla', 'expansion/report_impdens.R' -WorkingDirectory $repo -NoNewWindow -PassThru `
  -RedirectStandardOutput (Join-Path $dir 'report.out') -RedirectStandardError (Join-Path $dir 'report.err')
try { $p.PriorityClass = 'BelowNormal' } catch {}
$p.WaitForExit(); Add-Content $log "report exited $($p.ExitCode) at $(Get-Date -Format s)"
