# Expansion v4 (cross-asset): download, volatility, screen, scoring, joint and pooled joint stages, report.
# All processes run at BelowNormal with at most 4 workers. Usage: powershell -NoProfile -File expansion\launch_v4.ps1
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
Set-Location $repo
$env:EXP_OUT = 'expansion/cross-asset-v1'
$env:EXP_UNIVERSE = 'expansion/universe-cross-asset.csv'
$env:EXP_INSTRUMENTS = 'EQUITY,ETF,CRYPTOCURRENCY'
$env:EXP_YEAR_MIN = '2001'
$env:EXP_SCREEN = '1'
$env:EXP_NO_REPORT = '1'
$env:PATH = "C:\rtools45\usr\bin;C:\rtools45\x86_64-w64-mingw32.static.posix\bin;$env:PATH"
# Inherit configured R libraries.
$logs = Join-Path $repo 'expansion\cross-asset-v1\logs'; New-Item -ItemType Directory -Force $logs | Out-Null
foreach ($step in @(@('expansion\run_long.py'), @('expansion\run_v3.py', 'J', 'Q', 'R'))) {
    $tag = [IO.Path]::GetFileNameWithoutExtension($step[0])
    $p = Start-Process -FilePath python -ArgumentList $step -WorkingDirectory $repo -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput (Join-Path $logs "driver-$tag.out") -RedirectStandardError (Join-Path $logs "driver-$tag.err")
    $p.PriorityClass = 'BelowNormal'
    Write-Output ("{0} pid {1} started {2}" -f $tag, $p.Id, (Get-Date -Format s))
    $p.WaitForExit()
    Write-Output ("{0} exited {1} at {2}" -f $tag, $p.ExitCode, (Get-Date -Format s))
}
$p = Start-Process -FilePath "C:\Program Files\R\R-4.6.1\bin\x64\Rscript.exe" -ArgumentList '--vanilla', 'expansion/report_v4.R' `
    -WorkingDirectory $repo -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $logs 'report-v4.out') -RedirectStandardError (Join-Path $logs 'report-v4.err')
$p.PriorityClass = 'BelowNormal'; $p.WaitForExit()
Write-Output ("report_v4 exited {0} at {1}" -f $p.ExitCode, (Get-Date -Format s))
