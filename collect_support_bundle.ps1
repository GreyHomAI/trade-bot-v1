$ErrorActionPreference = "Stop"
if (Test-Path bundle) { Remove-Item -Recurse -Force bundle }
New-Item -Force -ItemType Directory bundle | Out-Null

# Git snapshot
if (Get-Command git -ErrorAction SilentlyContinue) {
  git rev-parse --short HEAD | Out-File bundle\git.txt -Encoding UTF8
  git status -uno          | Out-File bundle\git.txt -Append
  git log -n 5 --oneline   | Out-File bundle\git.txt -Append
} else { "git not found" | Out-File bundle\git.txt -Encoding UTF8 }

# Tree snapshot (fallback if 'tree' missing)
if (Get-Command tree -ErrorAction SilentlyContinue) {
  tree /f | Out-File bundle\tree.txt -Encoding UTF8
} else {
  Get-ChildItem -Recurse | Select-Object FullName,Length,LastWriteTime | Out-File bundle\tree.txt -Encoding UTF8
}

# Key files
$files = @(
  "config\defaults.yaml","config\settings.py",
  "strategies\registry.py","strategies\base.py","strategies\cpr_trend_catcher.py",
  "data\feed.py","core\atm_resolver.py",
  "execution\reconcile.py","execution\paper_sim.py",
  "core\exit_manager.py","core\dedupe.py",
  "app_logging\decisions_single.py"
)
foreach ($f in $files) {
  if (Test-Path $f) { Get-Content $f | Out-File ("bundle\" + (Split-Path $f -Leaf)) -Encoding UTF8 }
  else { ("MISSING: " + $f) | Out-File bundle\missing.txt -Encoding UTF8 -Append }
}

# .env redacted
if (Test-Path ".env") {
  (Get-Content ".env") | ForEach-Object {
    $_ -replace '(?i)(password|secret|token|key)\s*=\s*.*','$1=REDACTED'
  } | Out-File bundle\.env.redacted -Encoding UTF8
} else { "MISSING: .env" | Out-File bundle\.env.redacted -Encoding UTF8 }

# Logs and analytics
if (Test-Path logs\decisions.jsonl) { Get-Content logs\decisions.jsonl -Tail 200 | Out-File bundle\decisions_tail.jsonl -Encoding UTF8 }
else { "logs\decisions.jsonl missing" | Out-File bundle\decisions_tail.jsonl -Encoding UTF8 }
if (Test-Path analytics\backtest_trades.csv) { Get-Content analytics\backtest_trades.csv -TotalCount 20 | Out-File bundle\backtest_trades_head.csv -Encoding UTF8 }
else { "analytics\backtest_trades.csv missing" | Out-File bundle\backtest_trades_head.csv -Encoding UTF8 }

# Scripts output
if (Test-Path .\scripts\preopen.ps1) { .\scripts\preopen.ps1 *> bundle\preopen_out.txt } else { "preopen.ps1 missing"  | Out-File bundle\preopen_out.txt -Encoding UTF8 }
if (Test-Path .\scripts\daily_check.ps1) { .\scripts\daily_check.ps1 *> bundle\daily_check_out.txt } else { "daily_check.ps1 missing" | Out-File bundle\daily_check_out.txt -Encoding UTF8 }

# Env + system
$sys = @()
$sys += "python: $(python -V 2>&1)"
$sys += "pandas: $(pip show pandas | findstr /I Version)"
$sys += "numpy:  $(pip show numpy  | findstr /I Version)"
$sys += "pyarrow:$(pip show pyarrow| findstr /I Version)"
$sys += "ta:      $(pip show ta     | findstr /I Version)"
$sys += "timezone: $(Get-TimeZone).Id"
$sys | Out-File bundle\env.txt -Encoding UTF8
Get-CimInstance Win32_Processor | Select-Object Name,NumberOfCores,NumberOfLogicalProcessors | Format-List | Out-File bundle\cpu.txt -Encoding UTF8
if (Get-Command w32tm -ErrorAction SilentlyContinue) { w32tm /query /status *> bundle\ntp_status.txt } else { "w32tm not found" | Out-File bundle\ntp_status.txt -Encoding UTF8 }

# Zip
if (Test-Path support_bundle.zip) { Remove-Item -Force support_bundle.zip }
Compress-Archive -Force -Path bundle\* -DestinationPath support_bundle.zip
Write-Host "Created support_bundle.zip"
