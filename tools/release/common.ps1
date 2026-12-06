# Reef Reaper -- what stage.ps1 (which makes the package) and check.ps1
# (which checks it) both read. Dot-sourced; both load System.IO.Compression
# and System.Drawing first.

$ProductName = "Reef Reaper"
$CompanyName = "Ulysses Bloom Studios"
$IconSizes = 16, 32, 48, 64, 256

function Get-FullPath($path) {
    return $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($path)
}

function Read-Entry($zip, $name) {
    $e = $zip.GetEntry($name)
    if (-not $e) { throw "$name is not in the .love" }
    $r = New-Object IO.StreamReader($e.Open(), [Text.Encoding]::UTF8)
    try { return $r.ReadToEnd() } finally { $r.Dispose() }
}

function Write-Entry($zip, $name, $text) {
    $e = $zip.GetEntry($name)
    if ($e) { $e.Delete() }
    $w = New-Object IO.StreamWriter($zip.CreateEntry($name).Open(), (New-Object Text.UTF8Encoding($false)))
    try { $w.Write($text) } finally { $w.Dispose() }
}

# version.lua as packaged: the semantic version, the four numbers Windows
# wants, and the commit git archive stamped into it.
function Get-BuildVersion($zip) {
    $lua = Read-Entry $zip "version.lua"
    if ($lua -notmatch '(?m)^local VERSION = "((\d+\.\d+\.\d+)(-[0-9A-Za-z.]+)?)"') { throw "version.lua: no semantic VERSION" }
    $version, $numbers = $Matches[1], ($Matches[2] + ".0")
    if ($lua -notmatch '(?m)^local stamp = "([^"$]+)"') { throw "version.lua: git archive did not stamp the commit (.gitattributes export-subst)" }
    return @{ Version = $version; Numbers = $numbers; Commit = $Matches[1] }
}

# A bitmap's pixels as BGRA bytes, top row first.
function Get-Pixels($bmp) {
    $rect = New-Object System.Drawing.Rectangle(0, 0, $bmp.Width, $bmp.Height)
    $data = $bmp.LockBits($rect, [System.Drawing.Imaging.ImageLockMode]::ReadOnly, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $bytes = New-Object byte[] ($bmp.Width * $bmp.Height * 4)
    [Runtime.InteropServices.Marshal]::Copy($data.Scan0, $bytes, 0, $bytes.Length)
    $bmp.UnlockBits($data)
    return @{ Width = $bmp.Width; Height = $bmp.Height; Bytes = $bytes }
}

# The icon's picture at a size, from the pictures in the .love (art job 34):
# each size as drawn; 256 is the 64 at 4x, nearest.
function Get-IconPicture($zip, $size) {
    $drawn = if ($size -eq 256) { 64 } else { $size }
    $name = if ($drawn -eq 32) { "assets/sprites/app_icon.png" } else { "assets/sprites/app_icon_$drawn.png" }
    $e = $zip.GetEntry($name)
    if (-not $e) { throw "$name is not in the .love" }
    $ms = New-Object IO.MemoryStream
    $in = $e.Open()
    try { $in.CopyTo($ms) } finally { $in.Dispose() }
    $ms.Position = 0
    $bmp = New-Object System.Drawing.Bitmap($ms)
    try { $p = Get-Pixels $bmp } finally { $bmp.Dispose() }
    if ($p.Width -ne $drawn -or $p.Height -ne $drawn) { throw "$name is $($p.Width)x$($p.Height), not ${drawn}x$drawn" }
    if ($size -eq $drawn) { return $p }
    $k = [int]($size / $drawn)
    $big = New-Object byte[] ($size * $size * 4)
    for ($y = 0; $y -lt $drawn; $y++) {
        $row = New-Object byte[] ($size * 4)
        for ($x = 0; $x -lt $drawn; $x++) {
            for ($i = 0; $i -lt $k; $i++) { [Array]::Copy($p.Bytes, ($y * $drawn + $x) * 4, $row, ($x * $k + $i) * 4, 4) }
        }
        for ($i = 0; $i -lt $k; $i++) { [Array]::Copy($row, 0, $big, ($y * $k + $i) * $size * 4, $size * 4) }
    }
    return @{ Width = $size; Height = $size; Bytes = $big }
}
