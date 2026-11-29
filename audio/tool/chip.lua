-- Reef Reaper chiptune renderer (audio tool). Renders a song table (see
-- audio/music/*.chip.lua) to stereo float buffers. NES-flavoured voices:
-- band-limited pulses (PolyBLEP) with a duty, a 32-step triangle, LFSR noise
-- drums and a pitch-swept kick. Deterministic: a song renders the same file
-- every time.
--
-- Two buses: the music (notes, with a ping-pong echo send) and the drums.
-- The music ducks under every kick (sidechain pump), then both are glued by
-- a soft clip and a gentle top cut.
--
-- Seamless loop: the song is rendered twice back to back and the second pass
-- kept, so its opening already carries the first pass's ringing notes and
-- echo, exactly as when the game loops it.

local ffi = require("ffi")
local bit = require("bit")

local Chip = {}
local RATE = 44100

-- Notes ------------------------------------------------------------------------
local LETTER = { c = 0, d = 2, e = 4, f = 5, g = 7, a = 9, b = 11 }

-- "d5", "f#6", "bb5" -> MIDI note number (C4 = 60).
function Chip.midi(name)
    local l, acc, oct = name:match("^(%a)([#b]?)(%-?%d)$")
    assert(l and LETTER[l:lower()], "bad note " .. tostring(name))
    local n = LETTER[l:lower()] + ((acc == "#") and 1 or (acc == "b") and -1 or 0)
    return 12 * (tonumber(oct) + 1) + n
end

local function hz(m) return 440 * 2 ^ ((m - 69) / 12) end

-- "d5/2 r/2 a5/4" -> { { note = 74, len = 2 }, { len = 2 }, ... } (len in steps).
function Chip.parse(line)
    local out = {}
    for tok in (line or ""):gmatch("%S+") do
        local n, len = tok:match("^([^/]+)/(%d+)$")
        assert(n, "bad token " .. tok)
        out[#out + 1] = { note = (n ~= "r") and Chip.midi(n) or nil, len = tonumber(len) }
    end
    return out
end

-- Chords: root (MIDI, octave 3) and intervals.
local QUALITY = { [""] = { 0, 4, 7 }, m = { 0, 3, 7 }, ["7"] = { 0, 4, 7, 10 }, m7 = { 0, 3, 7, 10 },
    sus4 = { 0, 5, 7 } }
function Chip.chord(name, transpose)
    local root, q = name:match("^([A-G][#b]?)(.*)$")
    assert(root and QUALITY[q], "bad chord " .. tostring(name))
    return { root = Chip.midi(root:lower() .. "3") + (transpose or 0), iv = QUALITY[q] }
end

-- Oscillators --------------------------------------------------------------------
local function polyblep(t, dt)
    if t < dt then
        t = t / dt
        return t + t - t * t - 1
    elseif t > 1 - dt then
        t = (t - 1) / dt
        return t * t + t + t + 1
    end
    return 0
end

-- A band-limited pulse at phase p (0..1), duty d, phase step dt; DC removed.
local function pulse(p, d, dt)
    local v = (p < d) and 1 or -1
    v = v + polyblep(p, dt)
    local q = p - d
    if q < 0 then q = q + 1 end
    v = v - polyblep(q, dt)
    return v - (2 * d - 1)
end

-- The NES triangle: 32 steps up and down, -1..1.
local function tri(p)
    local s = math.floor(p * 32) % 32
    local v = (s < 16) and (15 - s) or (s - 16)
    return v / 7.5 - 1
end

-- A 15-bit LFSR clocked at `clock` Hz; short mode taps bit 6 (metallic).
local function lfsr(seed)
    local reg, phase, out = seed or 1, 0, 1
    return function(clock, short)
        phase = phase + clock / RATE
        while phase >= 1 do
            phase = phase - 1
            local fb = bit.bxor(bit.band(reg, 1), bit.band(bit.rshift(reg, short and 6 or 1), 1))
            reg = bit.bor(bit.rshift(reg, 1), bit.lshift(fb, 14))
            out = (bit.band(reg, 1) == 1) and 1 or -1
        end
        return out
    end
end

local function buffer(n) return ffi.new("float[?]", n) end

-- Notes into the music bus ------------------------------------------------------------
-- One voice of an instrument: detune in cents, pan -1..1, gain.
local function renderVoice(bufs, inst, start, held, note, vel, detune, pan, gain)
    local L, R, E, n = bufs.L, bufs.R, bufs.E, bufs.n
    local f = hz(note) * 2 ^ ((detune or 0) / 1200)
    local a, d, s, r = inst.a or 0.003, inst.d or 0.1, inst.s or 0.7, inst.r or 0.04
    local total = math.floor((held + r) * RATE)
    local vol = (inst.vol or 0.2) * (vel or 1) * (gain or 1)
    local gl, gr = math.sqrt(0.5 * (1 - pan)), math.sqrt(0.5 * (1 + pan))
    local send = inst.echo or 0
    local vib = inst.vib
    local slide = inst.slide                       -- semitones to glide up from, in seconds
    local phase = 0
    for i = 0, total - 1 do
        local idx = start + i
        if idx >= n then break end
        local t = i / RATE
        local env
        if t < a then
            env = t / a
        elseif t < a + d then
            env = 1 - (1 - s) * (t - a) / d
        else
            env = s
        end
        if t > held then env = env * math.max(0, 1 - (t - held) / r) end
        local fr = f
        if slide and t < slide.time then fr = fr * 2 ^ (-slide.from * (1 - t / slide.time) / 12) end
        if vib and t > vib.delay then
            local depth = math.min(1, (t - vib.delay) / 0.15) * vib.cents
            fr = fr * 2 ^ (depth * math.sin(2 * math.pi * vib.rate * t) / 1200)
        end
        local dt = fr / RATE
        phase = phase + dt
        if phase >= 1 then phase = phase - 1 end
        local v
        if inst.wave == "tri" then
            v = tri(phase)
        else
            local duty = inst.duty or 0.5
            if inst.dutyTo then
                duty = duty + (inst.dutyTo - duty) * math.min(1, t / (inst.dutySweep or 0.3))
            end
            v = pulse(phase, duty, dt)
        end
        v = v * env * vol
        L[idx] = L[idx] + v * gl
        R[idx] = R[idx] + v * gr
        if send > 0 then E[idx] = E[idx] + v * send end
    end
end

-- A note: one voice, or a detuned pair spread across the stereo field.
local function renderNote(bufs, inst, start, steps, note, stepLen, vel)
    local held = steps * stepLen * (inst.gate or 0.9)
    local pan = inst.pan or 0
    local u = inst.unison
    if u then
        renderVoice(bufs, inst, start, held, note, vel, -u.cents, math.max(-1, pan - u.spread), 0.72)
        renderVoice(bufs, inst, start, held, note, vel, u.cents, math.min(1, pan + u.spread), 0.72)
    else
        renderVoice(bufs, inst, start, held, note, vel, 0, pan, 1)
    end
end

-- Drums into the drum bus -------------------------------------------------------------
-- kick (stepped-triangle sweep with a sine sub and a click; it also writes
-- the duck envelope), snare (noise and a body tone), closed and open hats, a
-- crash, toms, and a riser (noise opening up over `len` seconds).
local function renderDrum(bufs, kind, start, vel, noises, gain, len)
    local L, R, n = bufs.DL, bufs.DR, bufs.n
    local pan
    if kind == "k" then len, pan = 0.32, 0
    elseif kind == "s" then len, pan = 0.22, -0.08
    elseif kind == "h" then len, pan = 0.05, 0.3
    elseif kind == "o" then len, pan = 0.24, 0.3
    elseif kind == "c" then len, pan = 1.6, 0
    elseif kind == "r" then pan = 0
    else len, pan = 0.26, (kind == "t1") and -0.3 or ((kind == "t2") and 0 or 0.3) end
    local gl, gr = math.sqrt(0.5 * (1 - pan)), math.sqrt(0.5 * (1 + pan))
    local total = math.floor(len * RATE)
    local phase, sub = 0, 0
    local lp, lpR, lp2 = 0, 0, 0                  -- one-pole filter states
    for i = 0, total - 1 do
        local idx = start + i
        if idx >= n then break end
        local t = i / RATE
        local vl, vr
        if kind == "k" then
            local f = 45 + 135 * math.exp(-t * 38)
            phase = (phase + f / RATE) % 1
            sub = sub + 2 * math.pi * f / RATE
            local body = (0.55 * tri(phase) + 0.75 * math.sin(sub)) * math.exp(-t * 9)
            local click = (t < 0.004) and noises.k(30000) * (1 - t / 0.004) * 0.5 or 0
            vl = (body + click) * 0.95
            vr = vl
            local duck = math.exp(-t / bufs.duckRelease) * vel
            if duck > bufs.K[idx] then bufs.K[idx] = duck end
        elseif kind == "s" then
            local nz = noises.s(11000)
            phase = (phase + (190 - 60 * math.min(1, t * 20)) / RATE) % 1
            vl = (nz * 0.7 * math.exp(-t * 16) + tri(phase) * 0.45 * math.exp(-t * 28)) * 0.75
            vr = vl
        elseif kind == "h" or kind == "o" then
            local nz = noises.h(31000, true)
            lp = lp + 0.55 * (nz - lp)
            vl = (nz - lp) * math.exp(-t * ((kind == "h") and 70 or 13)) * 0.6
            vr = vl
        elseif kind == "c" then
            local a, b = noises.c(26000), noises.c2(24500)
            lp, lpR = lp + 0.4 * (a - lp), lpR + 0.4 * (b - lpR)
            local env = math.exp(-t * 2.6) * 0.42
            vl, vr = (a - lp) * env, (b - lpR) * env
        elseif kind == "r" then
            local u = t / len
            local cut = 300 * (8000 / 300) ^ u            -- the filter opens across the bar
            local k = 1 - math.exp(-2 * math.pi * cut / RATE)
            local nz = noises.r(40000)
            lp2 = lp2 + k * (nz - lp2)
            local env = u * u * 0.8
            vl, vr = lp2 * env, lp2 * env * 0.9
        else
            local base = (kind == "t1") and 150 or ((kind == "t2") and 115 or 85)
            phase = (phase + (base * (1 + 0.6 * math.exp(-t * 25))) / RATE) % 1
            vl = (tri(phase) * 0.8 + noises.s(6000) * 0.15) * math.exp(-t * 11) * 0.8
            vr = vl
        end
        L[idx] = L[idx] + vl * vel * gain * gl * 2
        R[idx] = R[idx] + vr * vel * gain * gr * 2
    end
end

-- Arrangement helpers ------------------------------------------------------------
-- The highest chord tone at least 3 semitones under `note` (a harmony line).
local function under(note, chord)
    local best
    for o = -2, 4 do
        for _, iv in ipairs(chord.iv) do
            local m = chord.root + 12 * o + iv
            if m <= note - 3 and (not best or m > best) then best = m end
        end
    end
    return best
end

-- Render a song: returns L, R (arrays of the kept pass) and the loop length
-- in samples. only = "lead", "harm", "arp", "bass" or "drums" renders that
-- stem alone (for checking the mix).
function Chip.render(song, only)
    local function on(stem) return not only or only == stem end
    local stepLen = 60 / song.bpm / 4                    -- seconds per 16th
    local stepSamples = stepLen * RATE
    local bars = #song.bars
    local loopLen = math.floor(bars * 16 * stepSamples + 0.5)
    local n = 2 * loopLen + 3 * RATE                     -- two passes and a tail
    local duck = song.duck or { depth = 0, release = 0.15 }
    local bufs = { L = buffer(n), R = buffer(n), E = buffer(n), DL = buffer(n), DR = buffer(n), K = buffer(n),
        n = n, duckRelease = duck.release }
    -- One noise generator per lane, drawn in a fixed lane order: the output
    -- must not depend on table iteration order (renders are byte-identical).
    local noises = { k = lfsr(0x1234), s = lfsr(0x0ace), h = lfsr(0x5a5a), c = lfsr(0x2468), c2 = lfsr(0x7531),
        r = lfsr(0x0f0f) }
    local LANES = { "k", "s", "h", "o", "t1", "t2", "t3", "r" }
    local LANE_SET = {}
    for _, l in ipairs(LANES) do LANE_SET[l] = true end
    local I = song.instruments
    local dv = song.drumVol or {}

    local function at(pass, bar, step)
        return math.floor(((pass * bars + bar - 1) * 16 + step) * stepSamples + 0.5)
    end

    for pass = 0, 1 do
        for b, bar in ipairs(song.bars) do
            local tr = bar.transpose or 0
            local chord = Chip.chord(bar.chord, tr)
            -- The lead, and a harmony under it where the bar asks.
            local step = 0
            for _, ev in ipairs(Chip.parse(bar.lead)) do
                if ev.note then
                    local note = ev.note + tr
                    local inst = I[bar.leadInst or "lead"]
                    if on("lead") then renderNote(bufs, inst, at(pass, b, step), ev.len, note, stepLen, 1) end
                    if bar.harmony and on("harm") then
                        local h = under(note, chord)
                        if h then renderNote(bufs, I.harm, at(pass, b, step), ev.len, h, stepLen, 1) end
                    end
                end
                step = step + ev.len
            end
            assert(step == 0 or step == 16, ("bar %d: lead has %d steps"):format(b, step))
            -- Arpeggio: chord tones in 16ths from the octave set ("up", or "updown").
            if bar.arp and on("arp") then
                local tones = {}
                for _, iv in ipairs(chord.iv) do tones[#tones + 1] = chord.root + 12 * (bar.arpOct or 1) + iv end
                tones[#tones + 1] = chord.root + 12 * ((bar.arpOct or 1) + 1)
                for s = 0, 15 do
                    local k
                    if bar.arp == "updown" then
                        local cyc = 2 * #tones - 2
                        k = s % cyc + 1
                        if k > #tones then k = cyc + 2 - k end
                    else
                        k = s % #tones + 1
                    end
                    renderNote(bufs, I[bar.arpInst or "arp"], at(pass, b, s), 1, tones[k], stepLen, (s % 4 == 0) and 1 or 0.75)
                end
            end
            -- Bass on the triangle: "octave" bounces, "pump" drives eighths,
            -- "gallop" an eighth and two sixteenths, "long" holds the bar.
            local root = chord.root - 12
            local style = bar.bass or "octave"
            if on("bass") and style == "long" then
                renderNote(bufs, I.bass, at(pass, b, 0), 16, root, stepLen, 1)
            elseif on("bass") and style == "gallop" then
                for s = 0, 15, 4 do
                    renderNote(bufs, I.bass, at(pass, b, s), 2, root, stepLen, 1)
                    renderNote(bufs, I.bass, at(pass, b, s + 2), 1, root + 12, stepLen, 0.8)
                    renderNote(bufs, I.bass, at(pass, b, s + 3), 1, root, stepLen, 0.8)
                end
            elseif on("bass") and style ~= "rest" then
                for s = 0, 15, 2 do
                    local m = root
                    if style == "octave" and s % 4 == 2 then m = root + 12 end
                    renderNote(bufs, I.bass, at(pass, b, s), 2, m, stepLen, (s % 8 == 0) and 1 or 0.85)
                end
            end
            -- Drums: a named pattern of 16-step lanes (x = hit, X = accent).
            local pat = on("drums") and song.drums[bar.drums or "groove"] or {}
            for lane in pairs(pat) do assert(LANE_SET[lane], "unknown drum lane " .. tostring(lane)) end
            for _, lane in ipairs(LANES) do
                local line = pat[lane] or ""
                for s = 1, #line do
                    local ch = line:sub(s, s)
                    if ch == "x" or ch == "X" then
                        renderDrum(bufs, lane, at(pass, b, s - 1), (ch == "X") and 1 or 0.72, noises,
                            dv[lane] or 0.4, (lane == "r") and (16 - s + 1) * stepLen or nil)
                    end
                end
            end
            if bar.crash and on("drums") then renderDrum(bufs, "c", at(pass, b, 0), 1, noises, dv.c or 0.25) end
        end
    end

    -- Echo on the send: a ping-pong with feedback, into the music bus.
    local ec = song.echo
    local L, R = bufs.L, bufs.R
    if ec then
        local delay = math.floor(ec.steps * stepSamples + 0.5)
        local E = bufs.E
        local dl, dr = buffer(n), buffer(n)
        for i = 0, n - 1 do
            local back = i - delay
            local inL = E[i] + ((back >= 0) and dr[back] * ec.feedback or 0)
            local inR = (back >= 0) and dl[back] * ec.feedback or 0
            dl[i], dr[i] = inL, inR
            if back >= 0 then
                L[i] = L[i] + dl[back] * ec.mix
                R[i] = R[i] + dr[back] * ec.mix
            end
        end
    end

    -- Master: the music ducks under the kick, joins the drums, is glued by a
    -- soft clip and a gentle top cut; then keep the second pass.
    local outL, outR = {}, {}
    local drive = song.drive or 1.4
    local norm = math.tanh(drive)
    local a = 1 - math.exp(-2 * math.pi * (song.topCut or 11000) / RATE)
    local K, DL, DR = bufs.K, bufs.DL, bufs.DR
    local depth = duck.depth or 0
    local env = 0
    local att = 1 - math.exp(-1 / (0.004 * RATE))        -- the duck clamps down in ~4 ms
    local yl, yr = 0, 0
    for i = 0, 2 * loopLen - 1 do
        local k = K[i]
        env = (k > env) and (env + att * (k - env)) or k
        local g = 1 - depth * env
        local ml, mr = L[i] * g + DL[i], R[i] * g + DR[i]
        yl = yl + a * (math.tanh(ml * drive) / norm - yl)
        yr = yr + a * (math.tanh(mr * drive) / norm - yr)
        if i >= loopLen then
            outL[i - loopLen + 1], outR[i - loopLen + 1] = yl, yr
        end
    end
    return outL, outR, loopLen
end

Chip.RATE = RATE
return Chip
