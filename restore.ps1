# restore.ps1 - runs every part's restore. Windows goes first so winget can
# reinstall your apps (osu!, Discord, ...) before their settings are restored.
# Double-click restore.cmd (it asks for administrator rights).

$Parts = "windows", "tablet", "osu", "wow"
$failed = @()

foreach ($p in $Parts) {
    $script = Join-Path $PSScriptRoot "$p\restore.ps1"
    if (-not (Test-Path -LiteralPath $script)) { continue }
    Write-Host ""
    Write-Host "=== $p ===" -ForegroundColor Cyan
    try { & $script } catch { Write-Host "ERROR: $_" -ForegroundColor Red; $failed += $p }
}

Write-Host ""
if ($failed) { Write-Host "Finished with errors in: $($failed -join ', ')" -ForegroundColor Red }
else { Write-Host "Done." -ForegroundColor Green }
Write-Host "GPU settings are manual - see gpu\README.md"
