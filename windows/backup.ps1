# windows\backup.ps1 - apps list, mouse/keyboard, Explorer/taskbar, theme,
# power plan, wallpaper and your own fonts.
# Normally run through backup.cmd in the repo root.

$ErrorActionPreference = "Stop"
$Here = $PSScriptRoot

function Get-Dir($Name) {
    $p = Join-Path $Here $Name
    New-Item -ItemType Directory -Force -Path $p | Out-Null
    return $p
}
$GuidPattern = '[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}'

# ---------------- Installed apps (winget) ----------------
$apps = Get-Dir "apps"
$wingetJson = Join-Path $apps "winget.json"
$ErrorActionPreference = "Continue"   # winget writes warnings that would otherwise stop the script
$out = winget export -o $wingetJson --accept-source-agreements 2>&1 | Out-String
$ErrorActionPreference = "Stop"
if (-not (Test-Path -LiteralPath $wingetJson)) { throw "winget export failed:`n$out" }
# Programs winget can't reinstall get listed so you know to grab them by hand
$missing = $out -split "`r?`n" | Where-Object { $_ -match 'not available' } |
           ForEach-Object { ($_ -split ':', 2)[-1].Trim() } | Sort-Object -Unique
Set-Content -LiteralPath (Join-Path $apps "not-in-winget.txt") -Value $missing -Encoding UTF8
Write-Host "apps     winget.json ($((Get-Content $wingetJson -Raw | ConvertFrom-Json).Sources.Packages.Count) apps), not-in-winget.txt ($($missing.Count))"

# ---------------- Registry settings ----------------
$reg = Get-Dir "registry"
$keys = [ordered]@{
    "mouse"       = "HKCU\Control Panel\Mouse"                                        # pointer speed, enhance pointer precision
    "keyboard"    = "HKCU\Control Panel\Keyboard"                                     # key repeat delay/speed
    "sticky-keys" = "HKCU\Control Panel\Accessibility\StickyKeys"                     # the Shift x5 popup
    "filter-keys" = "HKCU\Control Panel\Accessibility\Keyboard Response"
    "toggle-keys" = "HKCU\Control Panel\Accessibility\ToggleKeys"
    "explorer"    = "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"  # file extensions, hidden files, taskbar
    "theme"       = "HKCU\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" # dark mode, transparency
}
foreach ($name in $keys.Keys) {
    reg export $keys[$name] (Join-Path $reg "$name.reg") /y | Out-Null
    if ($LASTEXITCODE -ne 0) { Write-Warning "could not export $($keys[$name])" } else { Write-Host "registry $name.reg" }
}

# ---------------- Power plan ----------------
$power = Get-Dir "power"
$guid = [regex]::Match((powercfg /getactivescheme | Out-String), $GuidPattern).Value
$pow = Join-Path $power "power-plan.pow"
if (Test-Path -LiteralPath $pow) { Remove-Item -LiteralPath $pow }
powercfg /export $pow $guid | Out-Null
Write-Host "power    power-plan.pow ($((powercfg /getactivescheme | Out-String).Trim() -replace '.*\((.*)\).*','$1'))"

# ---------------- Wallpaper ----------------
$wall = Get-Dir "wallpaper"
Get-ChildItem -LiteralPath $wall -Filter "wallpaper.*" | Remove-Item
$current = (Get-ItemProperty "HKCU:\Control Panel\Desktop").WallPaper
if ($current -and (Test-Path -LiteralPath $current)) {
    $ext = [IO.Path]::GetExtension($current)
    Copy-Item -LiteralPath $current -Destination (Join-Path $wall "wallpaper$ext")
} else {
    # Windows' own copy of the current wallpaper
    Copy-Item -LiteralPath "$env:APPDATA\Microsoft\Windows\Themes\TranscodedWallpaper" -Destination (Join-Path $wall "wallpaper.jpg")
}
Write-Host "wallpaper"

# ---------------- Fonts you installed yourself ----------------
# (fonts installed "for me" - the normal double-click install)
$fonts = Get-Dir "fonts"
$userFonts = "$env:LOCALAPPDATA\Microsoft\Windows\Fonts"
if (Test-Path -LiteralPath $userFonts) {
    robocopy "$userFonts" "$fonts" *.ttf *.otf *.ttc /MIR /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed copying fonts" }
}
Write-Host "fonts    $((Get-ChildItem -LiteralPath $fonts -File).Count) fonts"
