# This script gathers project information into a support_bundle.zip file.
# To use, copy the text and run it in a PowerShell terminal.

New-Item -Force -ItemType Directory bundle | Out-Null

# Create a file listing the directory structure.
tree /f | Out-File bundle\tree.txt -Encoding UTF8

# Copy key configuration and source files.
Get-Content config\defaults.yaml | Out-File bundle\defaults.yaml
Get-Content config\settings.py | Out-File bundle\settings.py
Get-Content strategies\registry.py | Out-File bundle\registry.py
if (Test-Path strategies\cpr_trend_catcher.py) { Get-Content strategies\cpr_trend_catcher.py | Out-File bundle\cpr_trend_catcher.py }
Get-Content data\feed.py | Out-File bundle\feed.py
if (Test-Path core\atm_resolver.py) { Get-Content core\atm_resolver.py | Out-File bundle\atm_resolver.py }
Get-Content execution\reconcile.py | Out-File bundle\reconcile.py
if (Test-Path execution\paper_sim.py) { Get-Content execution\paper_sim.py | Out-File bundle\paper_sim.py }
if (Test-Path core\exit_manager.py) { Get-Content core\exit_manager.py | Out-File bundle\exit_manager.py }
if (Test-Path core\dedupe.py) { Get-Content core\dedupe.py | Out-File bundle\dedupe.py }
Get-Content app_logging\decisions_single.py | Out-File bundle\logger.py

# Copy the last 200 lines of the decision log.
Get-Content logs\structured\decision_log.jsonl -Tail 200 | Out-File bundle\decisions_tail.jsonl

# If backtest trade data exists, copy the first 20 lines.
if (Test-Path analytics\backtest_trades.csv) {
  Get-Content analytics\backtest_trades.csv -TotalCount 20 | Out-File bundle\backtest_trades_head.csv
}

# Run pre-open and daily check scripts and save their output.
.\scripts\preopen.ps1 *> bundle\preopen_out.txt
.\scripts\daily_check.ps1 *> bundle\daily_check_out.txt

# Gather and save environment details.
$sys = @()
$sys += "python: $(python -V 2>&1)"
$sys += "pandas: $(pip show pandas | findstr Version)"
$sys += "numpy:  $(pip show numpy  | findstr Version)"
$sys += "pyarrow:$(pip show pyarrow| findstr Version)"
$sys += "ta:      $(pip show ta     | findstr Version)"
$sys += "timezone: $(Get-TimeZone).Id"
$sys | Out-File bundle\env.txt

# Compress all collected files into a single zip archive.
Compress-Archive -Force -Path bundle\* -DestinationPath support_bundle.zip
Write-Host "Created support_bundle.zip"
