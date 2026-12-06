# Reef Reaper -- builds what text.lua needs to shape text (Windows x64):
#   <Out>\harfbuzz.dll, <Out>\SheenBidi.dll   built from the official sources
#   <Out>\fonts\*.ttf                         Noto fonts (SIL OFL 1.1)
#   <Out>\licenses\*.txt                      to ship beside them
# Nothing it makes is committed (runtime\ is ignored). Needs Visual Studio
# Build Tools (the C++ toolset) and Windows 10's tar.exe. HarfBuzz is built
# without glib (its own Unicode tables), both with the C runtime linked in, so
# neither DLL needs anything but Windows' own.
#
#   powershell -ExecutionPolicy Bypass -File tools\shaping\build.ps1
param(
    [string]$Out = (Join-Path $PSScriptRoot "..\..\runtime\shaping"),
    [string]$Work = (Join-Path $env:TEMP "reef-reaper-shaping-build"),
    [switch]$KeepWork
)
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"

$fontsAt = "https://raw.githubusercontent.com/google/fonts/4662aa00aa3cbe69de11428b65ead922c2ab9683/ofl"
$files = @(
    @{ name = "harfbuzz-15.2.0.tar.xz"; dir = "harfbuzz"; sha = "e2ec49090744383cdbe7df808c1cedaafba06a97be8dc4211fe546ba585f12cb"
       url = "https://github.com/harfbuzz/harfbuzz/releases/download/15.2.0/harfbuzz-15.2.0.tar.xz" },
    @{ name = "SheenBidi-3.0.0.tar.gz"; dir = "sheenbidi"; sha = "86c56014034739ba39a24c23eb00323b0bf6f737354f665786015fca842af786"
       url = "https://github.com/Tehreer/SheenBidi/archive/refs/tags/v3.0.0.tar.gz" },
    @{ name = "NotoSansDevanagari.ttf"; dir = "fonts"; sha = "14ec4af41f27482216d1c2229f417ff9b1425e1babb014e57d1d40d03229853e"
       url = "$fontsAt/notosansdevanagari/NotoSansDevanagari%5Bwdth%2Cwght%5D.ttf" },
    @{ name = "NotoNaskhArabic.ttf"; dir = "fonts"; sha = "67b5a525a661b607971fbd3f96a81b89d3a768e74534fca84f18ac97e6fab72f"
       url = "$fontsAt/notonaskharabic/NotoNaskhArabic%5Bwght%5D.ttf" },
    @{ name = "NotoSansTelugu.ttf"; dir = "fonts"; sha = "e618af7bf999df192ed4f388eba2e563f2b5015034e9cbb317b5bd793bd7334d"
       url = "$fontsAt/notosanstelugu/NotoSansTelugu%5Bwdth%2Cwght%5D.ttf" },
    @{ name = "NotoSansBengali.ttf"; dir = "fonts"; sha = "dcd42978094e584a849c84a51450eeac40c8826057d566ea6d4b9627a403a05a"
       url = "$fontsAt/notosansbengali/NotoSansBengali%5Bwdth%2Cwght%5D.ttf" },
    @{ name = "OFL-NotoSansDevanagari.txt"; dir = "fonts"; url = "$fontsAt/notosansdevanagari/OFL.txt" },
    @{ name = "OFL-NotoNaskhArabic.txt"; dir = "fonts"; url = "$fontsAt/notonaskharabic/OFL.txt" },
    @{ name = "OFL-NotoSansTelugu.txt"; dir = "fonts"; url = "$fontsAt/notosanstelugu/OFL.txt" },
    @{ name = "OFL-NotoSansBengali.txt"; dir = "fonts"; url = "$fontsAt/notosansbengali/OFL.txt" }
)

