# Reef Reaper -- what stage.ps1 (which makes the package) and check.ps1
# (which checks it) both read. Dot-sourced; both load System.IO.Compression
# and System.Drawing first.

$ProductName = "Reef Reaper"
$CompanyName = "Ulysses Bloom Studios"
$IconSizes = 16, 32, 48, 64, 256

# build.lua's return line in each kind's package: stage.ps1 writes it (the
# playtest's is the repo's own) and check.ps1 expects it. steam gives the
# Steam build its own save folder (conf.lua).
$BuildLines = @{
    playtest = "return { release = false }"
    release  = "return { release = true }"
    steam    = "return { release = true, steam = true }"
}

# The Steam build (Package.cmd steam) adds these beside the exe, from
# vendor\steam (ignored by git; steam.ps1 says where to get them). luasteam's
# SHA-256 is win64_luasteam.dll's, as its GitHub release lists it; Valve's
# library comes with the SDK that release was built against.
$SteamDlls = "luasteam.dll", "steam_api64.dll"
$LuasteamVersion = "6.1.0"
$LuasteamRelease = "https://github.com/uspgamedev/luasteam/releases/tag/v6.1.0"
$LuasteamSha = "cc5b9128788eaa1555689d78dc8130ad19b46732376bd50ddb77ef4118926513"
$SteamSdkVersion = "1.65"
# (what luasteam.dll holds of others', beside the exe: tools\release)
$SteamLicence = "MinGW-w64-license.txt"
# The playtest build's note for testers (tools\release), and in no other kind.
$TesterNote = "PLAYTEST-README.txt"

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

# ---------------------------------------------------------------------------
# Text shaping (text.lua; tools\shaping\build.ps1 builds what it needs). What
# a package needs of it follows the code, read from the .love: Package.cmd
# refuses a build that needs it and lacks it (shaping.ps1), and check.ps1
# checks the notices of a package that carries it.
# ---------------------------------------------------------------------------

# Text.LANGS from text.lua in the .love: language code -> its Noto font's name
# (the font file is <name>.ttf). Throws when it reads none, so a text.lua laid
# out differently can never make a gate pass by finding nothing.
function Get-ShapingLangs($zip) {
    $lua = Read-Entry $zip "text.lua"
    if ($lua -notmatch '(?ms)^Text\.LANGS = \{\r?\n(.*?)^\}') { throw "text.lua has no 'Text.LANGS = {' table, which tools\release\common.ps1 reads" }
    $block = $Matches[1]
    $langs = @{}
    foreach ($m in [regex]::Matches($block, '(?m)^\s*(\w+)\s*=\s*\{[^}]*?\bfont\s*=\s*"(\w+)"')) { $langs[$m.Groups[1].Value] = $m.Groups[2].Value }
    if ($langs.Count -eq 0) { throw "tools\release\common.ps1 read no language from text.lua's Text.LANGS" }
    return $langs
}

# Where the game's code switches text shaping on (text.lua leaves it off: Text.lang
# is nil until something calls Text.setLanguage with a code): "file:line" of each
# call or assignment outside text.lua (wrap the call in @() for a list). say.lua's
# Say.setLanguage is the game's way in (it hands text.lua the language), so
# say.lua's own call to Text.setLanguage does not count. A call of Say.setLanguage
# (or require("say").setLanguage) counts when it names a shaped language of
# Text.LANGS outright (Say.setLanguage("hi")); one that passes a value (the
# settings' LANGUAGE row, the saved choice) can only reach a language whose
# lang\<code>.lua is in the build (Lang.setLanguage refuses any other), which
# shaping.ps1 counts as offered. A reading of the source, comments left out; it
# does not follow an alias of the module. langs: Get-ShapingLangs's table (read
# from the .love when not given).
function Get-ShapingSwitchHits($zip, $langs) {
    if (-not $langs) { $langs = Get-ShapingLangs $zip }
    $hits = @()
    foreach ($e in $zip.Entries) {
        if ($e.FullName -notlike "*.lua" -or $e.FullName -eq "text.lua" -or $e.FullName -eq "say.lua") { continue }
        $n = 0
        foreach ($line in ((Read-Entry $zip $e.FullName) -split "\r?\n")) {
            $n++
            $code = $line -replace '--.*$', ''
            $hit = ($code -cmatch '(\bText|require\(\s*["'']text["'']\s*\))\s*\.\s*setLanguage\s*\(' -or $code -cmatch '\bText\s*\.\s*lang\s*=[^=]')
            foreach ($m in [regex]::Matches($code, '(\bSay|require\(\s*["'']say["'']\s*\))\s*\.\s*setLanguage\s*\(\s*(?:"(\w+)"|''(\w+)'')')) {
                if ($langs.ContainsKey($m.Groups[2].Value + $m.Groups[3].Value)) { $hit = $true }
            }
            if ($hit) { $hits += "$($e.FullName):$n" }
        }
    }
    return $hits
}

# The CJK fonts say.lua draws with (Say.CJK_FONTS), as paths in the .love.
# Throws when it reads none, so a say.lua laid out differently can never make
# the check pass by finding nothing.
function Get-CjkFonts($zip) {
    $lua = Read-Entry $zip "say.lua"
    if ($lua -notmatch '(?ms)^Say\.CJK_FONTS = \{\r?\n(.*?)^\}') { throw "say.lua has no 'Say.CJK_FONTS = {' table, which tools\release\common.ps1 reads" }
    $paths = @([regex]::Matches($Matches[1], '"(assets/fonts/[^"]+)"') | ForEach-Object { $_.Groups[1].Value })
    if ($paths.Count -eq 0) { throw "tools\release\common.ps1 read no font from say.lua's Say.CJK_FONTS" }
    return $paths
}

# A .love entry's SHA-256, lower case.
function Get-EntryHash($zip, $name) {
    $e = $zip.GetEntry($name)
    if (-not $e) { return $null }
    $in = $e.Open()
    $sha = [Security.Cryptography.SHA256]::Create()
    try { return ([BitConverter]::ToString($sha.ComputeHash($in))).Replace("-", "").ToLower() }
    finally { $in.Dispose(); $sha.Dispose() }
}

# The licence files THIRD-PARTY-NOTICES.txt names (licenses\<name>.txt), once each.
function Get-NoticeLicences($notices) {
    $names = @()
    foreach ($m in [regex]::Matches($notices, 'licenses\\([A-Za-z0-9._-]+\.txt)')) {
        if ($names -notcontains $m.Groups[1].Value) { $names += $m.Groups[1].Value }
    }
    return $names
}
