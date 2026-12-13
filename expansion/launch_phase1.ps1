# Part 3 Phase 1 launcher (PROTOCOL-phase1.md). Waits for any other study launcher so the total stays at 4 workers.
$repo = Split-Path $PSScriptRoot -Parent
$py = (Get-Command python).Source
$out = Join-Path $repo 'expansion\phase1-v1'; New-Item -ItemType Directory -Force $out | Out-Null
$log = Join-Path $out 'launch-phase1.log'
while (Get-CimInstance Win32_Process -Filter "Name='powershell.exe'" | Where-Object { $_.CommandLine -like '*launch_pzc.ps1*' -or $_.CommandLine -like '*launch_v8.ps1*' -or $_.CommandLine -like '*launch_oracle.ps1*' }) { Start-Sleep 60 }
Add-Content $log "start $(Get-Date -Format s)"
$env:EXP_OUT = 'expansion/phase1-v1'
$p = Start-Process -FilePath $py -ArgumentList 'expansion\run_phase1.py' -WorkingDirectory $repo -NoNewWindow -PassThru `
  -RedirectStandardOutput (Join-Path $out 'run.out') -RedirectStandardError (Join-Path $out 'run.err')
try { $p.PriorityClass = 'BelowNormal' } catch {}
$p.WaitForExit(); Add-Content $log "run_phase1 exited $($p.ExitCode) at $(Get-Date -Format s)"
