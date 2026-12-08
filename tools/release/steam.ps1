# Reef Reaper -- Package.cmd steam's gate. The Steam build adds two libraries
# beside the exe, read from a folder that git ignores (vendor\steam), because
# neither is ours to commit:
#
#   luasteam.dll      luasteam 6.1.0 (MIT), its release's win64_luasteam.dll
#                     renamed; refused unless it is that file (SHA-256);
#   steam_api64.dll   Valve's, from the Steamworks SDK (a partner login).
#
# Fails (exit 1) naming what is missing or wrong and where to get it. Whether
# the two load together is check.ps1's to find out.
#
#   powershell -ExecutionPolicy Bypass -File tools\release\steam.ps1
param(
    [string]$From = "vendor\steam"
)
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "common.ps1")

$wrong = @()
$luasteam = Join-Path $From "luasteam.dll"
if (-not (Test-Path -LiteralPath $luasteam -PathType Leaf)) {
    $wrong += "missing  $From\luasteam.dll"
    $wrong += "         Get win64_luasteam.dll from $LuasteamRelease"
    $wrong += "         and save it as $From\luasteam.dll."
}
else {
    $got = (Get-FileHash -Algorithm SHA256 -LiteralPath $luasteam).Hash.ToLower()
    if ($got -ne $LuasteamSha) {
        $wrong += "wrong    $From\luasteam.dll is not luasteam $LuasteamVersion's win64_luasteam.dll"
        $wrong += "         (SHA-256 $got,"
        $wrong += "         expected $LuasteamSha)."
        $wrong += "         Get it from $LuasteamRelease"
    }
}
if (-not (Test-Path -LiteralPath (Join-Path $From "steam_api64.dll") -PathType Leaf)) {
    $wrong += "missing  $From\steam_api64.dll"
    $wrong += "         From the Steamworks SDK $SteamSdkVersion (sign in to your partner account at"
    $wrong += "         https://partner.steamgames.com/downloads/list), take"
    $wrong += "         sdk\redistributable_bin\win64\steam_api64.dll. Only from there."
}

if ($wrong.Count -eq 0) {
    Write-Host "Steam: luasteam $LuasteamVersion and steam_api64.dll are in $From"
    exit 0
}
Write-Host ""
Write-Host "PACKAGE REFUSED: the Steam build needs two libraries in $From (ignored by git)."
foreach ($w in $wrong) { Write-Host "  $w" }
exit 1
