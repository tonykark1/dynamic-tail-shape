# Part 3 oracle pilot launcher (PROTOCOL-oracle-pilot.md). Waits for any PZC or v8 launcher so the total stays at 4 workers.
$repo = Split-Path $PSScriptRoot -Parent
$py = (Get-Command python).Source
$out = Join-Path $repo 'expansion\oracle-pilot-v1'; New-Item -ItemType Directory -Force $out | Out-Null
$log = Join-Path $out 'launch-oracle.log'
while (Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*launch_pzc.ps1*' -or $_.CommandLine -like '*launch_v8.ps1*' }) { Start-Sleep 60 }
Add-Content $log "start $(Get-Date -Format s)"
$env:EXP_OUT = 'expansion/oracle-pilot-v1'
$p = Start-Process -FilePath $py -ArgumentList 'expansion\run_oracle.py' -WorkingDirectory $repo -NoNewWindow -PassThru `
  -RedirectStandardOutput (Join-Path $out 'run.out') -RedirectStandardError (Join-Path $out 'run.err')
try { $p.PriorityClass = 'BelowNormal' } catch {}
$p.WaitForExit(); Add-Content $log "run_oracle exited $($p.ExitCode) at $(Get-Date -Format s)"
