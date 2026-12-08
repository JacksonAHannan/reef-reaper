# Reef Reaper -- the packaging's own steps, which Package.cmd calls after
# git archive:
#   the .love    for a store release (release or steam), build.lua's release
#                flag set (no F1 cheats), and for steam its steam flag (a save
#                folder of its own, conf.lua); the "#" lines (notes for
#                maintainers) dropped from THIRD-PARTY-NOTICES.txt, and that
#                copy also written to -Notices, to ship beside the exe;
#   playtest     only: the testers' note (PLAYTEST-README.txt, the build's
#                version filled in) beside the exe and beside the .love;
#   -Exe         a copy of LOVE's love.exe given the game's icon and file
#                properties, ready for the .love to be appended to it. (The
#                order matters: rewriting the resources of an exe that already
#                has the game appended would drop the game.)
# The icon is packed from the committed pictures in the .love (art job 34,
# the two overlapping Rs): 16, 32, 48 and 64 as drawn, and 256 as the 64 at 4x, nearest.
# The resources are written by rcedit (https://github.com/electron/rcedit, MIT),
# a build tool only: downloaded once from its GitHub release into
# runtime\tools\rcedit (ignored by git, never shipped) and run only when it
# matches the SHA-256 below.
param(
    [Parameter(Mandatory = $true)][ValidateSet("release", "playtest", "steam")][string]$Kind,
    [Parameter(Mandatory = $true)][string]$Love,
    [Parameter(Mandatory = $true)][string]$Engine,
    [Parameter(Mandatory = $true)][string]$Exe,
    [Parameter(Mandatory = $true)][string]$Notices
)
$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem, System.Drawing
. (Join-Path $PSScriptRoot "common.ps1")

$rceditUrl = "https://github.com/electron/rcedit/releases/download/v2.0.0/rcedit-x64.exe"
$rceditSha = "3e7801db1a5edbec91b49a24a094aad776cb4515488ea5a4ca2289c400eade2a"

