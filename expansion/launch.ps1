# Launch the expansion v2 driver at BelowNormal priority and wait for it to finish.
# Usage: powershell -NoProfile -File expansion\launch.ps1 [-WaitForPid <stage-0 pid>]
param([int]$WaitForPid = 0)
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$logs = Join-Path $repo 'expansion\long-v1\logs'
New-Item -ItemType Directory -Force $logs | Out-Null
if ($WaitForPid -gt 0 -and (Get-Process -Id $WaitForPid -ErrorAction SilentlyContinue)) {
    Write-Output "waiting for stage-0 process $WaitForPid"
    Wait-Process -Id $WaitForPid
}
$p = Start-Process -FilePath python -ArgumentList 'expansion\run_long.py' -WorkingDirectory $repo `
    -RedirectStandardOutput (Join-Path $logs 'driver.out') -RedirectStandardError (Join-Path $logs 'driver.err') `
    -WindowStyle Hidden -PassThru
$p.PriorityClass = 'BelowNormal'
Set-Content -Path (Join-Path $logs 'driver.pid') -Value $p.Id
Write-Output ("driver pid {0} priority {1} started {2}" -f $p.Id, (Get-Process -Id $p.Id).PriorityClass, (Get-Date -Format s))
$p.WaitForExit()
Write-Output ("driver exited {0} at {1}" -f $p.ExitCode, (Get-Date -Format s))
