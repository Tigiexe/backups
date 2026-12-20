# wow\backup.ps1 - copies World of Warcraft (_forever_) settings and addons into wow\forever.
# Normally run through backup.cmd in the repo root.

param([string]$Wow = "G:\World of Warcraft\_forever_")

$ErrorActionPreference = "Stop"
$Dst = Join-Path $PSScriptRoot "forever"
$Utf8 = New-Object System.Text.UTF8Encoding($false)

function Mirror($Src, $To, [string[]]$Extra = @()) {
    # /MIR = make To exactly like Src (also removes files you deleted)
    robocopy "$Src" "$To" /MIR /NFL /NDL /NJH /NJS /NP @Extra | Out-Null
    if ($LASTEXITCODE -ge 8) { throw "robocopy failed for $Src (code $LASTEXITCODE)" }
}

# Removes whole ["Name"] = { ... } tables from a SavedVariables file.
# WoW writes one entry per line, so counting opening/closing lines is enough.
function Remove-LuaTables([string[]]$Lines, [string[]]$Names) {
    $out = New-Object System.Collections.Generic.List[string]
    $depth = 0
    foreach ($l in $Lines) {
        $t = $l.Trim()
        if ($depth -gt 0) {
            if ($t -match '^(\[.+\] = )?\{$') { $depth++ }
            elseif ($t -match '^\},?$') { $depth-- }
            continue
        }
        if ($t -match '^\["([^"]+)"\] = \{$' -and $Names -contains $Matches[1]) { $depth = 1; continue }
        $out.Add($l)
    }
    if ($depth -ne 0) { throw "Unbalanced table while removing $($Names -join ', ')" }
    return ,$out.ToArray()
}

if (-not (Test-Path -LiteralPath (Join-Path $Wow "WTF"))) { Write-Warning "$Wow\WTF not found, skipping WoW."; return }
if (Get-Process -Name "Wow" -ErrorAction SilentlyContinue) {
    Write-Warning "WoW is running. Close it first, it only saves addon settings on logout."
    Read-Host "Press Enter to continue anyway, or Ctrl+C to stop"
}

# ================= Settings (WTF) =================
# Skipped: WoW's own .bak/.old copies and the developer console log.
# Config.wtf and ElvUI.lua are cleaned below before they are written here.
$WtfSrc = Join-Path $Wow "WTF"
$WtfDst = Join-Path $Dst "WTF"
Mirror $WtfSrc $WtfDst @("/XF", "*.bak", "*.old", "Blizzard_Console.lua", "Config.wtf", "ElvUI.lua")

# Config.wtf holds the Battle.net login email
$lines = [System.IO.File]::ReadAllLines((Join-Path $WtfSrc "Config.wtf"), $Utf8) |
         Where-Object { $_ -notmatch '^\s*SET\s+(accountName|accountList)\s' }
[System.IO.File]::WriteAllLines((Join-Path $WtfDst "Config.wtf"), [string[]]$lines, $Utf8)
Write-Host "wow Config.wtf (account email removed)"

# ElvUI saves chat messages (yours and other people's) next to its settings
Get-ChildItem -LiteralPath $WtfSrc -Recurse -Filter "ElvUI.lua" | ForEach-Object {
    $to = Join-Path $WtfDst $_.FullName.Substring($WtfSrc.Length + 1)
    $clean = Remove-LuaTables ([System.IO.File]::ReadAllLines($_.FullName, $Utf8)) @("ChatHistoryLog", "ChatEditHistory")
    [System.IO.File]::WriteAllLines($to, $clean, $Utf8)
}
Write-Host "wow WTF/ (ElvUI chat history removed)"

# ================= Addons =================
Mirror (Join-Path $Wow "Interface\AddOns") (Join-Path $Dst "Interface\AddOns")
Write-Host "wow Interface/AddOns/"
