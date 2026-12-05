-- Reef Reaper audio build tool (runs on the bundled LOVE, no other deps).
--
--   lovec.exe audio\tool sfx                 build assets/sfx/*.wav from audio/sfx.lua
--   lovec.exe audio\tool music <render.wav> [name] [bpm]
--                                            cut assets/music/<name>.wav (default
--                                            shallows at 126 BPM) from a 64-cycle
--                                            Strudel export (see audio/AUDIO.md)
--   lovec.exe audio\tool pulse <name>        the light-sync map of a music loop:
--                                            assets/music/<name>.pulse.lua
--   lovec.exe audio\tool decode <in> <out>   decode any OGG/WAV/MP3 to 16-bit WAV
--   lovec.exe audio\tool stem <render.wav> <name> <song> <libsndfile.dll>
--                                            a boss layer from an LMMS render:
--                                            assets/music/boss/<name>.ogg, as long
--                                            as the song's loop (see audio/AUDIO.md)
--
-- Exit code 0 on success, 1 on any error.

local RATE = 44100

-- Paths ----------------------------------------------------------------------
local function repoRoot()
    local src = love.filesystem.getSource():gsub("[/\\]+$", "")
    return (src:match("^(.*)[/\\]audio[/\\]tool$")) or error("run as: lovec.exe audio\\tool ...")
end

local function readFile(path)
    local f = io.open(path, "rb")
    if not f then error("cannot read " .. path, 0) end
    local s = f:read("*a"); f:close()
    return s
end

local function writeFile(path, s)
    local f = io.open(path, "wb")
    if not f then error("cannot write " .. path, 0) end
    f:write(s); f:close()
end

-- Decoding and WAV writing ---------------------------------------------------
local function decode(path)
    local bytes = readFile(path)
    local fd = love.filesystem.newFileData(bytes, path:match("[^/\\]+$"))
    return love.sound.newSoundData(fd)
end

-- SoundData -> array of mono floats at RATE (linear resample if needed).
local function toMono(sd)
    local n, ch, rate = sd:getSampleCount(), sd:getChannelCount(), sd:getSampleRate()
    local raw = {}
    for i = 0, n - 1 do
        local v = 0
        for c = 1, ch do v = v + sd:getSample(i, c) end
        raw[i + 1] = v / ch
    end
    if rate == RATE then return raw end
    local out, ratio = {}, rate / RATE
    local m = math.floor(n / ratio)
    for i = 1, m do
        local p = (i - 1) * ratio + 1
        local a = math.floor(p)
        local t = p - a
        out[i] = (raw[a] or 0) * (1 - t) + (raw[a + 1] or raw[a] or 0) * t
    end
    return out
end

local function u16(n) return string.char(n % 256, math.floor(n / 256) % 256) end
local function u32(n)
    return string.char(n % 256, math.floor(n / 256) % 256,
        math.floor(n / 65536) % 256, math.floor(n / 16777216) % 256)
end

local function wavHeader(channels, rate, dataBytes)
    return "RIFF" .. u32(36 + dataBytes) .. "WAVE"
        .. "fmt " .. u32(16) .. u16(1) .. u16(channels) .. u32(rate)
        .. u32(rate * channels * 2) .. u16(channels * 2) .. u16(16)
        .. "data" .. u32(dataBytes)
end

-- Write a 16-bit WAV from a SoundData (its raw bytes are little-endian PCM).
local function writeSoundData(path, sd)
    assert(sd:getBitDepth() == 16, "expected 16-bit SoundData")
    local data = sd:getString()
    writeFile(path, wavHeader(sd:getChannelCount(), sd:getSampleRate(), #data) .. data)
end

local function writeMono(path, samples)
    local sd = love.sound.newSoundData(math.max(1, #samples), RATE, 16, 1)
    for i = 1, #samples do
        local v = samples[i]
        if v > 1 then v = 1 elseif v < -1 then v = -1 end
        sd:setSample(i - 1, v)
    end
    writeSoundData(path, sd)
end

-- DSP on mono float arrays -----------------------------------------------------
local function db(x) return 10 ^ (x / 20) end

local function trim(s, from, to)
    local a = math.max(1, math.floor((from or 0) * RATE) + 1)
    local b = to and math.min(#s, math.floor(to * RATE)) or #s
    local out = {}
    for i = a, b do out[#out + 1] = s[i] end
    return out
end

-- Playback-rate pitch shift (like a tape speed change): factor 0.9 = lower and longer.
local function repitch(s, factor)
    if not factor or factor == 1 then return s end
    local out, n = {}, #s
    local m = math.floor(n / factor)
    for i = 1, m do
        local p = (i - 1) * factor + 1
        local a = math.floor(p)
        local t = p - a
        out[i] = (s[a] or 0) * (1 - t) + (s[a + 1] or 0) * t
    end
    return out
end

-- RBJ biquad, applied in place. kind = "lowpass" | "highpass".
local function biquad(s, kind, freq, q)
    q = q or 0.707
    local w0 = 2 * math.pi * freq / RATE
    local cw, alpha = math.cos(w0), math.sin(w0) / (2 * q)
    local b0, b1, b2
    if kind == "lowpass" then
        b0, b1, b2 = (1 - cw) / 2, 1 - cw, (1 - cw) / 2
    else
        b0, b1, b2 = (1 + cw) / 2, -(1 + cw), (1 + cw) / 2
    end
    local a0, a1, a2 = 1 + alpha, -2 * cw, 1 - alpha
    b0, b1, b2, a1, a2 = b0 / a0, b1 / a0, b2 / a0, a1 / a0, a2 / a0
    local x1, x2, y1, y2 = 0, 0, 0, 0
    for i = 1, #s do
        local x = s[i]
        local y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
        x2, x1, y2, y1 = x1, x, y1, y
        s[i] = y
    end
    return s
end

-- Small Schroeder reverb (4 combs + 2 allpasses). Appends `tail` seconds so
-- the reverb can ring out; mix is the wet level.
local function reverb(s, mix, size, tail)
    local out = {}
    local n = #s + math.floor((tail or 0.6) * RATE)
    for i = 1, n do out[i] = s[i] or 0 end
    local wet = {}
    for i = 1, n do wet[i] = 0 end
    local combs = { 1116, 1188, 1277, 1356 }
    local fb = 0.70 + 0.25 * (size or 0.5)
    for _, len in ipairs(combs) do
        local buf, idx, damp = {}, 1, 0
        for k = 1, len do buf[k] = 0 end
        for i = 1, n do
            local y = buf[idx]
            damp = y * 0.6 + damp * 0.4              -- darkens the tail (underwater)
            buf[idx] = out[i] + damp * fb
            idx = idx % len + 1
            wet[i] = wet[i] + y * 0.25
        end
    end
    for _, len in ipairs({ 556, 441 }) do
        local buf, idx = {}, 1
        for k = 1, len do buf[k] = 0 end
        for i = 1, n do
            local b = buf[idx]
            local y = -wet[i] + b
            buf[idx] = wet[i] + b * 0.5
            idx = idx % len + 1
            wet[i] = y
        end
    end
    for i = 1, n do out[i] = out[i] + wet[i] * mix end
    return out
end

local function fades(s, fin, fout)
    local n = #s
    local a = math.floor((fin or 0) * RATE)
    for i = 1, math.min(a, n) do s[i] = s[i] * (i - 1) / a end
    local b = math.floor((fout or 0) * RATE)
    for k = 0, math.min(b, n) - 1 do
        local t = k / b
        s[n - k] = s[n - k] * t * t                  -- ease-out to silence
    end
    return s
end

local function peak(s)
    local p = 0
    for i = 1, #s do
        local v = math.abs(s[i])
        if v > p then p = v end
    end
    return p
end

local function normalize(s, targetDb)
    local p = peak(s)
    if p <= 0 then return s end
    local g = db(targetDb) / p
    for i = 1, #s do s[i] = s[i] * g end
    return s
end

-- Remove leading near-silence so every effect starts on its attack.
local function trimSilence(s, thresholdDb)
    local th = db(thresholdDb or -50) * peak(s)
    local a = 1
    while a < #s and math.abs(s[a]) < th do a = a + 1 end
    if a == 1 then return s end
    local out = {}
    for i = a, #s do out[#out + 1] = s[i] end
    return out
end

-- Recipes -----------------------------------------------------------------------
-- Synthesised layers (layer.synth instead of layer.src), for sounds no CC0
-- sample covers. Deterministic, so a rebuild gives the same file.
--   bell   { freq, length, decay }: inharmonic partials, the high ones dying
--          first, after a 4 ms strike
--   growl  { from, to, length, rasp, bits }: an 8-bit growl. A narrow pulse
--          wave falls from `from` to `to` Hz, chopped by a `rasp` Hz flutter
--          with a little breath noise, then crushed to `bits` bits.
-- (2026-12-01, the first batch of sounds: research/sound-design.md)
--   sweep  { from, to, length, wave, curve, attack, release, vib, trem }: a
--          tone gliding from `from` to `to` Hz (exponentially; curve > 1
--          holds it low longer, < 1 rises early), wave "sine", "tri" or
--          "saw"; vib { rate, depth } wobbles its pitch, trem { rate, depth }
--          its level. Whines, rises, glints.
--   zap    { length, density, buzz, rise, seed }: electricity. Snaps of
--          noise (2 to 14 ms) at `density` a second (rise 0..1: thinner at
--          the start, `density` by the end), over an optional flickering
--          `buzz` Hz saw. Crackle, sizzle, a discharge.
--   thump  { from, to, length }: a body hit, a sine falling from `from` to
--          `to` Hz, dying fast.
--   noise  { length, attack, seed, trem }: white noise rising over `attack` s
--          and dying away after (filter it with the layer's lowpass/highpass):
--          rumbles, whooshes, hiss. trem { rate, depth } pulses its level
--          (a rattle, a swirl).
-- (2026-12-05, the new fish's sounds)
--   bubble { length, rate, rise, from, to, climb, glide, size, seed }: a
--          stream of bubbles, `rate` a second (rise 0..1: sparse at the start,
--          `rate` by the end). Each is a sine blip of 20 to 60 ms (times
--          `size`) gliding up `glide` octaves (default 1), its pitch picked
--          between `from` and `to` Hz and raised by `climb` x (0..) by the end.
local BELL = { { 1, 1, 1 }, { 2.0, 0.55, 0.7 }, { 2.76, 0.35, 0.5 }, { 5.4, 0.18, 0.3 }, { 8.93, 0.08, 0.2 } }

local function synth(o)
    local n = math.floor((o.length or 1) * RATE)
    local s = {}
    if o.kind == "bell" then
        local decay = o.decay or 0.6
        for i = 1, n do
            local t = (i - 1) / RATE
            local v = 0
            for _, p in ipairs(BELL) do
                v = v + p[2] * math.sin(2 * math.pi * o.freq * p[1] * t) * math.exp(-t / (decay * p[3]))
            end
            s[i] = v * math.min(1, t / 0.004)
        end
    elseif o.kind == "growl" then
        local phase, seed = 0, 12345
        local half = 2 ^ ((o.bits or 4) - 1)
        for i = 1, n do
            local t = (i - 1) / RATE
            local p = (i - 1) / n
            local f = (o.from + (o.to - o.from) * p) * (1 + 0.06 * math.sin(2 * math.pi * 7 * t))
            phase = (phase + f / RATE) % 1
            local pulse = (phase < 0.3) and 1 or -1
            local flutter = (math.floor(t * (o.rasp or 28) * 2) % 2 == 0) and 1 or 0.35
            seed = (seed * 1103515245 + 12345) % 2147483648
            local breath = (seed / 1073741824 - 1) * 0.25
            local env = math.min(1, t / 0.015) * (1 - p) ^ 0.7
            local v = (pulse * 0.75 + breath) * flutter * env
            s[i] = math.floor(v * half + 0.5) / half
        end
    elseif o.kind == "sweep" then
        local phase = 0
        local a, r = o.attack or 0.01, o.release or 0.05
        local L = o.length or 1
        for i = 1, n do
            local t = (i - 1) / RATE
            local p = (i - 1) / n
            local f = o.from * (o.to / o.from) ^ (p ^ (o.curve or 1))
            if o.vib then f = f * (1 + o.vib[2] * math.sin(2 * math.pi * o.vib[1] * t)) end
            phase = (phase + f / RATE) % 1
            local v
            if o.wave == "saw" then v = 2 * phase - 1
            elseif o.wave == "tri" then v = 1 - 4 * math.abs(phase - 0.5)
            else v = math.sin(2 * math.pi * phase) end
            local env = math.min(1, t / a) * math.min(1, math.max(0, L - t) / r)
            if o.trem then env = env * (1 - o.trem[2] * (0.5 + 0.5 * math.sin(2 * math.pi * o.trem[1] * t))) end
            s[i] = v * env
        end
    elseif o.kind == "zap" then
        local seed = o.seed or 4242
        local function rnd()
            seed = (seed * 1103515245 + 12345) % 2147483648
            return seed / 2147483648
        end
        for i = 1, n do s[i] = 0 end
        -- the snaps
        local t = 0
        local L = o.length or 1
        while t < L do
            local p = t / L
            local dens = (o.density or 40) * ((o.rise and (1 - o.rise) + o.rise * p) or 1)
            -- (at least a tenth of `density`: rise 1 starts at none, and the first
            -- gap used to jump past the end, leaving the layer silent)
            t = t + (0.3 + 1.4 * rnd()) / math.max(1, dens, (o.density or 40) * 0.1)
            local len = math.floor((0.002 + 0.012 * rnd()) * RATE)
            local amp = 0.35 + 0.65 * rnd()
            local at = math.floor(t * RATE)
            for k = 1, len do
                local j = at + k
                if j >= 1 and j <= n then
                    local e = (1 - (k - 1) / len) ^ 2
                    s[j] = s[j] + (rnd() * 2 - 1) * amp * e
                end
            end
        end
        -- the buzz, flickering
        if o.buzz then
            local phase, level, nextAt = 0, 1, 0
            for i = 1, n do
                local tt = (i - 1) / RATE
                if tt >= nextAt then level, nextAt = 0.15 + 0.85 * rnd(), tt + 0.01 + 0.02 * rnd() end
                phase = (phase + o.buzz / RATE) % 1
                s[i] = s[i] + (2 * phase - 1) * 0.45 * level
            end
        end
        for i = 1, n do
            local tt = (i - 1) / RATE
            s[i] = s[i] * math.min(1, tt / 0.004) * math.min(1, (L - tt) / 0.02)
        end
    elseif o.kind == "thump" then
        local phase = 0
        local L = o.length or 0.25
        for i = 1, n do
            local t = (i - 1) / RATE
            local p = (i - 1) / n
            local f = o.from + (o.to - o.from) * p ^ 0.5
            phase = (phase + f / RATE) % 1
            s[i] = math.sin(2 * math.pi * phase) * math.min(1, t / 0.002) * math.exp(-t / (L * 0.3))
        end
    elseif o.kind == "noise" then
        local seed = o.seed or 777
        local a = o.attack or 0.005
        local L = o.length or 0.5
        for i = 1, n do
            local t = (i - 1) / RATE
            seed = (seed * 1103515245 + 12345) % 2147483648
            local v = seed / 1073741824 - 1
            local env = (t < a) and (t / a) or math.max(0, 1 - (t - a) / math.max(1e-3, L - a)) ^ 2
            if o.trem then env = env * (1 - o.trem[2] * (0.5 + 0.5 * math.sin(2 * math.pi * o.trem[1] * t))) end
            s[i] = v * env
        end
    elseif o.kind == "bubble" then
        local seed = o.seed or 999
        local function rnd()
            seed = (seed * 1103515245 + 12345) % 2147483648
            return seed / 2147483648
        end
        for i = 1, n do s[i] = 0 end
        local L, rate, rise = o.length or 1, o.rate or 20, o.rise or 0
        local t = 0
        while true do
            local dens = rate * ((1 - rise) + rise * t / L)
            t = t + (0.3 + 1.4 * rnd()) / math.max(1, dens, rate * 0.1)
            if t >= L then break end
            local f0 = (o.from + (o.to - o.from) * rnd()) * (1 + (o.climb or 0) * t / L)
            local m = math.floor((0.02 + 0.04 * rnd()) * (o.size or 1) * RATE)
            local amp = 0.4 + 0.6 * rnd()
            local at, phase = math.floor(t * RATE), 0
            for k = 1, m do
                local j = at + k
                if j > n then break end
                local q = (k - 1) / m
                phase = (phase + f0 * 2 ^ ((o.glide or 1) * q) / RATE) % 1
                s[j] = s[j] + math.sin(2 * math.pi * phase) * amp * math.min(1, k / (0.002 * RATE)) * math.exp(-4 * q)
            end
        end
    else
        error("unknown synth kind " .. tostring(o.kind))
    end
    return s
end

local function renderLayer(root, layer)
    local s
    if layer.synth then
        s = synth(layer.synth)
    else
        s = trimSilence(toMono(decode(root .. "/audio/src/" .. layer.src)), -50)
    end
    if layer.trim then s = trim(s, layer.trim[1], layer.trim[2]) end
    s = repitch(s, layer.pitch)
    if layer.highpass then biquad(s, "highpass", layer.highpass) end
    if layer.lowpass then
        biquad(s, "lowpass", layer.lowpass)
        biquad(s, "lowpass", layer.lowpass)          -- two passes: 24 dB/octave
    end
    normalize(s, 0)
    local g = db(layer.gain or 0)
    for i = 1, #s do s[i] = s[i] * g end
    return s
end

local function buildSfx(root, name, r)
    local mix = {}
    for _, layer in ipairs(r.layers) do
        local s = renderLayer(root, layer)
        local off = math.floor((layer.offset or 0) * RATE)
        for i = 1, #s do mix[off + i] = (mix[off + i] or 0) + s[i] end
    end
    for i = 1, #mix do mix[i] = mix[i] or 0 end
    if r.maxLength then mix = trim(mix, 0, r.maxLength) end
    if r.loop then
        -- Seamless loop: drop the first X seconds and crossfade them into the
        -- end, so the last sample flows straight into the first.
        local x = math.floor(r.loop * RATE)
        local n = #mix - x
        assert(n > x, "loop crossfade longer than half the sound")
        local out = {}
        for k = 1, n do
            local v = mix[x + k]
            local j = k - (n - x)
            if j > 0 then
                local t = j / x
                v = v * (1 - t) + mix[j] * t
            end
            out[k] = v
        end
        mix = out
    else
        if r.reverb then mix = reverb(mix, r.reverb.mix, r.reverb.size, r.reverb.tail) end
        fades(mix, r.fadeIn or 0.002, r.fadeOut or 0.04)
    end
    normalize(mix, r.level or -6)
    writeMono(root .. "/assets/sfx/" .. name .. ".wav", mix)
    return #mix / RATE
end

local function cmdSfx(root)
    local recipes = assert(loadfile(root .. "/audio/sfx.lua"))()
    local names = {}
    for name in pairs(recipes) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do
        local seconds = buildSfx(root, name, recipes[name])
        print(string.format("sfx  %-12s %5.2fs  level %d dB", name, seconds, recipes[name].level or -6))
    end
    print(string.format("built %d sound effects in assets/sfx", #names))
end

-- Music loop: keep cycles [loopFrom, loopTo) of the render and crossfade the
-- last `xfade` seconds with the audio just before loopFrom, so the end flows
-- into the start exactly as it did in the render.
local function cmdMusic(root, renderPath, outName, bpm)
    local cps = (tonumber(bpm) or 126) / 60 / 4
    local loopFrom, loopTo, xfade = 32, 64, 0.06
    local sd = decode(renderPath)
    local rate, ch, count = sd:getSampleRate(), sd:getChannelCount(), sd:getSampleCount()
    local path = root .. "/assets/music/" .. (outName or "shallows") .. ".wav"
    local a = math.floor(loopFrom / cps * rate + 0.5)
    local len = math.floor(loopTo / cps * rate + 0.5) - a
    -- A loop already built keeps its length when it is within a few samples
    -- of 32 cycles: its boss layers (audio/tool stem) were cut to it, and a
    -- render's rounding must not put them a sample out of step.
    local old = io.open(path, "rb")
    if old then
        local head = old:read(44) or ""; old:close()
        local bytes = #head == 44 and head:sub(1, 4) == "RIFF" and
            head:byte(41) + head:byte(42) * 256 + head:byte(43) * 65536 + head:byte(44) * 16777216
        local frames = bytes and bytes / (2 * ch)
        if frames and math.abs(frames - len) <= 64 then len = frames end
    end
    local xf = math.floor(xfade * rate)
    -- Strudel rounds its render length, so it can end a sample or two early:
    -- those last samples come from the crossfade's target alone.
    assert(count >= a + len - 64, "render is shorter than " .. loopTo .. " cycles")
    local out = love.sound.newSoundData(len, rate, 16, ch)
    for i = 0, len - 1 do
        for c = 1, ch do
            local v = (a + i < count) and sd:getSample(a + i, c)
            local k = i - (len - xf)
            if k >= 0 then
                local t = k / xf                     -- 0 -> 1 across the fade
                local pre = sd:getSample(a - xf + k, c)
                v = v and (v * (1 - t) + pre * t) or pre
            end
            out:setSample(i, c, v)
        end
    end
    writeSoundData(path, out)
    print(string.format("music  %s  %d frames (%.2fs)  %d Hz  %d ch", path, len, len / rate, rate, ch))
end

-- The light-sync map of a music loop: assets/music/<name>.wav ->
-- <name>.pulse.lua, which the game's lights follow (the user's idea,
-- 2026-11-29: the enemies' bioluminescence in sync with whatever track plays).
-- PULSE_RATE frames a second; per frame, one base-36 digit (0..35) for each of
--   beat   kicks: low-band (< 150 Hz) onsets, a flash fading in 0.12 s
--   glow   the music's body (300-3000 Hz loudness), smoothed: sections breathe
--   spark  hats and sparkle: high-band (> 5 kHz) onsets, fading in 0.06 s
-- The loop wraps, so onsets and fades carry across its seam.
local PULSE_RATE = 60
local DIGITS = "0123456789abcdefghijklmnopqrstuvwxyz"

local function cmdPulse(root, name)
    local mono = toMono(decode(root .. "/assets/music/" .. name .. ".wav"))
    local hop = math.floor(RATE / PULSE_RATE + 0.5)
    local frames = math.floor(#mono / hop)
    -- Per-frame RMS of the samples through the given filters.
    local function band(filters)
        local s = {}
        for i = 1, #mono do s[i] = mono[i] end
        for _, f in ipairs(filters) do biquad(s, f[1], f[2], 0.707) end
        local e = {}
        for f = 1, frames do
            local sum = 0
            for i = (f - 1) * hop + 1, f * hop do sum = sum + s[i] * s[i] end
            e[f] = math.sqrt(sum / hop)
        end
        return e
    end
    -- The value a share q of the way up the sorted values.
    local function pct(list, q)
        local c = {}
        for i, v in ipairs(list) do c[i] = v end
        table.sort(c)
        return math.max(c[math.max(1, math.floor(#c * q))], 1e-9)
    end
    -- Onsets (rises in energy, wrapping round), normalised, held as fading flashes.
    local function flashes(e, tau)
        local flux = {}
        for f = 1, frames do flux[f] = math.max(0, e[f] - e[(f - 2) % frames + 1]) end
        local top = pct(flux, 0.98)
        local decay = math.exp(-1 / (PULSE_RATE * tau))
        local out, env = {}, 0
        for pass = 1, 2 do                                  -- twice round: the seam is warm
            for f = 1, frames do
                env = math.max(math.min(1, flux[f] / top), env * decay)
                if pass == 2 then out[f] = env end
            end
        end
        return out
    end
    local function smooth(e, tau)
        local top = pct(e, 0.95)
        local k = 1 - math.exp(-1 / (PULSE_RATE * tau))
        local out, y = {}, 0
        for pass = 1, 2 do
            for f = 1, frames do
                y = y + k * (math.min(1, e[f] / top) - y)
                if pass == 2 then out[f] = y end
            end
        end
        return out
    end
    local function digits(list)
        local t = {}
        for f = 1, frames do
            local d = math.floor(math.max(0, math.min(1, list[f])) * 35 + 0.5)
            t[f] = DIGITS:sub(d + 1, d + 1)
        end
        return table.concat(t)
    end
    local beat = flashes(band({ { "lowpass", 150 } }), 0.12)
    local glow = smooth(band({ { "highpass", 300 }, { "lowpass", 3000 } }), 0.15)
    local spark = flashes(band({ { "highpass", 5000 } }), 0.06)
    local out = root .. "/assets/music/" .. name .. ".pulse.lua"
    writeFile(out, ("-- Generated by: lovec.exe audio\\tool pulse %s (do not edit).\n"
        .. "-- %d frames a second; one base-36 digit (0..35) per frame per channel.\n"
        .. "return { rate = %d,\n  beat = %q,\n  glow = %q,\n  spark = %q }\n"):format(
        name, PULSE_RATE, PULSE_RATE, digits(beat), digits(glow), digits(spark)))
    print(("pulse  %s  %d frames (%.2fs) -> %s"):format(name, frames, frames / PULSE_RATE, out))
end

-- Boss layers (audio/music/boss/<song>_<boss>.mmp, made in LMMS; see
-- audio/AUDIO.md): an LMMS render of the 32 bars plus a tail becomes
-- assets/music/boss/<song>_<boss>.ogg, exactly as long as the song's loop
-- (assets/music/<song>.wav) so the game can stream the two in step.
--   * The tail past the loop is folded back onto its start: what the loop's
--     opening hears from the end of the pass before.
--   * Its loudness is set to STEM_RMS (RMS above 100 Hz, dBFS, as the songs
--     are measured), held under STEM_PEAK, so every layer starts level and
--     sound.lua sets the mix.
--   * Ogg Vorbis keeps 15 layers small; LOVE has no encoder, so this uses
--     the libsndfile that comes with LMMS (its path is the last argument).
local STEM_RMS, STEM_PEAK, STEM_QUALITY = -22, -1, 0.5

local function encodeOgg(dll, path, frames, channels, rate, samples)
    local ffi = require("ffi")
    pcall(ffi.cdef, [[
        typedef struct { int64_t frames; int samplerate; int channels; int format; int sections; int seekable; } RR_SF_INFO;
        typedef struct RR_SNDFILE RR_SNDFILE;
        RR_SNDFILE* sf_open(const char *path, int mode, RR_SF_INFO *info);
        int64_t sf_writef_float(RR_SNDFILE *f, const float *ptr, int64_t frames);
        int sf_command(RR_SNDFILE *f, int cmd, void *data, int size);
        int sf_close(RR_SNDFILE *f);
        const char* sf_strerror(RR_SNDFILE *f);
        int SetDllDirectoryA(const char *path);
    ]])
    -- Its codecs (libogg, libvorbis) sit beside it.
    ffi.C.SetDllDirectoryA((dll:gsub("[/\\][^/\\]+$", "")))
    local sf = ffi.load(dll)
    local SFM_WRITE, SF_FORMAT_OGG, SF_FORMAT_VORBIS, SFC_SET_VBR_ENCODING_QUALITY = 0x20, 0x200000, 0x0060, 0x1300
    local info = ffi.new("RR_SF_INFO")
    info.samplerate, info.channels, info.format = rate, channels, SF_FORMAT_OGG + SF_FORMAT_VORBIS
    local f = sf.sf_open(path, SFM_WRITE, info)
    if f == nil then error("libsndfile cannot write " .. path .. ": " .. ffi.string(sf.sf_strerror(nil)), 0) end
    local q = ffi.new("double[1]", STEM_QUALITY)
    sf.sf_command(f, SFC_SET_VBR_ENCODING_QUALITY, q, ffi.sizeof("double"))
    -- In blocks: one call with the whole loop overflows the encoder's stack.
    local written, BLOCK = 0, 4096
    while written < frames do
        local n = math.min(BLOCK, frames - written)
        local w = tonumber(sf.sf_writef_float(f, samples + written * channels, n))
        if w ~= n then break end
        written = written + n
    end
    sf.sf_close(f)
    assert(written == frames, "libsndfile wrote " .. written .. " of " .. frames .. " frames")
end

local function cmdStem(root, renderPath, name, song, dll)
    local base = decode(root .. "/assets/music/" .. song .. ".wav")
    local len = base:getSampleCount()
    local sd = decode(renderPath)
    local rate, ch = sd:getSampleRate(), sd:getChannelCount()
    assert(rate == base:getSampleRate(), "render rate " .. rate .. " is not the song's")
    assert(sd:getSampleCount() >= len, "render is shorter than the song's loop")
    local n = sd:getSampleCount()
    local ffi = require("ffi")
    local buf = ffi.new("float[?]", len * ch)
    local mono, peak = {}, 0
    for i = 0, len - 1 do
        local m = 0
        for c = 1, ch do
            local v, j = 0, i
            while j < n do v = v + sd:getSample(j, c); j = j + len end
            buf[i * ch + c - 1] = v
            m = m + v / ch
            if math.abs(v) > peak then peak = math.abs(v) end
        end
        mono[i + 1] = m
    end
    -- Loudness as the songs' gains measure it (sound.lua TRACKS): RMS above 100 Hz.
    biquad(mono, "highpass", 100)
    local sum = 0
    for i = 1, len do sum = sum + mono[i] * mono[i] end
    local rms = math.sqrt(sum / len)
    assert(rms > 0, "the render is silent")
    local gain = math.min(db(STEM_RMS) / rms, db(STEM_PEAK) / peak)
    for i = 0, len * ch - 1 do buf[i] = buf[i] * gain end
    local out = root .. "/assets/music/boss/" .. name .. ".ogg"
    encodeOgg(dll, out, len, ch, rate, buf)
    print(string.format("stem  %s  %d frames (%.2fs, %s's loop)  rms>100Hz %.1f dBFS  peak %.1f dBFS",
        out, len, len / rate, song, 20 * math.log10(rms * gain), 20 * math.log10(peak * gain)))
end

local function cmdDecode(inPath, outPath)
    writeSoundData(outPath, (function()
        local sd = decode(inPath)
        if sd:getBitDepth() == 16 then return sd end
        local c = love.sound.newSoundData(sd:getSampleCount(), sd:getSampleRate(), 16, sd:getChannelCount())
        for i = 0, sd:getSampleCount() - 1 do
            for k = 1, sd:getChannelCount() do c:setSample(i, k, sd:getSample(i, k)) end
        end
        return c
    end)())
end

function love.load(args)
    local ok, err = pcall(function()
        local cmd = args[1]
        if cmd == "sfx" then
            cmdSfx(repoRoot())
        elseif cmd == "music" then
            cmdMusic(repoRoot(), assert(args[2], "music needs the render path"), args[3], args[4])
        elseif cmd == "pulse" then
            cmdPulse(repoRoot(), assert(args[2], "pulse needs a song name"))
        elseif cmd == "decode" then
            cmdDecode(assert(args[2]), assert(args[3]))
        elseif cmd == "stem" then
            cmdStem(repoRoot(), assert(args[2], "stem needs the render path"), assert(args[3], "stem needs a name"),
                assert(args[4], "stem needs the song it layers"), assert(args[5], "stem needs LMMS's libsndfile-1.dll"))
        else
            error("usage: lovec.exe audio\\tool sfx | music <render.wav> [name] [bpm] | pulse <name> | decode <in> <out>"
                .. " | stem <render.wav> <name> <song> <libsndfile.dll>", 0)
        end
    end)
    if not ok then print("ERROR: " .. tostring(err)) end
    io.stdout:flush()
    love.event.quit(ok and 0 or 1)
end