function Get-Rcedit {
    $dir = Join-Path $PSScriptRoot "..\..\runtime\tools\rcedit"
    New-Item -ItemType Directory -Force $dir | Out-Null
    $path = Join-Path (Resolve-Path -LiteralPath $dir).Path "rcedit-x64.exe"
    if (-not (Test-Path -LiteralPath $path)) {
        Write-Host "download $rceditUrl"
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $rceditUrl -OutFile "$path.part" -UserAgent "build-fetch" -UseBasicParsing
        Move-Item -LiteralPath "$path.part" -Destination $path -Force
    }
    $got = (Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash.ToLower()
    if ($got -ne $rceditSha) {
        Remove-Item -LiteralPath $path -Force
        throw "rcedit: its SHA-256 is $got, not $rceditSha; removed it"
    }
    return $path
}

# One picture as an icon's classic image: a 32-bit bitmap, bottom row first,
# with the mask of its clear pixels after it.
function ConvertTo-IconBitmap($p) {
    $ms = New-Object IO.MemoryStream
    $w = New-Object IO.BinaryWriter($ms)
    $maskRow = [int][math]::Floor(($p.Width + 31) / 32) * 4
    $w.Write([uint32]40); $w.Write([int32]$p.Width); $w.Write([int32](2 * $p.Height))
    $w.Write([uint16]1); $w.Write([uint16]32); $w.Write([uint32]0)
    $w.Write([uint32]($p.Width * $p.Height * 4 + $maskRow * $p.Height))
    $w.Write([int32]0); $w.Write([int32]0); $w.Write([uint32]0); $w.Write([uint32]0)
    for ($y = $p.Height - 1; $y -ge 0; $y--) { $w.Write([byte[]]$p.Bytes, $y * $p.Width * 4, $p.Width * 4) }
    for ($y = $p.Height - 1; $y -ge 0; $y--) {
        $row = New-Object byte[] $maskRow
        for ($x = 0; $x -lt $p.Width; $x++) {
            if ($p.Bytes[($y * $p.Width + $x) * 4 + 3] -eq 0) {
                $i = $x -shr 3
                $row[$i] = [byte]($row[$i] -bor (0x80 -shr ($x -band 7)))
            }
        }
        $w.Write($row)
    }
    $w.Flush()
    return , $ms.ToArray()
}

function ConvertTo-Png($p) {
    $bmp = New-Object System.Drawing.Bitmap($p.Width, $p.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $rect = New-Object System.Drawing.Rectangle(0, 0, $p.Width, $p.Height)
    $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::WriteOnly, $bmp.PixelFormat)
    [Runtime.InteropServices.Marshal]::Copy([byte[]]$p.Bytes, 0, $data.Scan0, $p.Bytes.Length)
    $bmp.UnlockBits($data)
    $ms = New-Object IO.MemoryStream
    $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    return , $ms.ToArray()
}

# The .ico of the game's icon pictures.
function Write-Icon($zip, $path) {
    $images = @()
    foreach ($s in $IconSizes) {
        $p = Get-IconPicture $zip $s
        if ($s -eq 256) { $images += @{ Size = $s; Bytes = (ConvertTo-Png $p) } }   # (Windows takes the large one as PNG)
        else { $images += @{ Size = $s; Bytes = (ConvertTo-IconBitmap $p) } }
    }
    $ms = New-Object IO.MemoryStream
    $w = New-Object IO.BinaryWriter($ms)
    $w.Write([uint16]0); $w.Write([uint16]1); $w.Write([uint16]$images.Count)
    $at = 6 + 16 * $images.Count
    foreach ($i in $images) {
        $side = [byte]($i.Size % 256)                           # (0 stands for 256)
        $w.Write($side); $w.Write($side); $w.Write([byte]0); $w.Write([byte]0)
        $w.Write([uint16]1); $w.Write([uint16]32)
        $w.Write([uint32]$i.Bytes.Length); $w.Write([uint32]$at)
        $at += $i.Bytes.Length
    }
    foreach ($i in $images) { $w.Write([byte[]]$i.Bytes) }
    $w.Flush()
    [IO.File]::WriteAllBytes($path, $ms.ToArray())
}

$Love = (Resolve-Path -LiteralPath $Love).Path
$Exe = Get-FullPath $Exe
$Notices = Get-FullPath $Notices
$ico = "$Exe.ico"

$zip = [System.IO.Compression.ZipFile]::Open($Love, [System.IO.Compression.ZipArchiveMode]::Update)
try {
    if ($Kind -ne "playtest") {
        $build = Read-Entry $zip "build.lua"
        $flag = "(?m)^return \{ release = false \}"
        if ([regex]::Matches($build, $flag).Count -ne 1) { throw "build.lua: no 'return { release = false }' line to set" }
        Write-Entry $zip "build.lua" ([regex]::Replace($build, $flag, $BuildLines[$Kind]))
    }
    $kept = (Read-Entry $zip "THIRD-PARTY-NOTICES.txt") -split "`r?`n" | Where-Object { -not $_.StartsWith("#") }
    $text = (($kept -join "`r`n").Trim()) + "`r`n"
    Write-Entry $zip "THIRD-PARTY-NOTICES.txt" $text
    [IO.File]::WriteAllText($Notices, $text, (New-Object Text.UTF8Encoding($false)))

    $v = Get-BuildVersion $zip
    Write-Icon $zip $ico
}
finally { $zip.Dispose() }

if ($Kind -eq "playtest") {
    $note = [IO.File]::ReadAllText((Join-Path $PSScriptRoot $TesterNote), [Text.Encoding]::UTF8)
    $note = $note.Replace("{VERSION}", ("{0}+{1}" -f $v.Version, $v.Commit.Split(" ")[0]))
    $note = ($note -split "`r?`n") -join "`r`n"
    foreach ($dir in (Split-Path $Notices), (Split-Path $Love)) {
        [IO.File]::WriteAllText((Join-Path $dir $TesterNote), $note, (New-Object Text.UTF8Encoding($false)))
    }
}

$rcedit = Get-Rcedit
Copy-Item -LiteralPath $Engine -Destination $Exe -Force
$love2d = "L" + [char]0x00D6 + "VE"
& $rcedit $Exe `
    --set-icon $ico `
    --set-file-version $v.Numbers `
    --set-product-version $v.Numbers `
    --set-version-string "ProductName" $ProductName `
    --set-version-string "CompanyName" $CompanyName `
    --set-version-string "FileDescription" $ProductName `
    --set-version-string "FileVersion" $v.Version `
    --set-version-string "ProductVersion" $v.Version `
    --set-version-string "InternalName" "ReefReaper" `
    --set-version-string "OriginalFilename" "ReefReaper.exe" `
    --set-version-string "LegalCopyright" ("{0} 2026 {1}. Includes {2} (zlib licence)." -f [char]0x00A9, $CompanyName, $love2d) `
    --set-version-string "Comments" ("{0} build of commit {1}" -f $Kind.ToLower(), $v.Commit)
if ($LASTEXITCODE) { throw "rcedit failed ($LASTEXITCODE)" }
Remove-Item -LiteralPath $ico -Force
Write-Host ("{0} {1} (commit {2})" -f $Kind.ToLower(), $v.Version, $v.Commit)