# Downloads, each kind in its own folder, checked against its SHA-256.
foreach ($f in $files) {
    $dir = Join-Path $Work "dl\$($f.dir)"
    New-Item -ItemType Directory -Force $dir | Out-Null
    $path = Join-Path $dir $f.name
    if (-not (Test-Path -LiteralPath $path)) {
        Write-Host "download $($f.url)"
        Invoke-WebRequest -Uri $f.url -OutFile $path -UserAgent "build-fetch" -UseBasicParsing
    }
    if ($f.sha) {
        $got = (Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash.ToLower()
        if ($got -ne $f.sha) { throw "$($f.name): SHA-256 is $got, expected $($f.sha)" }
    }
}

$src = Join-Path $Work "src"
$obj = Join-Path $Work "obj"
foreach ($d in @($src, "$obj\hb", "$obj\sb", $Out, "$Out\fonts", "$Out\licenses")) { New-Item -ItemType Directory -Force $d | Out-Null }
$tar = Join-Path $env:SystemRoot "System32\tar.exe"
& $tar -xf (Join-Path $Work "dl\harfbuzz\harfbuzz-15.2.0.tar.xz") -C $src "harfbuzz-15.2.0/src" "harfbuzz-15.2.0/COPYING"
if ($LASTEXITCODE) { throw "unpacking HarfBuzz failed" }
& $tar -xf (Join-Path $Work "dl\sheenbidi\SheenBidi-3.0.0.tar.gz") -C $src
if ($LASTEXITCODE) { throw "unpacking SheenBidi failed" }

$vswhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
$vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $vs) { throw "no Visual Studio C++ toolset found" }
$vcvars = Join-Path $vs "VC\Auxiliary\Build\vcvars64.bat"
$Out = (Resolve-Path -LiteralPath $Out).Path
$hb = Join-Path $src "harfbuzz-15.2.0"
$sb = Join-Path $src "SheenBidi-3.0.0"

$cmd = Join-Path $obj "compile.cmd"
@"
@echo off
call "$vcvars" >nul || exit /b 1
cd /d "$obj\hb" || exit /b 1
cl /nologo /LD /O2 /MT /DNDEBUG /DHB_DLL_EXPORT /utf-8 /bigobj /wd4244 "$hb\src\harfbuzz.cc" /Fe"$Out\harfbuzz.dll" /link /OPT:REF /OPT:ICF /IMPLIB:harfbuzz.lib || exit /b 1
cd /d "$obj\sb" || exit /b 1
cl /nologo /LD /O2 /MT /DNDEBUG /std:c17 /experimental:c11atomics /DSB_CONFIG_UNITY /DSB_CONFIG_DLL_EXPORT /I"$sb\Headers" /I"$sb\Source" "$sb\Source\SheenBidi.c" /Fe"$Out\SheenBidi.dll" /link /OPT:REF /OPT:ICF /IMPLIB:SheenBidi.lib || exit /b 1
del "$Out\*.exp" "$Out\*.lib" 2>nul
exit /b 0
"@ | Set-Content -LiteralPath $cmd -Encoding ascii
& cmd.exe /c $cmd
if ($LASTEXITCODE) { throw "the compile failed" }

Copy-Item (Join-Path $Work "dl\fonts\*.ttf") "$Out\fonts" -Force
Copy-Item (Join-Path $Work "dl\fonts\OFL-*.txt") "$Out\licenses" -Force
Copy-Item (Join-Path $hb "COPYING") "$Out\licenses\HarfBuzz-COPYING.txt" -Force
# (HarfBuzz's shaping tables from Microsoft's data carry a licence of their own)
Copy-Item (Join-Path $hb "src\ms-use\COPYING") "$Out\licenses\HarfBuzz-ms-use-COPYING.txt" -Force
Copy-Item (Join-Path $sb "LICENSE") "$Out\licenses\SheenBidi-LICENSE.txt" -Force

Get-ChildItem "$Out\*.dll" | ForEach-Object {
    "{0}  {1} bytes  sha256 {2}" -f $_.Name, $_.Length, (Get-FileHash -Algorithm SHA256 $_.FullName).Hash.ToLower()
}
if (-not $KeepWork) { Remove-Item -LiteralPath $Work -Recurse -Force }
Write-Host "Built $Out"
