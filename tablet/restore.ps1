# tablet\restore.ps1 - puts the OpenTabletDriver settings back.
# On a new PC: download OpenTabletDriver (Windows zip) from
# https://github.com/OpenTabletDriver/OpenTabletDriver/releases
# and unzip it into Documents\drivers first.
# Normally run through restore.cmd in the repo root.

param([string]$Otd = "$env:USERPROFILE\Documents\drivers")

$ErrorActionPreference = "Stop"
$Src = Join-Path $PSScriptRoot "userdata"

if (-not (Test-Path -LiteralPath $Src)) { Write-Warning "No tablet backup in the repo, skipping."; return }
if (-not (Test-Path -LiteralPath (Join-Path $Otd "OpenTabletDriver.UX.Wpf.exe"))) {
    Write-Warning "OpenTabletDriver isn't in $Otd. Unzip it there first, then run restore again. Skipping tablet."
    return
}
if (Get-Process -Name "OpenTabletDriver.Daemon", "OpenTabletDriver.UX.Wpf" -ErrorAction SilentlyContinue) {
    Write-Warning "Close OpenTabletDriver (also from the tray) and run restore again. Skipping tablet."
    return
}

# A "userdata" folder next to the exe is what makes OpenTabletDriver portable,
# so it will use these settings instead of AppData.
robocopy "$Src" (Join-Path $Otd "userdata") /E /NFL /NDL /NJH /NJS /NP | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy failed copying tablet settings" }
Write-Host "tablet   settings, presets and plugins -> $Otd\userdata"
Write-Host "         If your new monitor has a different resolution, load the matching preset (main4k / mainfhd)."
