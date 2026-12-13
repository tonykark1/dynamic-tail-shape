# IV/RV launcher (PROTOCOL-ivrv.md): test years 2021-2026 on the US GJR panel, at most 4 BelowNormal Rscript workers,
# then the E1 tail-day study and the report. Waits for the Phase 1 and EVT launchers so the machine total stays at 4 workers.
$repo = Split-Path $PSScriptRoot -Parent
$py = (Get-Command python).Source
$rscript = 'C:\Program Files\R\R-4.6.1\bin\x64\Rscript.exe'
$dir = Join-Path $repo 'expansion\ivrv'; $log = Join-Path $dir 'launch-ivrv.log'
New-Item -ItemType Directory -Force (Join-Path $dir 'stage') | Out-Null
while (Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*launch_phase1.ps1*' -or $_.CommandLine -like '*launch_evt.ps1*' -or $_.CommandLine -like '*launch_v8.ps1*' -or $_.CommandLine -like '*launch_pzc.ps1*' }) { Start-Sleep 60 }
Add-Content $log "start $(Get-Date -Format s)"
$queue = [System.Collections.Queue]::new(); 2021..2026 | ForEach-Object { $queue.Enqueue($_) }
$running = @()
while ($queue.Count -or $running.Count) {
  $running = @($running | Where-Object { -not $_.HasExited })
  while ($queue.Count -and $running.Count -lt 4) {
    $y = $queue.Dequeue()
    if (Test-Path (Join-Path $dir "stage\ivrv-$y.rds")) { continue }
    $p = Start-Process -FilePath $rscript -ArgumentList '--vanilla', 'expansion/worker_ivrv.R', "$y" -WorkingDirectory $repo -NoNewWindow -PassThru `
      -RedirectStandardOutput (Join-Path $dir "worker-$y.out") -RedirectStandardError (Join-Path $dir "worker-$y.err")
    try { $p.PriorityClass = 'BelowNormal' } catch {}
    Add-Content $log "year $y pid $($p.Id) started $(Get-Date -Format s)"; $running += $p
  }
  Start-Sleep 15
}
Add-Content $log "workers done $(Get-Date -Format s)"
$p = Start-Process -FilePath $py -ArgumentList '-I', 'expansion\ivrv_tailstudy.py' -WorkingDirectory $repo -NoNewWindow -PassThru `
  -RedirectStandardOutput (Join-Path $dir 'E1.out') -RedirectStandardError (Join-Path $dir 'E1.err')
try { $p.PriorityClass = 'BelowNormal' } catch {}
$p.WaitForExit(); Add-Content $log "E1 exited $($p.ExitCode) at $(Get-Date -Format s)"
$p = Start-Process -FilePath $rscript -ArgumentList '--vanilla', 'expansion/report_ivrv.R' -WorkingDirectory $repo -NoNewWindow -PassThru `
  -RedirectStandardOutput (Join-Path $dir 'report.out') -RedirectStandardError (Join-Path $dir 'report.err')
try { $p.PriorityClass = 'BelowNormal' } catch {}
$p.WaitForExit(); Add-Content $log "report exited $($p.ExitCode) at $(Get-Date -Format s)"
