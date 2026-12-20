# osu\backup.ps1 - copies osu! stable + lazer settings into osu\stable and osu\lazer.
# Normally run through backup.cmd in the repo root.

param(
    [string]$OsuStable = "G:\osu!",
    [string]$OsuLazer  = "G:\osu-lazer"
)

# ---------------------------------------------------------------
# Skins to back up (osu! stable). Wildcards allowed.
# To add another skin, put its exact folder name from G:\osu!\Skins here.
$SkinPatterns = @(
    "*DSCE Tigi*"
    # "Vaxei 2019-07-24"
)

# Copy the tournament videos too? (they are big, but identical
# videos across tournaments are only stored once by git)
$IncludeTournamentVideos = $true
# ---------------------------------------------------------------

$ErrorActionPreference = "Stop"
$Repo = $PSScriptRoot

function Write-Utf8NoBom($Path, $Lines) {
    [System.IO.File]::WriteAllLines($Path, $Lines, (New-Object System.Text.UTF8Encoding($false)))
}

function Mirror($Src, $Dst, [string[]]$Extra = @()) {
    # /MIR = make Dst exactly like Src (also removes files you deleted)
    robocopy "$Src" "$Dst" /MIR /NFL /NDL /NJH /NJS /NP @Extra | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed for $Src (code $LASTEXITCODE)" }
}

if (Get-Process -Name "osu!", "osu!lazer", "osu" -ErrorAction SilentlyContinue) {
    Write-Warning "osu! is running. Close it first so the files are fully saved."
    Read-Host "Press Enter to continue anyway, or Ctrl+C to stop"
}

# ================= osu! stable =================
$StableDst = Join-Path $Repo "stable"
New-Item -ItemType Directory -Force -Path $StableDst | Out-Null

# Config: osu! names it osu!.<Windows username>.cfg
$cfg = Join-Path $OsuStable "osu!.$env:USERNAME.cfg"
if (-not (Test-Path -LiteralPath $cfg)) {
    # fall back to the most recently used user cfg
    $cfg = Get-ChildItem -LiteralPath $OsuStable -Filter "osu!.*.cfg" |
           Where-Object Name -ne "osu!.cfg" |
           Sort-Object LastWriteTime -Descending | Select-Object -First 1 -ExpandProperty FullName
}
# Remove the saved password before it goes anywhere near GitHub
$lines = Get-Content -LiteralPath $cfg | Where-Object { $_ -notmatch '^\s*Password\s*=' }
Write-Utf8NoBom (Join-Path $StableDst "osu!.user.cfg") $lines
Write-Host "stable config  <- $(Split-Path $cfg -Leaf) (password removed)"

foreach ($f in "collection.db", "scores.db") {
    Copy-Item -LiteralPath (Join-Path $OsuStable $f) -Destination $StableDst -Force
    Write-Host "stable $f"
}

# Skins
$SkinSrc = Join-Path $OsuStable "Skins"
$SkinDst = Join-Path $StableDst "skins"
New-Item -ItemType Directory -Force -Path $SkinDst | Out-Null

$selected = Get-ChildItem -LiteralPath $SkinSrc -Directory |
            Where-Object { $n = $_.Name; $SkinPatterns | Where-Object { $n -like $_ } }

foreach ($s in $selected) {
    Mirror $s.FullName (Join-Path $SkinDst $s.Name)
    Write-Host "skin  $($s.Name)"
}
# Remove skins from the repo that are no longer in the list
Get-ChildItem -LiteralPath $SkinDst -Directory |
    Where-Object { $selected.Name -notcontains $_.Name } |
    ForEach-Object { Remove-Item -LiteralPath $_.FullName -Recurse -Force; Write-Host "removed skin $($_.Name)" }

# ================= osu! lazer =================
$LazerDst = Join-Path $Repo "lazer"
New-Item -ItemType Directory -Force -Path $LazerDst | Out-Null

foreach ($f in "framework.ini", "input.json", "tournament.ini") {
    $p = Join-Path $OsuLazer $f
    if (Test-Path -LiteralPath $p) { Copy-Item -LiteralPath $p -Destination $LazerDst -Force; Write-Host "lazer $f" }
}

# game.ini can hold your login token ("stay signed in") - strip it
$gameIni = Join-Path $OsuLazer "game.ini"
if (Test-Path -LiteralPath $gameIni) {
    $lines = Get-Content -LiteralPath $gameIni | Where-Object { $_ -notmatch '^\s*(Token|Password)\s*=' }
    Write-Utf8NoBom (Join-Path $LazerDst "game.ini") $lines
    Write-Host "lazer game.ini (login token removed)"
}

# storage.ini tells lazer that its data lives in G:\osu-lazer instead of AppData
$storageIni = Join-Path $env:APPDATA "osu\storage.ini"
if (Test-Path -LiteralPath $storageIni) { Copy-Item -LiteralPath $storageIni -Destination $LazerDst -Force; Write-Host "lazer storage.ini" }

# Tournament client: brackets, flags, mod icons, videos
$TourSrc = Join-Path $OsuLazer "tournaments"
if (Test-Path -LiteralPath $TourSrc) {
    $extra = @()
    if (-not $IncludeTournamentVideos) { $extra = @("/XF", "*.mp4", "*.webm") }
    Mirror $TourSrc (Join-Path $LazerDst "tournaments") $extra
    Write-Host "lazer tournaments/"
}
