# wow\restore.ps1 - puts the World of Warcraft (_forever_) settings and addons back.
# Install the game first. Normally run through restore.cmd in the repo root.
# Different install folder? e.g.  .\wow\restore.ps1 -Wow "D:\World of Warcraft\_forever_"

param([string]$Wow = "G:\World of Warcraft\_forever_")

$ErrorActionPreference = "Stop"
$Src = Join-Path $PSScriptRoot "forever"

if (-not (Test-Path -LiteralPath $Src)) { Write-Warning "No WoW backup in the repo, skipping."; return }
if (-not (Test-Path -LiteralPath $Wow)) { Write-Warning "Skipped WoW: $Wow not found. Install it first, then run restore again."; return }
if (Get-Process -Name "Wow" -ErrorAction SilentlyContinue) {
    throw "Close WoW before restoring, or it will overwrite the files."
}

# Keep a copy of the settings that were there before, just in case
$wtf = Join-Path $Wow "WTF"
if (Test-Path -LiteralPath $wtf) {
    $stamp = Get-Date -Format "yyyyMMdd-HHmmss"
    robocopy "$wtf" "$wtf.before-restore-$stamp" /E /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed saving the old WTF folder" }
}

# /E = add/overwrite, never delete other files already there
foreach ($d in "WTF", "Interface\AddOns") {
    robocopy (Join-Path $Src $d) (Join-Path $Wow $d) /E /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed copying $d" }
    Write-Host "wow $d"
}
Write-Host "Type your Battle.net email again at login (it is not stored in the repo)."
