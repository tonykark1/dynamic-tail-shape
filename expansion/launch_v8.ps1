# Expansion v8 launcher (PROTOCOL-v8.md): stage D on every existing GJR panel in sequence, then the report.
# Each panel runs expansion/run_v8.py (max 4 BelowNormal workers). Resumable: finished panel-years are skipped.
param([string[]]$Only = @())
$Only = @($Only | ForEach-Object { $_ -split ',' } | Where-Object { $_ })   # -File passes "kr,br,xa" as one string
$repo = Split-Path $PSScriptRoot -Parent
$py = (Get-Command python).Source
$rscript = 'C:\Program Files\R\R-4.6.1\bin\x64\Rscript.exe'
$log = Join-Path $repo 'expansion\v8\launch-v8.log'
New-Item -ItemType Directory -Force (Split-Path $log) | Out-Null
$panels = [ordered]@{ us = 'long-v1'; uk = 'intl-v1/uk'; de = 'intl-v1/de'; fr = 'intl-v1/fr'; ch = 'intl-v1/ch'; nl = 'intl-v1/nl'
  es = 'intl-v1/es'; it = 'intl-v1/it'; se = 'intl-v1/se'; jp = 'intl-v1/jp'; au = 'intl-v1/au'; hk = 'intl-v1/hk'; gr = 'intl-v1/gr'
  ca = 'v7-markets/ca'; in = 'v7-markets/in'; kr = 'v7-markets/kr'; br = 'v7-markets/br'; xa = 'cross-asset-v1' }
foreach ($k in $panels.Keys) {
  if ($Only.Count -and -not ($Only -contains $k)) { continue }
  $env:EXP_OUT = "expansion/$($panels[$k])"
  $p = Start-Process -FilePath $py -ArgumentList 'expansion\run_v8.py' -WorkingDirectory $repo -NoNewWindow -PassThru `
    -RedirectStandardOutput (Join-Path $repo "expansion\v8\run-$k.out") -RedirectStandardError (Join-Path $repo "expansion\v8\run-$k.err")
  try { $p.PriorityClass = 'BelowNormal' } catch {}
  Add-Content $log "$k run_v8 pid $($p.Id) started $(Get-Date -Format s)"
  $p.WaitForExit()
  Add-Content $log "$k run_v8 exited $($p.ExitCode) at $(Get-Date -Format s)"
}
$p = Start-Process -FilePath $rscript -ArgumentList '--vanilla', 'expansion/report_v8.R' -WorkingDirectory $repo -NoNewWindow -PassThru `
  -RedirectStandardOutput (Join-Path $repo 'expansion\v8\report.out') -RedirectStandardError (Join-Path $repo 'expansion\v8\report.err')
try { $p.PriorityClass = 'BelowNormal' } catch {}
$p.WaitForExit(); Add-Content $log "report exited $($p.ExitCode) at $(Get-Date -Format s)"
