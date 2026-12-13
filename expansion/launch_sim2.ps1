# Simulation v2 (PROTOCOL-sim2.md): 12 cells x 300 replications at BelowNormal, max 4 workers, then the report.
# Usage: powershell -NoProfile -File expansion\launch_sim2.ps1
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
Set-Location $repo
$env:EXP_OUT = 'expansion/sim2-v1'
$env:PATH = "C:\rtools45\usr\bin;C:\rtools45\x86_64-w64-mingw32.static.posix\bin;$env:PATH"
# Inherit configured R libraries.
$logs = Join-Path $repo 'expansion\sim2-v1\logs'; New-Item -ItemType Directory -Force $logs | Out-Null
$p = Start-Process -FilePath python -ArgumentList 'expansion\run_sim2.py' -WorkingDirectory $repo -WindowStyle Hidden -PassThru `
    -RedirectStandardOutput (Join-Path $logs 'driver.out') -RedirectStandardError (Join-Path $logs 'driver.err')
$p.PriorityClass = 'BelowNormal'
Write-Output ("run_sim2 pid {0} started {1}" -f $p.Id, (Get-Date -Format s))
