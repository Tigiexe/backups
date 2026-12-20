# backup.ps1 - runs every part's backup (osu, windows, tablet, wow).
# Double-click backup.cmd, then commit and push.

$Parts = "osu", "windows", "tablet", "wow"
$failed = @()

foreach ($p in $Parts) {
    $script = Join-Path $PSScriptRoot "$p\backup.ps1"
    if (-not (Test-Path -LiteralPath $script)) { continue }
    Write-Host ""
    Write-Host "=== $p ===" -ForegroundColor Cyan
    try { & $script } catch { Write-Host "ERROR: $_" -ForegroundColor Red; $failed += $p }
}

Write-Host ""
if ($failed) { Write-Host "Finished with errors in: $($failed -join ', ')" -ForegroundColor Red }
else { Write-Host "Done. Now commit and push:  git add -A ; git commit -m update ; git push" -ForegroundColor Green }
Write-Host "GPU settings are manual - see gpu\README.md"
