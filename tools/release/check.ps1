# Reef Reaper -- checks what Package.cmd built in dist\, and fails (exit 1) on
# anything wrong:
#   the .love   the kind's release flag in build.lua, the version stamped, the
#               third-party notices without their maintainers' notes;
#   the exe     the .love appended whole; its file properties; its icon at
#               every size, read back through Windows, pixel for pixel;
#   the folder  and the zip: the licence and notices beside the exe; when the
#               text-shaping DLLs are in, their fonts, section 1.3 of the
#               notices and every licence file the notices name too;
#   the game    the packaged game run with lovec (a minimised window off the
#               screen, silent, its own save folder, deleted after): in a
#               release F1 and the other cheat keys do nothing, and a saved
#               run's god mode is dropped (tools\release\check\main.lua). A
#               playtest build is run the same way, expecting the cheats, so
#               the check is known to see them.
#
#   powershell -ExecutionPolicy Bypass -File tools\release\check.ps1 -Kind release
param(
    [Parameter(Mandatory = $true)][ValidateSet("release", "playtest")][string]$Kind,
    [string]$Dist = "dist",
    [string]$Lovec = ""
)
$ErrorActionPreference = "Stop"
if (-not $Lovec) { $Lovec = Join-Path $PSScriptRoot "..\..\runtime\love-11.5-win64\lovec.exe" }   # (empty in param() under -File)
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem, System.Drawing
. (Join-Path $PSScriptRoot "common.ps1")
Add-Type -Namespace ReefCheck -Name Shell -MemberDefinition @'
[DllImport("user32.dll", CharSet = CharSet.Unicode)]
public static extern uint PrivateExtractIcons(string file, int index, int cx, int cy, IntPtr[] icons, uint[] ids, uint count, uint flags);
[DllImport("user32.dll")]
public static extern bool DestroyIcon(IntPtr icon);
'@

$Kind = $Kind.ToLower()
$release = ($Kind -eq "release")
$script:failed = 0
function Check($ok, $what) {
    if ($ok) { Write-Host "ok    $what" } else { Write-Host "FAIL  $what"; $script:failed++ }
}

$Dist = (Resolve-Path -LiteralPath $Dist).Path
$love = Join-Path $Dist "reef-reaper.love"
$folder = Join-Path $Dist "ReefReaper"
$exe = Join-Path $folder "ReefReaper.exe"

$zip = [System.IO.Compression.ZipFile]::OpenRead($love)
try {
    $flag = if ($release) { "true" } else { "false" }
    Check ((Read-Entry $zip "build.lua") -match "(?m)^return \{ release = $flag \}") "the .love's build.lua: release = $flag"
    $v = Get-BuildVersion $zip
    Check $true "the .love's version: $($v.Version), commit $($v.Commit)"
    $notices = Read-Entry $zip "THIRD-PARTY-NOTICES.txt"
    $langs = Get-ShapingLangs $zip
    Check ($notices.StartsWith("REEF REAPER: THIRD-PARTY NOTICES") -and $notices -notmatch "(?m)^#") "the .love carries the third-party notices"

    $bytes = [IO.File]::ReadAllBytes($exe)
    $game = [IO.File]::ReadAllBytes($love)
    $sha = [Security.Cryptography.SHA256]::Create()
    $tail = [Convert]::ToBase64String($sha.ComputeHash($bytes, $bytes.Length - $game.Length, $game.Length))
    Check ($tail -eq [Convert]::ToBase64String($sha.ComputeHash($game))) "ReefReaper.exe ends with the whole .love"

    $info = [Diagnostics.FileVersionInfo]::GetVersionInfo($exe)
    Check ($info.ProductName -ceq $ProductName) "exe ProductName: $($info.ProductName)"
    Check ($info.CompanyName -ceq $CompanyName) "exe CompanyName: $($info.CompanyName)"
    Check ($info.FileDescription -ceq $ProductName) "exe FileDescription: $($info.FileDescription)"
    Check ($info.ProductVersion -ceq $v.Version) "exe ProductVersion: $($info.ProductVersion)"
    Check ($info.FileVersion -ceq $v.Version) "exe FileVersion: $($info.FileVersion)"
    $fixed = "{0}.{1}.{2}.{3}" -f $info.FileMajorPart, $info.FileMinorPart, $info.FileBuildPart, $info.FilePrivatePart
    Check ($fixed -eq $v.Numbers) "exe version numbers: $fixed"

    foreach ($size in $IconSizes) {
        $handles = New-Object IntPtr[] 1
        $ids = New-Object uint32[] 1
        $n = [ReefCheck.Shell]::PrivateExtractIcons($exe, 0, $size, $size, $handles, $ids, 1, 0)
        if ($n -ne 1 -or $handles[0] -eq [IntPtr]::Zero) { Check $false "exe icon at ${size}: none"; continue }
        $icon = [System.Drawing.Icon]::FromHandle($handles[0])
        $bmp = $icon.ToBitmap()
        $got = Get-Pixels $bmp
        $want = Get-IconPicture $zip $size
        $off = 0
        if ($got.Width -ne $size -or $got.Height -ne $size) { $off = -1 }
        else {
            for ($i = 0; $i -lt $want.Bytes.Length; $i += 4) {
                if ($want.Bytes[$i + 3] -ne $got.Bytes[$i + 3]) { $off++ }
                elseif ($want.Bytes[$i + 3] -ne 0 -and ($want.Bytes[$i] -ne $got.Bytes[$i] -or
                        $want.Bytes[$i + 1] -ne $got.Bytes[$i + 1] -or $want.Bytes[$i + 2] -ne $got.Bytes[$i + 2])) { $off++ }
            }
        }
        Check ($off -eq 0) "exe icon at ${size}: the two Rs ($off pixels differ)"
        $bmp.Dispose()
        [void][ReefCheck.Shell]::DestroyIcon($handles[0])
    }
}
finally { $zip.Dispose() }

