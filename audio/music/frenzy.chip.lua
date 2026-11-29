-- "Feeding Frenzy": the fight theme (user request, 2026-11-29: "a bangin
-- 8-bit theme with high intensity and triumphant soaring vibes").
-- Render: runtime\love-11.5-win64\lovec.exe audio\tool chip frenzy
--
-- D minor, 150 BPM, 32 bars (51.2 s), one chord per bar:
--   1-4   intro: a fanfare over drums and bass; the arpeggio joins at bar 3
--   5-12  verse: driving sixteenth hats; a riser and a snare roll into...
--   13-20 chorus: four on the floor, a soaring lead with a harmony under it,
--         resolving to D major
--   21-24 bridge: half time, the bass climbing G-A-Bb-B under a rising lead
--   25-32 the chorus again, a whole step up (E) for the final lift
-- The music ducks under every kick (the sidechain pump).
--
-- Lead lines: "note/steps" in 16ths ("r" rests); each bar sums to 16.
-- Drum lanes: 16 steps, x = hit, X = accent. k kick, s snare, h hat,
-- o open hat, t1 t2 t3 toms (high to low), r a riser to the bar's end.

local I = {
    -- The verse lead: a bright quarter-duty pulse.
    lead = { wave = "pulse", duty = 0.25, a = 0.003, d = 0.15, s = 0.75, r = 0.06, gate = 0.95,
             vib = { delay = 0.18, rate = 5.6, cents = 28 }, vol = 0.28, echo = 0.3 },
    -- The chorus lead: opens from square to quarter duty on every note, a
    -- detuned pair spread wide, each note scooped up into pitch.
    lead2 = { wave = "pulse", duty = 0.5, dutyTo = 0.25, dutySweep = 0.35, a = 0.003, d = 0.2, s = 0.8,
              r = 0.08, gate = 0.97, vib = { delay = 0.14, rate = 5.8, cents = 32 }, vol = 0.34, echo = 0.35,
              unison = { cents = 7, spread = 0.35 }, slide = { from = 1, time = 0.03 } },
    harm = { wave = "pulse", duty = 0.25, a = 0.004, d = 0.2, s = 0.7, r = 0.06, gate = 0.95,
             vib = { delay = 0.2, rate = 5.6, cents = 20 }, vol = 0.2, pan = -0.5, echo = 0.2 },
    arp = { wave = "pulse", duty = 0.125, a = 0.001, d = 0.07, s = 0.2, r = 0.02, gate = 0.8,
            vol = 0.26, pan = 0.5 },
    -- The chorus arpeggio: fuller (quarter duty) and wider.
    arp2 = { wave = "pulse", duty = 0.25, a = 0.001, d = 0.08, s = 0.25, r = 0.02, gate = 0.8,
             vol = 0.2, pan = 0.4, unison = { cents = 5, spread = 0.5 } },
    bass = { wave = "tri", a = 0.001, d = 0.12, s = 0.85, r = 0.02, gate = 0.85, vol = 0.36 },
}

local drums = {
    intro  = { k = "X.......X.......", s = "....X.......X..." },
    groove = { k = "X.....x.X.......", s = "....X.......X...", h = "x.x.x.x.x.x.x.x." },
    verse  = { k = "X.....x.X.....x.", s = "....X.......X...", h = "xxxxxxxxxxxxxxxx" },
    build  = { k = "X.....x.X.......", s = "....X...X.xxXXXX", h = "x.x.x.x.........", r = "x..............." },
    drive  = { k = "X...x...X...x...", s = "....X.......X...", h = "x...x...x...x...", o = "..x...x...x...x." },
    drive2 = { k = "X...x...X...x...", s = "....X.......X...", h = "xx.xxx.xxx.xxx.x", o = "..x...x...x...x." },
    turn   = { k = "X...x...X...x...", s = "....X.......X.XX", h = "x...x...x...x...", o = "..x...x...x....." },
    bridge = { k = "X.........X.....", s = "........X.......", h = "x.x.x.x.x.x.x.x." },
    lift   = { k = "X...............", s = "X.x.............", t1 = "....xx..........",
               t2 = "........xx......", t3 = "............xXxX", r = "x..............." },
}

local function bars(list, defaults)
    for _, b in ipairs(list) do
        for k, v in pairs(defaults) do if b[k] == nil then b[k] = v end end
    end
    return list
end

local intro = bars({
    { chord = "Dm", lead = "d5/2 d5/1 d5/1 a5/4 f5/2 g5/2 a5/4", crash = true, arp = false, drums = "intro" },
    { chord = "Bb", lead = "bb5/6 a5/2 g5/4 f5/4", arp = false, drums = "intro" },
    { chord = "C",  lead = "g5/2 g5/1 g5/1 c6/4 bb5/2 a5/2 g5/4" },
    { chord = "Dm", lead = "a5/12 r/4", drums = "build" },
}, { drums = "groove", arp = "up", bass = "octave" })

local verse = bars({
    { chord = "Dm", lead = "d5/3 f5/3 a5/2 g5/2 f5/2 e5/2 f5/2", crash = true },
    { chord = "Bb", lead = "d5/3 f5/3 bb5/2 a5/4 f5/4" },
    { chord = "F",  lead = "c5/3 f5/3 a5/2 c6/4 a5/4" },
    { chord = "C",  lead = "g5/6 e5/2 c5/4 e5/4" },
    { chord = "Dm", lead = "d5/3 f5/3 a5/2 d6/4 c6/2 a5/2" },
    { chord = "Bb", lead = "bb5/3 a5/3 g5/2 f5/4 d5/4" },
    { chord = "C",  lead = "e5/3 g5/3 c6/2 bb5/2 a5/2 g5/2 e5/2" },
    { chord = "C",  lead = "g5/8 a5/4 c6/4", drums = "build" },
}, { drums = "verse", arp = "up", bass = "octave" })

local function chorus(transpose, ending, lift)
    local list = {
        { chord = "Bb", lead = "d6/8 c6/4 bb5/4", crash = true },
        { chord = "C",  lead = "c6/6 d6/2 e6/8" },
        { chord = "Dm", lead = "f6/12 e6/2 d6/2" },
        { chord = "Dm", lead = "a5/8 d6/4 f6/4", drums = "turn" },
        { chord = "Bb", lead = "g6/8 f6/4 d6/4", crash = true },
        { chord = "C",  lead = "e6/6 f6/2 g6/8" },
    }
    for _, b in ipairs(ending) do list[#list + 1] = b end
    -- The last chorus lifts: the arpeggio an octave up, busier hats.
    return bars(list, { drums = lift and "drive2" or "drive", arp = "updown", arpInst = "arp2",
                        arpOct = lift and 2 or 1, bass = "pump", leadInst = "lead2", harmony = true,
                        transpose = transpose })
end

local bridge = bars({
    { chord = "Gm", lead = "g5/2 bb5/2 d6/2 g6/2 f6/2 d6/2 bb5/2 d6/2", crash = true },
    { chord = "A",  lead = "a5/2 c#6/2 e6/2 a6/2 g6/2 e6/2 c#6/2 e6/2" },
    { chord = "Bb", lead = "bb5/2 d6/2 f6/2 bb6/2 a6/2 f6/2 d6/2 f6/2" },
    { chord = "B7", lead = "b5/2 d#6/2 f#6/2 b6/2 a6/4 f#6/4", drums = "lift" },
}, { drums = "bridge", arp = "up", bass = "gallop" })

local song = { name = "Feeding Frenzy", bpm = 150, instruments = I, drums = drums,
    drumVol = { k = 0.5, s = 0.42, h = 0.12, o = 0.14, c = 0.24, t1 = 0.4, t2 = 0.4, t3 = 0.4, r = 0.3 },
    echo = { steps = 3, feedback = 0.36, mix = 0.3 }, duck = { depth = 0.45, release = 0.16 },
    drive = 1.4, topCut = 11000, bars = {} }

for _, section in ipairs({
    intro, verse,
    chorus(0, { { chord = "D", lead = "f#6/16" }, { chord = "D", lead = "a6/8 f#6/4 d6/4", drums = "build" } }),
    bridge,
    chorus(2, { { chord = "D", lead = "f#6/8 e6/4 f#6/4" }, { chord = "D", lead = "a6/12 r/4", drums = "build" } }, true),
}) do
    for _, b in ipairs(section) do song.bars[#song.bars + 1] = b end
end

return song
