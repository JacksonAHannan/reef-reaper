# Reef Reaper -- runs the shaping harness (harness\main.lua) on a scratch copy
# of the game, then deletes the copy and its save folder. Results in -Out.
#
#   powershell -ExecutionPolicy Bypass -File tools\shaping\run.ps1 -Mode shop -Out C:\temp\w19
#
# -Ref draws another commit's game (English only: to compare with the switch
# off). Build the DLLs first: tools\shaping\build.ps1.
param(
    [Parameter(Mandatory = $true)][string]$Out,
    [ValidateSet("shop", "bench", "mixed", "dump", "bidi", "ref")][string]$Mode = "shop",
    [int]$Height = 720,
    [string]$Langs = "off,hi,ar",
    [string]$Ref = "",
    [string]$Tag = "",
    [string]$Love = "",
    [string]$Libs = ""
)
$ErrorActionPreference = "Stop"
$repo = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
if (-not $Love) {
    $Love = Join-Path $repo "runtime\love-11.5-win64\lovec.exe"
    if (-not (Test-Path $Love)) {
        # (a worktree has no runtime folder: use the main checkout's)
        $main = Split-Path (git -C $repo rev-parse --path-format=absolute --git-common-dir)
        $Love = Join-Path $main "runtime\love-11.5-win64\lovec.exe"
    }
}
if (-not $Libs) { $Libs = Join-Path $repo "runtime\shaping" }
New-Item -ItemType Directory -Force $Out | Out-Null
$Out = (Resolve-Path -LiteralPath $Out).Path

$copy = Join-Path $env:TEMP ("rr-w19-" + [guid]::NewGuid().ToString("N").Substring(0, 8))
New-Item -ItemType Directory $copy | Out-Null
try {
    if ($Ref) {
        $zip = "$copy.zip"
        git -C $repo archive --format=zip -o $zip $Ref ":(glob)*.lua" assets
        if ($LASTEXITCODE) { throw "git archive failed" }
        Expand-Archive -LiteralPath $zip -DestinationPath $copy
        Remove-Item -LiteralPath $zip
    } else {
        Copy-Item (Join-Path $repo "*.lua") $copy
        Copy-Item (Join-Path $repo "assets") $copy -Recurse
    }
    Move-Item (Join-Path $copy "main.lua") (Join-Path $copy "gamemain.lua")
    Copy-Item (Join-Path $PSScriptRoot "harness\*.lua") $copy -Force
    $env:W19_MODE = $Mode; $env:W19_OUT = $Out; $env:W19_HEIGHT = "$Height"; $env:W19_LANGS = $Langs
    $env:W19_TAG = $Tag; $env:REEF_SHAPING_DIR = $Libs
    & $Love $copy
    $code = $LASTEXITCODE
} finally {
    Remove-Item -LiteralPath $copy -Recurse -Force -ErrorAction SilentlyContinue
    $save = Join-Path $env:APPDATA "LOVE\reef-reaper-w19"
    if (Test-Path -LiteralPath $save) { Remove-Item -LiteralPath $save -Recurse -Force }
}
exit $code
