# Option-implied launcher (PROTOCOL-oi.md): stage O on the US GJR panel (max 4 BelowNormal workers), then the report.
# Resumable: finished years are skipped.
$repo = Split-Path $PSScriptRoot -Parent
$py = (Get-Command python).Source
$rscript = 'C:\Program Files\R\R-4.6.1\bin\x64\Rscript.exe'
$log = Join-Path $repo 'expansion\oi\launch-oi.log'
New-Item -ItemType Directory -Force (Split-Path $log) | Out-Null
Add-Content $log "start $(Get-Date -Format s)"
$env:EXP_OUT = 'expansion/long-v1'
$p = Start-Process -FilePath $py -ArgumentList 'expansion\run_oi.py' -WorkingDirectory $repo -NoNewWindow -PassThru `
  -RedirectStandardOutput (Join-Path $repo 'expansion\oi\run.out') -RedirectStandardError (Join-Path $repo 'expansion\oi\run.err')
try { $p.PriorityClass = 'BelowNormal' } catch {}
Add-Content $log "run_oi pid $($p.Id) started $(Get-Date -Format s)"
$p.WaitForExit(); Add-Content $log "run_oi exited $($p.ExitCode) at $(Get-Date -Format s)"
$p = Start-Process -FilePath $rscript -ArgumentList '--vanilla', 'expansion/report_oi.R' -WorkingDirectory $repo -NoNewWindow -PassThru `
  -RedirectStandardOutput (Join-Path $repo 'expansion\oi\report.out') -RedirectStandardError (Join-Path $repo 'expansion\oi\report.err')
try { $p.PriorityClass = 'BelowNormal' } catch {}
$p.WaitForExit(); Add-Content $log "report exited $($p.ExitCode) at $(Get-Date -Format s)"
