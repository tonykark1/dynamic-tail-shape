# Expansion v5 (PROTOCOL-v5.md): international single stocks, one panel per market, then the combined report.
# All processes run at BelowNormal with at most 4 workers. No new market starts after 12 hours.
# Usage: powershell -NoProfile -File expansion\launch_v5.ps1 [-Only uk,de] [-WaitPid <pid>]
param([string[]]$Only = @(), [int]$WaitPid = 0, [string]$Universe = 'expansion\universe-international.csv', [double]$CutoffHours = 12, [switch]$NoReport, [string]$OutDir = 'intl-v1', [switch]$WithV7)
$ErrorActionPreference = 'Stop'
$Only = @($Only | ForEach-Object { $_ -split ',' } | Where-Object { $_ })   # -File passes "se,jp" as one string
if ($WaitPid) { $w = Get-Process -Id $WaitPid -ErrorAction SilentlyContinue; if ($w) { $w.WaitForExit() } }
$repo = Split-Path -Parent $PSScriptRoot
Set-Location $repo
$env:PATH = "C:\rtools45\usr\bin;C:\rtools45\x86_64-w64-mingw32.static.posix\bin;$env:PATH"
# Inherit configured R libraries.
$env:EXP_INSTRUMENTS = 'EQUITY'; $env:EXP_YEAR_MIN = '2001'; $env:EXP_SCREEN = '1'; $env:EXP_NO_REPORT = '1'
$env:EXP_STALE = '0.10'; $env:EXP_KEEP_DOTS = '1'
$markets = @(
  @('uk', 'HSBA.L', 'Europe/London', 'GBp,GBP'), @('de', 'SIE.DE', 'Europe/Berlin', 'EUR'), @('fr', 'TTE.PA', 'Europe/Paris', 'EUR'),
  @('ch', 'NESN.SW', 'Europe/Zurich', 'CHF'), @('nl', 'ASML.AS', 'Europe/Amsterdam', 'EUR'), @('es', 'SAN.MC', 'Europe/Madrid', 'EUR'),
  @('it', 'ENI.MI', 'Europe/Rome', 'EUR'), @('se', 'VOLV-B.ST', 'Europe/Stockholm', 'SEK'), @('jp', '7203.T', 'Asia/Tokyo', 'JPY'),
  @('au', 'BHP.AX', 'Australia/Sydney', 'AUD'), @('hk', '0005.HK', 'Asia/Hong_Kong', 'HKD'),
  @('gr', 'ETE.AT', 'Europe/Athens', 'EUR'),   # gr: v6 Part B (PROTOCOL-v6.md)
  @('ca', 'RY.TO', 'America/Toronto', 'CAD'), @('in', 'RELIANCE.NS', 'Asia/Kolkata', 'INR'), @('kr', '005930.KS', 'Asia/Seoul', 'KRW'),
  @('br', 'PETR4.SA', 'America/Sao_Paulo', 'BRL'))   # ca, in, kr, br: v7 Part 2 (PROTOCOL-v7.md), -OutDir v7-markets -WithV7 -Universe expansion\universe-v7.csv
$root = Join-Path $repo "expansion\$OutDir"; New-Item -ItemType Directory -Force $root | Out-Null   # param is $OutDir, not $Root: PowerShell names are case-insensitive
$log = Join-Path $root 'launch-v5.log'
$cutoff = (Get-Date).AddHours($CutoffHours)
"v5 launched $(Get-Date -Format s); no new market after $($cutoff.ToString('s'))" | Add-Content $log
$tickers = Import-Csv $Universe   # not $universe: PowerShell names are case-insensitive and would overwrite the [string] parameter
if ($Only.Count) { $sel = New-Object System.Collections.ArrayList; foreach ($x in $markets) { if ($Only -contains $x[0]) { [void]$sel.Add($x) } }; $markets = $sel }
foreach ($m in $markets) {
  if ((Get-Date) -gt $cutoff) { "$($m[0]) not run (cutoff)" | Add-Content $log; continue }
  $out = Join-Path $root $m[0]; New-Item -ItemType Directory -Force (Join-Path $out 'logs') | Out-Null
  $u = Join-Path $out 'universe.csv'
  $tickers | Where-Object { $_.market -eq $m[0] } | Select-Object ticker | Export-Csv $u -NoTypeInformation -Encoding ascii
  $env:EXP_OUT = "expansion/$OutDir/$($m[0])"; $env:EXP_UNIVERSE = $u; $env:EXP_REF = $m[1]; $env:EXP_TZ = $m[2]; $env:EXP_CURRENCY = $m[3]
  $steps = @(@('expansion\run_long.py'), @('expansion\run_v3.py', 'J', 'Q')); if ($WithV7) { $steps += ,@('expansion\run_v7.py') }
  foreach ($step in $steps) {
    $tag = [IO.Path]::GetFileNameWithoutExtension($step[0])
    $p = Start-Process -FilePath python -ArgumentList $step -WorkingDirectory $repo -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput (Join-Path $out "logs\driver-$tag.out") -RedirectStandardError (Join-Path $out "logs\driver-$tag.err")
    $p.PriorityClass = 'BelowNormal'
    "$($m[0]) $tag pid $($p.Id) started $(Get-Date -Format s)" | Add-Content $log
    $p.WaitForExit()
    "$($m[0]) $tag exited $($p.ExitCode) at $(Get-Date -Format s)" | Add-Content $log
  }
}
if ($NoReport) { "report skipped (-NoReport) $(Get-Date -Format s)" | Add-Content $log; exit 0 }   # deviation 3: keep the seven-market v5 record
$p = Start-Process -FilePath "C:\Program Files\R\R-4.6.1\bin\x64\Rscript.exe" -ArgumentList '--vanilla', 'expansion/report_v5.R' `
    -WorkingDirectory $repo -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $root 'report-v5.out') -RedirectStandardError (Join-Path $root 'report-v5.err')
$p.PriorityClass = 'BelowNormal'; $p.WaitForExit()
"report_v5 exited $($p.ExitCode) at $(Get-Date -Format s)" | Add-Content $log
