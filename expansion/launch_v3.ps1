# Launch the expansion v3 driver at BelowNormal priority and wait. Usage:
#   powershell -NoProfile -File expansion\launch_v3.ps1 -Stages J        (or "L P M", etc.)
param([string]$Stages = 'J L P M', [int]$WaitForPid = 0)
$ErrorActionPreference = 'Stop'
if ($WaitForPid -gt 0 -and (Get-Process -Id $WaitForPid -ErrorAction SilentlyContinue)) {
    Write-Output "waiting for process $WaitForPid"; Wait-Process -Id $WaitForPid
}
$repo = Split-Path -Parent $PSScriptRoot
$logs = Join-Path $repo 'expansion\long-v1\logs'
New-Item -ItemType Directory -Force $logs | Out-Null
$env:PATH = "C:\rtools45\usr\bin;C:\rtools45\x86_64-w64-mingw32.static.posix\bin;$env:PATH"
# Inherit configured R libraries.
$tag = ($Stages -replace '\s', '')
$p = Start-Process -FilePath python -ArgumentList (@('expansion\run_v3.py') + ($Stages -split '\s+')) -WorkingDirectory $repo `
    -RedirectStandardOutput (Join-Path $logs "driver-v3-$tag.out") -RedirectStandardError (Join-Path $logs "driver-v3-$tag.err") `
    -WindowStyle Hidden -PassThru
$p.PriorityClass = 'BelowNormal'
Set-Content -Path (Join-Path $logs "driver-v3-$tag.pid") -Value $p.Id
Write-Output ("v3 driver ({0}) pid {1} priority {2} started {3}" -f $Stages, $p.Id, (Get-Process -Id $p.Id).PriorityClass, (Get-Date -Format s))
$p.WaitForExit()
Write-Output ("v3 driver exited {0} at {1}" -f $p.ExitCode, (Get-Date -Format s))