foreach ($f in "LOVE-license.txt", "THIRD-PARTY-NOTICES.txt") {
    Check (Test-Path -LiteralPath (Join-Path $folder $f)) "$f beside the exe"
}
$packed = [System.IO.Compression.ZipFile]::OpenRead((Join-Path $Dist "ReefReaper-windows.zip"))
try {
    $names = $packed.Entries | ForEach-Object { $_.FullName.Replace("\", "/") }
    foreach ($f in "ReefReaper.exe", "LOVE-license.txt", "THIRD-PARTY-NOTICES.txt") {
        Check ($names -contains "ReefReaper/$f") "ReefReaper-windows.zip holds $f"
    }

    # Text shaping's libraries, when they are in the package (Package.cmd copies
    # runtime\shaping's): both DLLs, the fonts, section 1.3 of the notices and
    # every licence file the notices name, in the folder and in the zip.
    $inFolder = @("harfbuzz.dll", "SheenBidi.dll") | Where-Object { Test-Path -LiteralPath (Join-Path $folder $_) }
    if (@($inFolder).Count -gt 0) {
        foreach ($f in "harfbuzz.dll", "SheenBidi.dll") {
            Check ((Test-Path -LiteralPath (Join-Path $folder $f)) -and ($names -contains "ReefReaper/$f")) "text shaping: $f beside the exe and in the zip"
        }
        foreach ($f in @($langs.Values | Sort-Object -Unique)) {
            Check ((Test-Path -LiteralPath (Join-Path $folder "fonts\$f.ttf")) -and ($names -contains "ReefReaper/fonts/$f.ttf")) "text shaping: fonts\$f.ttf beside the exe and in the zip"
        }
        $shipped = [IO.File]::ReadAllText((Join-Path $folder "THIRD-PARTY-NOTICES.txt"), [Text.Encoding]::UTF8)
        Check ($shipped -match "(?m)^1\.3 Text shaping") "text shaping: THIRD-PARTY-NOTICES.txt has its section 1.3"
        $named = @(Get-NoticeLicences $shipped)
        Check ($named.Count -gt 0) "text shaping: the notices name licence files ($($named.Count))"
        foreach ($l in $named) {
            Check ((Test-Path -LiteralPath (Join-Path $folder "licenses\$l")) -and ($names -contains "ReefReaper/licenses/$l")) "text shaping: licenses\$l beside the exe and in the zip"
        }
    }
}
finally { $packed.Dispose() }

# The packaged game itself, run from a scratch copy.
$id = "reef-reaper-release-check-" + [guid]::NewGuid().ToString("N").Substring(0, 8)
$work = Join-Path ([IO.Path]::GetTempPath()) $id
try {
    [System.IO.Compression.ZipFile]::ExtractToDirectory($love, $work)
    Move-Item -LiteralPath (Join-Path $work "main.lua") -Destination (Join-Path $work "gamemain.lua")
    Copy-Item -Path (Join-Path $PSScriptRoot "check\*.lua") -Destination $work -Force
    $env:REEF_CHECK_ID = $id
    $env:REEF_CHECK_KIND = $Kind
    & $Lovec $work
    Check ($LASTEXITCODE -eq 0) "the packaged game's cheat keys, as a $Kind build"
}
finally {
    Remove-Item Env:REEF_CHECK_ID, Env:REEF_CHECK_KIND -ErrorAction SilentlyContinue
    foreach ($d in $work, (Join-Path $env:APPDATA "LOVE\$id")) {
        if (Test-Path -LiteralPath $d) { Remove-Item -LiteralPath $d -Recurse -Force }
    }
}

if ($script:failed -gt 0) { Write-Host "PACKAGE CHECK FAILED: $($script:failed)"; exit 1 }
Write-Host "PACKAGE CHECK CLEAN ($Kind)"
exit 0
