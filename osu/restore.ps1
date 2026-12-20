# osu\restore.ps1 - puts the osu! settings from this repo onto a (new) PC.
# Install osu! stable and lazer and start each once first, then close them.
# Normally run through restore.cmd in the repo root.
# Different install folders? e.g.  .\osu\restore.ps1 -OsuStable "D:\osu!" -OsuLazer "$env:APPDATA\osu"

param(
    [string]$OsuStable = "G:\osu!",
    [string]$OsuLazer  = "G:\osu-lazer"
)

$ErrorActionPreference = "Stop"
$Repo = $PSScriptRoot

if (Get-Process -Name "osu!", "osu!lazer", "osu" -ErrorAction SilentlyContinue) {
    throw "Close osu! (stable and lazer) before restoring, or it will overwrite the files."
}

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
function Backup-Existing($Path) {
    # keeps a copy of whatever was there before, just in case
    if (Test-Path -LiteralPath $Path) { Copy-Item -LiteralPath $Path -Destination "$Path.before-restore-$stamp" -Force }
}

# ================= osu! stable =================
$StableSrc = Join-Path $Repo "stable"
if ((Test-Path -LiteralPath $StableSrc) -and (Test-Path -LiteralPath $OsuStable)) {
    $cfgDst = Join-Path $OsuStable "osu!.$env:USERNAME.cfg"
    Backup-Existing $cfgDst
    Copy-Item -LiteralPath (Join-Path $StableSrc "osu!.user.cfg") -Destination $cfgDst -Force
    Write-Host "stable config -> osu!.$env:USERNAME.cfg"

    foreach ($f in "collection.db", "scores.db") {
        $dst = Join-Path $OsuStable $f
        Backup-Existing $dst
        Copy-Item -LiteralPath (Join-Path $StableSrc $f) -Destination $dst -Force
        Write-Host "stable $f"
    }

    # /E = add/overwrite skins, never delete other skins already there
    $SkinDst = Join-Path $OsuStable "Skins"
    robocopy (Join-Path $StableSrc "skins") "$SkinDst" /E /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed copying skins" }
    Write-Host "stable skins"
} else {
    Write-Warning "Skipped stable: $OsuStable not found."
}

# ================= osu! lazer =================
$LazerSrc = Join-Path $Repo "lazer"
if ((Test-Path -LiteralPath $LazerSrc) -and (Test-Path -LiteralPath $OsuLazer)) {
    foreach ($f in "framework.ini", "game.ini", "input.json", "tournament.ini") {
        $src = Join-Path $LazerSrc $f
        if (Test-Path -LiteralPath $src) {
            $dst = Join-Path $OsuLazer $f
            Backup-Existing $dst
            Copy-Item -LiteralPath $src -Destination $dst -Force
            Write-Host "lazer $f"
        }
    }
    # Point lazer at this data folder (only if storage.ini was backed up)
    $storSrc = Join-Path $LazerSrc "storage.ini"
    if (Test-Path -LiteralPath $storSrc) {
        $storDir = Join-Path $env:APPDATA "osu"
        New-Item -ItemType Directory -Force -Path $storDir | Out-Null
        Backup-Existing (Join-Path $storDir "storage.ini")
        Copy-Item -LiteralPath $storSrc -Destination $storDir -Force
        Write-Host "lazer storage.ini -> $storDir"
    }

    $tour = Join-Path $LazerSrc "tournaments"
    if (Test-Path -LiteralPath $tour) {
        robocopy "$tour" (Join-Path $OsuLazer "tournaments") /E /NFL /NDL /NJH /NJS /NP | Out-Null
        if ($LASTEXITCODE -ge 8) { throw "robocopy failed copying tournaments" }
        Write-Host "lazer tournaments/"
    }
} else {
    Write-Warning "Skipped lazer: $OsuLazer not found."
}

Write-Host "Log in again in both osu! clients (passwords are not stored in the repo)."
