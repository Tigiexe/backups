# tablet\backup.ps1 - OpenTabletDriver (portable) settings, presets and plugins.
# Normally run through backup.cmd in the repo root.

param([string]$Otd = "$env:USERPROFILE\Documents\drivers")

$ErrorActionPreference = "Stop"
$Here = $PSScriptRoot
$UserData = Join-Path $Otd "userdata"

if (-not (Test-Path -LiteralPath $UserData)) {
    Write-Warning "OpenTabletDriver userdata not found in $Otd, skipping."
    return
}

function Mirror($Src, $Dst) {
    robocopy "$Src" "$Dst" /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed for $Src (code $LASTEXITCODE)" }
}

$Dst = Join-Path $Here "userdata"
New-Item -ItemType Directory -Force -Path $Dst | Out-Null

Copy-Item -LiteralPath (Join-Path $UserData "settings.json") -Destination $Dst -Force
Write-Host "tablet   settings.json (current area, filters, bindings)"

foreach ($d in "Presets", "Plugins") {
    $src = Join-Path $UserData $d
    if (Test-Path -LiteralPath $src) {
        Mirror $src (Join-Path $Dst $d)
        Write-Host "tablet   $d ($((Get-ChildItem -LiteralPath $src).Count))"
    }
}
# Not copied: Backup (old driver versions), Cache, Logs, Recording
