# Multi-horizon launcher (PROTOCOL-horizons.md): runs expansion/run_horizons.py (max 4 BelowNormal Rscript workers;
# order: US primary, US Monte Carlo replicate, Europe primary, US overlapping), then the report. Resumable.
param([string[]]$Only = @())
$Only = @($Only | ForEach-Object { $_ -split ',' } | Where-Object { $_ })
$repo = Split-Path $PSScriptRoot -Parent
$py = (Get-Command python).Source
$rscript = 'C:\Program Files\R\R-4.6.1\bin\x64\Rscript.exe'
$res = Join-Path $repo 'expansion\horizons'
$log = Join-Path $res 'launch-horizons.log'
New-Item -ItemType Directory -Force $res | Out-Null
Add-Content $log "start $(Get-Date -Format s)"
$args_ = @('expansion\run_horizons.py'); if ($Only.Count) { $args_ += @('--only', ($Only -join ',')) }
$p = Start-Process -FilePath $py -ArgumentList $args_ -WorkingDirectory $repo -NoNewWindow -PassThru `
  -RedirectStandardOutput (Join-Path $res 'run.out') -RedirectStandardError (Join-Path $res 'run.err')
try { $p.PriorityClass = 'BelowNormal' } catch {}
Add-Content $log "driver pid $($p.Id) started $(Get-Date -Format s)"
$p.WaitForExit(); Add-Content $log "driver exited $($p.ExitCode) at $(Get-Date -Format s)"
$p = Start-Process -FilePath $rscript -ArgumentList '--vanilla', 'expansion/report_horizons.R' -WorkingDirectory $repo -NoNewWindow -PassThru `
  -RedirectStandardOutput (Join-Path $res 'report.out') -RedirectStandardError (Join-Path $res 'report.err')
try { $p.PriorityClass = 'BelowNormal' } catch {}
$p.WaitForExit(); Add-Content $log "report exited $($p.ExitCode) at $(Get-Date -Format s)"
