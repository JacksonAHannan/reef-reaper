# Reef Reaper -- Package.cmd's gate on text shaping (text.lua). Fails (exit 1)
# with what is missing when the build needs it and runtime\shaping lacks it:
#
#   needed   when the code switches shaping on (something outside text.lua and
#            say.lua calls Text.setLanguage, or Say.setLanguage with a shaped
#            language's code written out, or sets Text.lang; common.ps1
#            Get-ShapingSwitchHits), or when a shaped language of
#            text.lua's Text.LANGS is offered, i.e. has its lang\<code>.lua in
#            the .love;
#   then     harfbuzz.dll and SheenBidi.dll, the Noto font of each language in
#            Text.LANGS (fonts\<name>.ttf), and every licence file the
#            notices name (licenses\<name>.txt) plus each font's OFL, all in the
#            shaping folder (tools\shaping\build.ps1 makes it).
# While shaping is off and no shaped language ships, nothing is needed and the
# package builds as it always did; any of it that is in runtime\shaping is still
# copied (Package.cmd) and then checked (check.ps1).
#
#   powershell -ExecutionPolicy Bypass -File tools\release\shaping.ps1 -Love dist\reef-reaper.love
param(
    [Parameter(Mandatory = $true)][string]$Love,
    [string]$Shape = "runtime\shaping"
)
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
. (Join-Path $PSScriptRoot "common.ps1")

$Love = (Resolve-Path -LiteralPath $Love).Path
$zip = [System.IO.Compression.ZipFile]::OpenRead($Love)
try {
    $langs = Get-ShapingLangs $zip
    $hits = @(Get-ShapingSwitchHits $zip $langs)
    $offered = @($langs.Keys | Sort-Object | Where-Object { $zip.GetEntry("lang/$_.lua") })
    # (as shipped: stage.ps1 drops the "#" lines, which are notes for maintainers)
    $notices = ((Read-Entry $zip "THIRD-PARTY-NOTICES.txt") -split "\r?\n" | Where-Object { $_ -notmatch '^#' }) -join "`n"
}
finally { $zip.Dispose() }

$why = @()
if ($hits.Count -gt 0) { $why += "the code switches text shaping on ($($hits -join ', '))" }
if ($offered.Count -gt 0) { $why += "shaped languages are offered ($($offered -join ', '): lang\<code>.lua is in the build)" }
if ($why.Count -eq 0) {
    Write-Host "text shaping: off in the code, no shaped language offered; its libraries are not needed"
    exit 0
}

$fonts = @($langs.Values | Sort-Object -Unique)
$need = @("harfbuzz.dll", "SheenBidi.dll")
$need += $fonts | ForEach-Object { "fonts\$_.ttf" }
$licences = @(Get-NoticeLicences $notices) + ($fonts | ForEach-Object { "OFL-$_.txt" })
$need += $licences | Sort-Object -Unique | ForEach-Object { "licenses\$_" }
$missing = @($need | Where-Object { -not (Test-Path -LiteralPath (Join-Path $Shape $_) -PathType Leaf) })
if ($missing.Count -eq 0) {
    Write-Host "text shaping: needed ($($why -join '; ')) and all $($need.Count) files are in $Shape"
    exit 0
}

Write-Host ""
Write-Host "PACKAGE REFUSED: this build needs text shaping, and $Shape lacks part of it."
foreach ($w in $why) { Write-Host "  needed because $w" }
Write-Host "  missing from ${Shape}:"
foreach ($m in $missing) { Write-Host "    $m" }
Write-Host "Shipping it like this would show broken text in those languages. Build the libraries and fonts"
Write-Host "(Visual Studio Build Tools, the C++ toolset) and run Package.cmd again:"
Write-Host "  powershell -ExecutionPolicy Bypass -File tools\shaping\build.ps1"
exit 1
