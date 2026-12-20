# windows\restore.ps1 - puts the Windows settings back.
# Normally run through restore.cmd in the repo root (which runs as administrator).

# Each step checks its own result, so one failure doesn't stop the rest
$ErrorActionPreference = "Continue"
$Here = $PSScriptRoot
$GuidPattern = '[0-9a-fA-F]{8}-([0-9a-fA-F]{4}-){3}[0-9a-fA-F]{12}'

# ---------------- Registry settings ----------------
Get-ChildItem -LiteralPath (Join-Path $Here "registry") -Filter *.reg -ErrorAction SilentlyContinue | ForEach-Object {
    reg import $_.FullName
    if ($LASTEXITCODE -ne 0) { Write-Warning "could not import $($_.Name)" } else { Write-Host "registry $($_.Name)" }
}

# ---------------- Power plan ----------------
$pow = Join-Path $Here "power\power-plan.pow"
if (Test-Path -LiteralPath $pow) {
    $guid = [regex]::Match((powercfg /import $pow | Out-String), $GuidPattern).Value
    if ($guid) { powercfg /setactive $guid; Write-Host "power    plan imported and set active" }
    else { Write-Warning "power plan import failed (run restore.cmd as administrator)" }
}

# ---------------- Wallpaper ----------------
$wallSrc = Get-ChildItem -LiteralPath (Join-Path $Here "wallpaper") -Filter "wallpaper.*" -ErrorAction SilentlyContinue | Select-Object -First 1
if ($wallSrc) {
    $wallDir = Join-Path ([Environment]::GetFolderPath("MyPictures")) "Wallpaper"
    New-Item -ItemType Directory -Force -Path $wallDir | Out-Null
    $wallDst = Join-Path $wallDir $wallSrc.Name
    Copy-Item -LiteralPath $wallSrc.FullName -Destination $wallDst -Force
    Add-Type -TypeDefinition @"
using System.Runtime.InteropServices;
public static class WallpaperSetter {
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int SystemParametersInfo(int action, int param, string file, int flags);
}
"@
    [WallpaperSetter]::SystemParametersInfo(20, 0, $wallDst, 3) | Out-Null   # 20 = set wallpaper, 3 = save + apply
    Write-Host "wallpaper -> $wallDst"
}

# ---------------- Fonts ----------------
$fontSrc = Get-ChildItem -LiteralPath (Join-Path $Here "fonts") -File -ErrorAction SilentlyContinue |
           Where-Object { $_.Extension -in ".ttf", ".otf", ".ttc" }
if ($fontSrc) {
    $fontDir = "$env:LOCALAPPDATA\Microsoft\Windows\Fonts"
    $fontReg = "HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts"
    New-Item -ItemType Directory -Force -Path $fontDir | Out-Null
    if (-not (Test-Path $fontReg)) { New-Item -Path $fontReg | Out-Null }
    foreach ($f in $fontSrc) {
        $dst = Join-Path $fontDir $f.Name
        Copy-Item -LiteralPath $f.FullName -Destination $dst -Force
        $type = if ($f.Extension -eq ".otf") { "OpenType" } else { "TrueType" }
        New-ItemProperty -Path $fontReg -Name "$($f.BaseName) ($type)" -Value $dst -PropertyType String -Force | Out-Null
    }
    Write-Host "fonts    $($fontSrc.Count) installed (for this user)"
}

# Explorer has to restart to pick up taskbar/Explorer changes
Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
Write-Host "Explorer restarted. Sign out and back in for mouse/keyboard settings to fully apply."

# ---------------- Apps (last, takes a while) ----------------
$wingetJson = Join-Path $Here "apps\winget.json"
if (Test-Path -LiteralPath $wingetJson) {
    $answer = Read-Host "Reinstall all apps from winget.json now? This can take a long time (y/n)"
    if ($answer -match '^[yY]') {
        winget import -i $wingetJson --accept-package-agreements --accept-source-agreements --ignore-unavailable
    }
    $missing = Join-Path $Here "apps\not-in-winget.txt"
    if ((Test-Path -LiteralPath $missing) -and (Get-Content -LiteralPath $missing)) {
        Write-Host "Install these by hand (winget doesn't have them): see windows\apps\not-in-winget.txt"
    }
}
