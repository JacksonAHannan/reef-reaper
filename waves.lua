-- Reef Reaper -- wave definitions. Pure Lua 5.1 / LuaJIT: no LOVE calls.
--
-- A wave is a formation layout plus pacing. Layout rows run back (top) to
-- front, one letter per column:
--   D drone   V diver   P plated   S sniper   U sporepuff (splitter)
--   B spineburr (mine)   L lanternfish (Lantern Shoal)   H hookfang (lane rush)
--   O bombardier (lob)   J pulse jelly (rings)   T torchfin (beam)
--   A shadowfin (ambush)  W bellshell (wards)  Y brooder (lays fry)
--   (attackers.lua)
--   . empty slot
-- mine / hook are mean seconds between a Spineburr's drift and a Hookfang's
-- rush; rift is the mean seconds between Riftworms; shadow is when the giant
-- shadow crosses (s into the wave), and gape whether it then gapes
-- (hazards.lua; research/enemy-design.md 2.1-2.6).
-- budget is the total number of enemies in the wave. When it is larger than
-- the number of slots, reinforcement flights refill empty slots until the
-- budget is spent; that is how later waves swell toward 120 enemies.
-- flank is the two flank columns' layout (the user, 2026-11-30: "enemies
-- coming on screen to create formations and attack you from the top, right,
-- and left"): rows top to bottom, one letter per column from the wall
-- inward, mirrored for the right wall. Only fish that dive and shoot (D V P
-- L U) hold a flank. Its fish wait in the budget until their pulse
-- (swarm.lua).
-- lob / pulse / beam / ambush / sweep are mean seconds between a
-- Bombardier's sac, a Pulse Jelly's ring, a Torchfin's beam, a Shadowfin's
-- ambush and a flank column's sweep (attackers.lua). New attacks arrive
-- wave by wave: the sacs at 2, rings at 3, sweeps at 4, beams at 5,
-- ambushes at 7. pilfer is the mean s between Pilferers (from wave 4);
-- brood, when set, makes the wave's Brooders lay (from wave 8).
-- dive / fire / snipe are mean seconds between dives, formation shots and
-- sniper charges. Dives go out as schools: a leader and its row-mates
-- following in a line (school = fish per school). There is deliberately no
-- cap on how many schools hunt at once: late waves are meant to swamp the
-- screen (user decision). divers is unused since schools replaced single
-- dives.

local Lang = require("lang")

local Waves = {}

Waves.COL_PITCH = 54
Waves.ROW_PITCH = 44
Waves.TOP = 100            -- centre y of the back row
Waves.LAST_DEFINED = 12

local LETTER = { D = "drone", V = "diver", P = "plated", S = "sniper", U = "sporepuff",
                 B = "spineburr", L = "lanternfish", H = "hookfang",
                 O = "bombardier", J = "pulsejelly", T = "torchfin", A = "shadowfin",
                 W = "bellshell", Y = "brooder", K = "shieldback", C = "wrasse", E = "coiler",
                 N = "chainjelly", R = "latcher", Z = "eray" }

local TABLE = {
    { budget = 30, dive = 3.2, fire = 2.6, divers = 1,
      layout = { "DDDDDDDD", "DDDDDDDD", "DDDDDDDD" }, flank = { "DD", "DD", "DD" } },
    { budget = 40, dive = 2.7, fire = 2.4, divers = 1, lob = 5.0,
      layout = { "VVVOOVVV", "DDDDDDDD", "DDDDDDDD", "DDDDDDDD" }, flank = { "DD", "VD", "VD", "DD" } },
    -- Wave 3: the first Spineburrs (the first mine ring).
    { budget = 52, dive = 2.4, fire = 2.2, divers = 2, mothership = true, mine = 7.0, lob = 4.8, pulse = 6.0,
      layout = { ".PBJ.JBP.", "VVOVVVOVV", "DDDDDDDDD", "DDDDDDDDD" }, flank = { "DD", "VV", "DD", "DD" } },
    { budget = 62, dive = 2.2, fire = 2.0, divers = 2, snipe = 5.0, mothership = true, mine = 6.5,
      lob = 4.6, pulse = 5.5, sweep = 9.0, pilfer = 12,
      layout = { ".BSO.OSB.", ".PPJ.JPP.", "VVVVVVVVV", "DDDDDDDDD", "DDUDDDUDD" }, flank = { "PD", "VV", "DD", "UD" } },
    -- Wave 5, the Twilight: the first Lantern Shoal and Hookfangs.
    { budget = 70, dive = 2.1, fire = 1.9, divers = 2, snipe = 4.6, mothership = true, mine = 6.5, hook = 6.0,
      lob = 4.4, pulse = 5.2, beam = 7.0, sweep = 8.5, pilfer = 11,
      layout = { ".HST..TSH.", "PPOBPJBOPP", "VVVVVVVVVV", "LLRLLLLRLL", "DDUDDDDUDD" }, flank = { "PD", "VV", "LL", "DD" } },
    { budget = 80, dive = 1.9, fire = 1.8, divers = 3, snipe = 4.2, mothership = true, mine = 6.0, hook = 5.5,
      lob = 4.2, pulse = 5.0, beam = 6.6, sweep = 8.0, pilfer = 10.5,
      layout = { ".HSTSSTSH.", "OPWJBBJWPO", "VVVVVVVVVV", "VVDDDDDDVV", "LLLLLLLLLL", "DUDDUUDDUD" },
      flank = { "PP", "VV", "LL", "DD", "VV" } },
    { budget = 88, dive = 1.8, fire = 1.7, divers = 3, snipe = 4.0, mothership = true, mine = 5.5, hook = 5.2,
      lob = 4.0, pulse = 4.8, beam = 6.3, ambush = 8.0, sweep = 7.5, pilfer = 10,
      layout = { "AS.HSSHTSA", "PWOJBBJOWP", "VVVVVVVVVV", "LLLLLLLLLL", "DUDDUUDDUD", "DD.DDDD.DD" },
      flank = { "PP", "VV", "LL", "DD", "VV" } },
    { budget = 96, dive = 1.7, fire = 1.6, divers = 3, snipe = 3.6, mothership = true, mine = 5.0, hook = 5.0,
      lob = 3.9, pulse = 4.6, beam = 6.0, ambush = 7.5, sweep = 7.2, pilfer = 9.5, brood = true, coil = 7.0, chain = 8.0,
      layout = { "SATESSHTAS", "POWJCCJWOP", "VVVVVVVVVV", "VVYLNNLYVV", "DUDUDDUDUD", "LRLLLLLLRL" },
      flank = { "PP", "VV", "LL", "DD", "VV" } },
    -- The Abyss: every species, the Riftworms from wave 10, the giant shadow
    -- on 11 and 12 (its gape on 12).
    { budget = 104, dive = 1.6, fire = 1.5, divers = 4, snipe = 3.4, mothership = true, mine = 5.0, hook = 4.8,
      lob = 3.8, pulse = 4.5, beam = 5.8, ambush = 7.0, sweep = 7.0, pilfer = 9, brood = true, coil = 6.5, chain = 7.5,
      ray = 8.0,
      layout = { "ZATHSSETAZ", "POJCWWCJOP", "VVVVVVVVVV", "VVYNNNNYVV", "DDDDDDDDDD", "LRKLLLLKRL" },
      flank = { "PP", "VV", "LL", "VV", "DD" } },
    { budget = 110, dive = 1.5, fire = 1.45, divers = 4, snipe = 3.2, mothership = true, mine = 4.8, hook = 4.6, rift = 7,
      lob = 3.7, pulse = 4.4, beam = 5.6, ambush = 6.6, sweep = 6.8, pilfer = 8.5, brood = true,
      layout = { "SATHSSHTAS", "POJBWWBJOP", "VVVVVVVVVV", "VVYVLLVYVV", "DDDDDDDDDD", "LLLLLLLLLL" },
      flank = { "PP", "VV", "LL", "VV", "DD" } },
    { budget = 116, dive = 1.4, fire = 1.4, divers = 5, snipe = 3.1, mothership = true, mine = 4.6, hook = 4.4, rift = 6.5,
      shadow = 14, lob = 3.6, pulse = 4.3, beam = 5.4, ambush = 6.3, sweep = 6.6, pilfer = 8, brood = true,
      layout = { "SATHSSHTAS", "POJBWWBJOP", "VVVVVVVVVV", "VVYVVVVYVV", "LLLLLLLLLL", "DDDDDDDDDD" },
      flank = { "PP", "VV", "LL", "VV", "DD" } },
    { budget = 120, dive = 1.3, fire = 1.3, divers = 5, snipe = 3.0, mothership = true, mine = 4.4, hook = 4.2, rift = 6,
      shadow = 12, gape = true, lob = 3.5, pulse = 4.2, beam = 5.2, ambush = 6.0, sweep = 6.4, pilfer = 8, brood = true,
      coil = 5.5, chain = 6.0, ray = 7.0,
      layout = { "ZATESSETAZ", "POJCWWCJOP", "VVVVVVVVVV", "VVYNNNNYVV", "LLRLLRLLRL", "DKDDKKDDKD" },
      flank = { "PP", "VV", "LL", "VV", "DD" } },
}

-- Fish per school, per wave (extrapolated past wave 12).
local SCHOOL_SIZE  = { 3, 3, 4, 4, 5, 5, 6, 6, 6, 7, 7, 8 }
-- The swarm presses harder (the user, 2026-11-30: "You should constantly be
-- getting swarmed with enemies"): every wave's fish budget x BUDGET, its
-- dive and fire intervals x TIMERS, and SCHOOL more fish in every dive.
-- BUDGET was 1.3 (the user, 2026-11-30, again: "Increase the number of
-- enemies"); the flanks' fish now come on top of it. Then eased (the owner
-- after playing build 9, 2026-11-30: "Probably overtuned the difficulty";
-- too hard in the early waves; they chose smaller waves): BUDGET 1.6 to
-- 1.35, TIMERS 0.7 to 0.8 (dives and fire a little slower). The pressure was
-- set when levels dealt about five cards a wave; the shop grows fewer.
Waves.PRESSURE = { BUDGET = 1.35, TIMERS = 0.8, SCHOOL = 1 }

-- The pace table (the owner, 2026-12-05: a run of about 20 minutes, waves of
-- 60-75 s; their pick, a budget table by wave, fish health as it is): each
-- wave's budget times its entry (the walls' fish still come on top, as
-- they are), fitted so the lab's mid build (lab/ladder.lua:
-- the ladder's cards and its levels' stat buffs) lands each wave near
-- lab/ladder.lua PACE_TARGET s, the median of the six creatures. Past wave
-- 12, endless keeps the last entry. Refit after a change to creature power
-- or the waves: `lovec lab pace fit` (Lab.cmd pace) measures and prints the
-- new table to paste here; `lovec lab pace` checks it.
-- Fitted 2026-12-05 at 797b23d (lab pace fit: the mid build's medians
-- 60.8-71.7 s, 13.5 min of waves; with the table at 1 they were 16.9-54.6 s,
-- 6.5 min). Checked that night once the grown hitbox and the gating had
-- merged (the ladder rebuilt): the fit kept every entry, the mid build's
-- medians 62.2-73.6 s, 13.7 min. The shop's prices (shop.lua FISH_PRICES),
-- the level cost and the fish counts of milestones.lua and achievements.lua
-- follow this table: look at the counts again after a refit.
-- Waves 1-4 halved (the owner, 2026-12-06, after playing: "Starting
-- difficulty is too high", "I'm not even getting past wave 1 right now";
-- their pick, "shrink the early waves"): 6.82, 6.00, 4.91, 5.12 became
-- 3.41, 3.00, 2.46, 2.56. The fit was made for the mid build (a typical
-- run's cards and buffs from wave 1); a new creature with an empty Workshop
-- faced 202 fish in wave 1 at Threat 0, now 105. A refit
-- (`lovec lab pace fit`) would undo it: keep waves 1-4 at half the fit.
Waves.BUDGET_BY_WAVE = { 3.41, 3.00, 2.46, 2.56, 4.25, 4.22, 2.66, 3.12, 1.66, 3.00, 1.82, 1.65 }
function Waves.budgetMul(n)
    local T = Waves.BUDGET_BY_WAVE
    return T[math.max(1, math.min(#T, n or 1))] or 1
end

-- Depth sectors: waves 1-4 are the Shallows, 5-8 Twilight, 9 and beyond the
-- Abyss. (Each sector ends with its boss once Phase 4 adds them.)
Waves.SECTORS = { "shallows", "twilight", "abyss" }

function Waves.sector(n)
    return math.min(#Waves.SECTORS, math.floor((math.max(1, n) - 1) / 4) + 1)
end

-- Health grows with every wave (the user, 2026-11-30: "Enemies should have
-- slowly scaling health at each level as well. We need some resistance for
-- the kind of power curve we're giving"), compounding HP_GROWTH a wave on
-- top of its depth's form: x1.73 by wave 4, x3.58 by 8, x7.43 by 12, on
-- through endless. Compounding, as the run's own power does (levels, the
-- Workshop and the cards multiply): the owner, playtesting 2026-12-01, "even
-- late it seems like 1 shot kills every enemy", chose +20% a wave
-- compounding over the flat +12% (a drone: 3.5 HP at wave 4, 10.7 at 8,
-- 29.7 at 12). The small brood (fry, parasites) keeps its one hit; bosses
-- have their own.
Waves.HP_GROWTH = 0.20
function Waves.hpScale(n)
    return (1 + Waves.HP_GROWTH) ^ (math.max(1, n or 1) - 1)
end

-- World scale per depth: the creature molts at each new depth and the camera
-- pulls back, so the arena is this much larger in world units (entities keep
-- their size). A 1.2x wider and taller world holds about 1.44x the fish.
Waves.WORLD_SCALE = { 1, 1.2, 1.44 }

function Waves.scale(n)
    return Waves.WORLD_SCALE[Waves.sector(n)]
end

-- Stretch a layout k times wider and taller by sampling its rows and
-- columns, so a deeper wave fills the larger arena with the same mix.
local function widen(layout, k)
    if k == 1 then return layout end
    local rows = #layout
    local newRows = math.floor(rows * k + 0.5)
    local out = {}
    for r = 1, newRows do
        local src = layout[math.min(rows, math.floor((r - 0.5) / newRows * rows) + 1)]
        local cols = #src
        local newCols = math.floor(cols * k + 0.5)
        local line = {}
        for c = 1, newCols do
            local i = math.min(cols, math.floor((c - 0.5) / newCols * cols) + 1)
            line[c] = src:sub(i, i)
        end
        out[r] = table.concat(line)
    end
    return out
end

-- Stretch a layout's columns k times wider, its rows as they are (Battle
-- Lines: a line stays a line).
local function widenCols(layout, k)
    local out = {}
    for r, line in ipairs(layout) do out[r] = widen({ line }, k)[1] end
    return out
end

-- Themed waves (the owner, 2026-12-04: "more wave patterns and themed waves
-- that feel distinct and unique"; their picks: in each depth two waves are
-- drawn from its pool, the first wave and the waves before a boss as they
-- were). A theme keeps its wave's pacing and pressure (the timers and the
-- budget, scaled by its own budget share) and replaces its layout with its
-- roster in its shape:
--   ring    a school circling the creature, closing in (zone "ring": rings
--           of n slots at r px, swarm.lua slotPos)
--   ball    a spinning ball of rings at the middle of the water ("ball")
--   pincer  blocks on both walls, open at once, a row of hunters above
--   top     the usual grid
-- theme.by[sector] holds what changes with depth; letters as LETTER.
-- From STRUCTURED on (W55; the owner, 2026-12-07, their pick: "one clear
-- idea per wave: from mid-game on, every wave is a themed wave with one
-- mechanic to learn ... instead of plain") every wave is themed, through
-- endless, and plays on the beat (beat.lua: volleys with a tell and a gap,
-- the special attacks in turn). A structured wave's rows that only make up
-- its numbers (Waves.parity's support rows) are the plain wave's own rows,
-- its every species (their special attacks wait their turn on the beat);
-- SUPPORT, letters, would make them those fish only ("DVPL": the plain
-- bodies, the theme's own fish alone its idea; measured, it left eight of
-- the deep waves' species in none of waves 5-12). A wave built with no theme
-- from STRUCTURED on (the lab's pace, the tests of a wave's own fish) is its
-- table's, on the beat: the structured default.
Waves.STRUCTURED = 5
Waves.SUPPORT = nil                                -- (or "DVPL": the support rows of these fish only)
Waves.THEMED = { [2] = true, [3] = true }
for n = Waves.STRUCTURED, Waves.LAST_DEFINED do Waves.THEMED[n] = true end
Waves.THEMES = {
    ring = { shape = "ring", sectors = { 1, 3 }, budget = 0.8,
        by = { { rings = { { n = 14, r = 230, types = "D" }, { n = 10, r = 160, types = "V" } } },
               { rings = { { n = 16, r = 240, types = "DL" }, { n = 12, r = 170, types = "VVP" } } },
               { rings = { { n = 18, r = 250, types = "DLD" }, { n = 14, r = 180, types = "VVS" } } } },
        fire = 1.0, dive = 2.5 },                                  -- (it holds its ring: its shots and its closing are the threat)
    bloom = { shape = "ball", sectors = { 1 }, budget = 0.85, only = "DVJW",   -- (jellies only, the rows it is given too)
        by = { { rings = { { n = 5, r = 42, types = "W" }, { n = 10, r = 88, types = "J" }, { n = 15, r = 134, types = "DV" } }, pulse = 3.6 },
               { rings = { { n = 6, r = 44, types = "W" }, { n = 12, r = 92, types = "JD" }, { n = 18, r = 140, types = "DV" } }, pulse = 3.2 },
               { rings = { { n = 6, r = 46, types = "WJ" }, { n = 14, r = 96, types = "JD" }, { n = 20, r = 146, types = "DVD" } }, pulse = 3.0 } },
        fire = 1.5 },
    pack = { shape = "pincer", sectors = { 2, 3 }, budget = 0.7,
        by = { nil,
               { layout = { ".H..A..H." }, flank = { "PV", "VV", "PV", "VV", "PV" }, hook = 3.6, ambush = 6.0 },
               { layout = { "AH.EAE.HA" }, flank = { "PVV", "VVP", "PVV", "VVP", "PVV" }, hook = 3.2, ambush = 5.0, coil = 5.0 } },
        dive = 0.75 },
    minefield = { shape = "top", sectors = { 1 }, budget = 0.55,
        by = { { layout = { "B.B.B.B.B", ".D.D.D.D.", "DDDDDDDDD" }, mine = 2.4 },
               { layout = { "B.BOB.B.B", ".BLB.BLB.", "DDDDDDDDD", "VVVVVVVVV" }, mine = 2.0 } },
        fire = 1.4 },
    spawning = { shape = "top", sectors = { 3 }, budget = 0.75,
        by = { nil,
               { layout = { "YY.YY.YY", "DDDDDDDD", "VVVVVVVV" }, brood = true },
               { layout = { "YYY.YY.YYY", "DDDDDDDDDD", "VVVVVVVVVV", "DDDDDDDDDD" }, brood = true } } },
    -- (The second batch, 2026-12-04.) From Below: every flight rises from
    -- under the seabed, through the creature's water (swarm.lua
    -- Swarm.RISE_WARN warns it longer, at the bottom edge).
    rise = { shape = "top", entry = "rise", sectors = { 1, 3 }, budget = 0.8,
        by = { { layout = { "DDDDDDDDD", "VVVVVVVVV", "DDDDDDDDD" } },
               { layout = { "PDPDPDPDP", "VVVVVVVVV", "LLLLLLLLL", "VVVVVVVVV" } },
               { layout = { "SPDPSPDPS", "VVVVVVVVVVV", "LLLLLLLLLLL", "VVVVVVVVVVV" } } },
        dive = 1.3 },
    -- The Conga: chains winding a figure-eight, each led by a head that
    -- shoots (swarm.lua Swarm.CONGA); kill a link and the chain splits.
    -- A Bonehelm leads from the Twilight on, so a chain is cut in its middle.
    -- (2026-12-05, the owner: "Conga comes in slow and easy to kill with few
    -- enemies": it had chains alone, 20 fish in the water at wave 2 against a
    -- plain wave's 48 and 42 against 106 at wave 6, chains 2.4 s apart. Now
    -- a formation of shooters above the eight as well, a chain more, chains
    -- 1 s apart; its budget a plain wave's at least, as every theme's:
    -- Waves.PARITY.)
    conga = { shape = "conga", sectors = { 1, 2 }, budget = 1.0,
        by = { { chains = { "DDDDDDDDDD", "VVVVVVVVVV", "DDVDDVDDVD" }, layout = { "V.VVVV.V", "DDDDDDDD" }, congaFire = 2.8 },
               { chains = { "PDDVDDVDDVDD", "PVVDVVDVVDVV", "PDDLDDLDDLDD", "PVVLVVLVVLVV" },
                 layout = { "S.LLLLLL.S", "VVVVVVVVVV", "DDDDDDDDDD" }, congaFire = 2.4 },
               { chains = { "PDDVDDVDDVDDVD", "PVVLVVLVVLVVLV", "PDDVDDVDDVDDVD", "PLLDLLDLLDLLDL", "PVVDVVDVVDVVDV" },
                 layout = { "SS.LLLL.SS", "VVVVVVVVVV", "DDDDDDDDDD" }, congaFire = 2.1 } } },
    -- Shield Wall: a front line of Shieldbacks (K) screening the shooters
    -- behind; spit glances off, so bite through.
    shieldwall = { shape = "top", sectors = { 2, 3 }, budget = 0.75,
        by = { nil,
               { layout = { "S.OS..SO.S", "VVVVVVVVVV", "K.KK.KK.KK" }, snipe = 3.0, lob = 4.5 },
               { layout = { "SSOSCCSOSS", "VVVVVVVVVV", "VVVVVVVVVV", "KKKK.KKKKK" }, snipe = 2.7, lob = 4.0 } },
        fire = 1.3 },
    -- The Convoy: laden carriers cross with their escorts (attackers.lua
    -- Attackers.CONVOY); eat one before it gets away for its hold.
    convoy = { shape = "top", sectors = { 2 }, budget = 0.6,
        by = { nil,
               { layout = { "S.S..S.S", "VVVVVVVV", "DDDDDDDD" }, convoy = { n = 2, escort = "DDDDDD" } },
               { layout = { "SOS..SOS", "VVVVVVVVVV", "LLLLLLLLLL" }, convoy = { n = 3, escort = "PDVDPDVD" } } } },
    -- The Vent Field: vents across the seabed erupt in turn (attackers.lua
    -- Attackers.VENT); the fish are scalded too.
    vents = { shape = "top", sectors = { 3 }, budget = 0.75,
        by = { nil,
               { layout = { "S.S..S.S", "VVVVVVVV", "DDDDDDDD", "VVVVVVVV" }, vents = { n = 3, every = 2.6 } },
               { layout = { "SOS..SOS", "VVVVVVVVVV", "LLLLLLLLLL", "VVVVVVVVVV" }, vents = { n = 4, every = 2.1 } } } },
    lanterns = { shape = "top", sectors = { 2 }, budget = 0.9,
        by = { nil,
               { layout = { "S.S.SS.S.S", "LLLLLLLLLL", "LLLLLLLLLL", "LLLLLLLLLL" }, snipe = 3.0 },
               { layout = { "SS.S.SS.S.SS", "LLLLLLLLLLLL", "LLLLLLLLLLLL", "LLLLLLLLLLLL", "LLLLLLLLLLLL" }, snipe = 2.6 } } },
    -- Whale Fall (2026-12-05, the owner: "start on the biomes and Whale
    -- Fall event"): a whale carcass on the seabed (art job 29). Fish leave
    -- their places to feed on it, every whalefall.every s, staying feed s,
    -- and come away full (twice the meat); a dash bite into the carcass
    -- tears meat from it (attackers.lua Attackers.WHALE).
    whalefall = { shape = "top", sectors = { 3 }, budget = 0.8,
        by = { nil, nil,
               { layout = { "SOS..SOS", "VVVVVVVVVV", "DDDDDDDDDD", "LLLLLLLLLL" }, whalefall = { every = 1.6, feed = 4.0 } } } },
    -- Ghost Net (2026-12-05, the owner: "Do 5 next", the events brainstorm):
    -- a lost net sinks through the water to the seabed (attackers.lua
    -- Attackers.NET). Fish it sweeps up are stuck in it, easy meat that still
    -- holds the wave; inside it the creature is slowed; a dash tears a hole
    -- through it, and frees the fish caught there.
    ghostnet = { shape = "top", sectors = { 2 }, budget = 0.8,
        by = { nil,
               { layout = { "S.LLLLLL.S", "VVVVVVVVVV", "DDDDDDDDDD" }, net = true },
               { layout = { "SS.LLLL.SS", "VVVVVVVVVV", "LLLLLLLLLL", "DDDDDDDDDD" }, net = true } } },
    -- Cold Seep (2026-12-05, the owner: "Do 5 next", the events
    -- brainstorm): columns of bubbles rise from the seabed (attackers.lua
    -- Attackers.SEEP). A dash into one rides it up, further and untouchable;
    -- a fish swimming through one (out of its place) is slowed.
    seeps = { shape = "top", sectors = { 3 }, budget = 0.8,
        by = { nil, nil,
               { layout = { "SOS..SOS", "VVVVVVVVVV", "LLLLLLLLLL", "DDDDDDDDDD" }, seeps = { n = 3 } } } },
    -- The Sardine Run (2026-12-05, the owner: "Do 5 next", the events
    -- brainstorm): a bait ball of fry turns mid-water (attackers.lua
    -- Attackers.SARDINE), a meat each and outside the formation, so the wave
    -- never waits for it; touched, each fry rams as any fish does, so the
    -- ball is eaten by dashing through it.
    sardines = { shape = "top", sectors = { 1 }, budget = 0.7,
        by = { { layout = { "VVVVVVVV", "DDDDDDDD" }, sardines = { n = 32, r = 74 } },
               { layout = { "H.VVVV.H", "DDDDDDDD", "VVVVVVVV" }, sardines = { n = 40, r = 82 } },
               { layout = { "H.SVVS.H", "DDDDDDDDDD", "VVVVVVVVVV" }, sardines = { n = 48, r = 90 } } } },
    -- Battle Lines (W55, the owner's pick, "choreographed formations"):
    -- three lines of shooters, two deep and a row apart, each sliding the
    -- other way from the one before (swarm.lua Swarm.LINES; a slot's line,
    -- its block of rows); on the beat they fire a line at a time, the front
    -- line first, each with its gap (beat.lua), and the walls between. Their
    -- rows are not stretched with the depth, only their columns, so a line
    -- stays a line. Fewer dives: the lines hold.
    lines = { shape = "lines", sectors = { 2, 3 }, budget = 0.8, rows = true,
        by = { nil,
               { layout = { "PDDPDDPDDP", "DPDDPPDDPD", "..........", "DDPDDDDPDD", "VVDDVVDDVV", "..........", "PDDPDDPDDP", "DDVVDDVVDD" },
                 flank = { "PP", "VV", "DD", "VV", "PP" } },
               { layout = { "PDDPDDPDDP", "DPDDPPDDPD", "..........", "DDPDDDDPDD", "VVDDVVDDVV", "..........", "PDDPDDPDDP", "DDVVDDVVDD" },
                 flank = { "PP", "VV", "LL", "VV", "DD" } } },
        dive = 1.6 },
    -- Sweeping Columns (W55, the owner's picks, "choreographed formations"
    -- and "lanes and sweeps"): tall columns of fish from the top of the
    -- water to its floor, each resting at a wall and crossing to the other
    -- in turn (swarm.lua Swarm.COLUMNS); a column's missing places are its
    -- gap (gaps: the first missing place of each, gap of them). Be level
    -- with it as it passes, or dash through. A small formation above; its
    -- volleys slower (fire). n columns of rows places, x the depth's scale.
    columns = { shape = "columns", sectors = { 2, 3 }, budget = 0.8,
        by = { nil,
               { columns = { n = 2, rows = 12, gap = 3, gaps = { 3, 8 }, types = "DV" }, layout = { "VVVVVVVV", "DDDDDDDD" } },
               { columns = { n = 3, rows = 12, gap = 3, gaps = { 3, 8, 5 }, types = "DVP" }, layout = { "VVVVVVVVVV", "DDDDDDDDDD" } } },
        fire = 1.5 },
}
-- The biomes (2026-12-05, the owner's pick from the PLAN's proposal, step
-- A): each depth its own themed waves (THEMES' sectors) and a banner as it
-- opens (swarm.lua spawnWave, the first wave of each depth).
Waves.BIOMES = { "kelp_shallows", "lantern_twilight", "vent_abyss" }

-- A theme's and a biome's banner words (lang/en.lua "theme.<id>.*" and
-- "biome.<id>.*").
function Waves.themeName(id) return Lang.t("theme." .. id .. ".name") end
function Waves.themeBlurb(id) return Lang.t("theme." .. id .. ".blurb") end
function Waves.biomeName(id) return Lang.t("biome." .. id .. ".name") end
function Waves.biomeBlurb(id) return Lang.t("biome." .. id .. ".blurb") end
-- (Ghost Net left out: the owner, 2026-12-08, "Remove the Ghost Net"; its
-- THEMES entry and attackers.lua's net stay, dormant, for its tests.)
Waves.THEME_ORDER = { "ring", "bloom", "pack", "minefield", "spawning", "lanterns", "rise", "conga", "shieldwall", "convoy",
    "vents", "whalefall", "sardines", "seeps", "lines", "columns" }

-- The themes a depth's waves can be.
function Waves.pool(sector)
    local out = {}
    for _, id in ipairs(Waves.THEME_ORDER) do
        for _, s in ipairs(Waves.THEMES[id].sectors) do
            if s == sector then out[#out + 1] = id; break end
        end
    end
    return out
end

-- The themes wave n can be: its depth's (Waves.BIOMES), or in endless,
-- past the last depth, every theme with a deep form (its by[3]).
function Waves.poolFor(n)
    if n <= Waves.LAST_DEFINED then return Waves.pool(Waves.sector(n)) end
    local out = {}
    for _, id in ipairs(Waves.THEME_ORDER) do
        if Waves.THEMES[id].by[3] then out[#out + 1] = id end
    end
    return out
end

-- Whether wave n is a themed one (in endless, every one: Waves.STRUCTURED).
function Waves.isThemed(n)
    if n <= Waves.LAST_DEFINED then return Waves.THEMED[n] or false end
    return true
end

-- The run's themes: for each themed wave, one from its depth's pool, never
-- one already drawn in that depth (rng: the run's). { [wave] = theme id },
-- and for each its other route's theme (the owner's pick, 2026-12-04: each
-- route a theme and a water): another of the pool, one the depth has not
-- drawn where it can.
function Waves.drawThemes(rng, last)
    local out, used, alt = {}, {}, {}
    for n = 1, last or Waves.LAST_DEFINED do
        if Waves.isThemed(n) then
            local sec = (n > Waves.LAST_DEFINED) and "endless" or Waves.sector(n)
            used[sec] = used[sec] or {}
            local free = {}
            for _, id in ipairs(Waves.poolFor(n)) do if not used[sec][id] then free[#free + 1] = id end end
            if #free == 0 then free = Waves.poolFor(n) end
            local id = free[rng:random(#free)]
            used[sec][id] = true
            out[n] = id
        end
    end
    for n = 1, last or Waves.LAST_DEFINED do
        if out[n] then
            local sec, free = (n > Waves.LAST_DEFINED) and "endless" or Waves.sector(n), {}
            for _, id in ipairs(Waves.poolFor(n)) do if id ~= out[n] and not used[sec][id] then free[#free + 1] = id end end
            if #free == 0 then
                for _, id in ipairs(Waves.poolFor(n)) do if id ~= out[n] then free[#free + 1] = id end end
            end
            if #free > 0 then alt[n] = free[rng:random(#free)] end
        end
    end
    return out, alt
end

-- The routes to wave n: its theme and its other, in the order of the waters
-- offered (Calm's first), or nil when it is not themed.
function Waves.routes(run, n)
    local a, b = run and run.themes and run.themes[n], run and run.themeAlts and run.themeAlts[n]
    if a and b then return { a, b } end
    return nil
end

-- The route taken to wave n: its theme. A later themed wave of the same depth
-- that had it takes the one left (never the same theme twice in a depth),
-- and its other route is one it does not hold.
function Waves.takeRoute(run, n, id)
    local was = run.themes[n]
    run.themes[n] = id
    local sec = Waves.sector(n)
    for m = n + 1, n + 8 do
        if Waves.sector(m) == sec and run.themes[m] then
            if run.themes[m] == id then run.themes[m] = was end
            if run.themeAlts and run.themeAlts[m] == run.themes[m] then
                for _, t in ipairs(Waves.poolFor(m)) do
                    if t ~= run.themes[m] and t ~= id then run.themeAlts[m] = t; break end
                end
            end
        end
    end
end

-- Build wave n: copies the table entry (past wave 12, the last entry with a
-- growing budget and shrinking intervals) and lays out the slots. Slot x0 is
-- relative to the formation's centre line; y0 is relative to the back row.
-- theme (a Waves.THEMES id, or nil): the wave's theme, its layout and shape.
function Waves.build(n, theme)
    local src = TABLE[math.min(n, #TABLE)]
    local extra = math.max(0, n - #TABLE)
    local k = Waves.scale(n)
    local spec = {
        wave = n,
        scale = k,
        budget = math.floor((src.budget + extra * 12) * k * k * Waves.PRESSURE.BUDGET * Waves.budgetMul(n) + 0.5),
        dive = src.dive * 0.95 ^ extra * Waves.PRESSURE.TIMERS,
        fire = src.fire * 0.95 ^ extra * Waves.PRESSURE.TIMERS,
        snipe = src.snipe and src.snipe * 0.95 ^ extra or nil,
        mine = src.mine and src.mine * 0.95 ^ extra or nil,
        hook = src.hook and src.hook * 0.95 ^ extra or nil,
        rift = src.rift and src.rift * 0.95 ^ extra or nil,
        lob = src.lob and src.lob * 0.95 ^ extra or nil,
        pulse = src.pulse and src.pulse * 0.95 ^ extra or nil,
        beam = src.beam and src.beam * 0.95 ^ extra or nil,
        ambush = src.ambush and src.ambush * 0.95 ^ extra or nil,
        sweep = src.sweep and src.sweep * 0.95 ^ extra or nil,
        pilfer = src.pilfer and src.pilfer * 0.95 ^ extra or nil,
        coil = src.coil and src.coil * 0.95 ^ extra or nil,
        chain = src.chain and src.chain * 0.95 ^ extra or nil,
        ray = src.ray and src.ray * 0.95 ^ extra or nil,
        brood = src.brood,
        -- Past wave 12 (endless) the shadow crosses every other wave and gapes
        -- every fourth.
        shadow = (extra == 0 or n % 2 == 0) and src.shadow or nil,
        gape = (extra == 0 and src.gape) or (extra > 0 and n % 4 == 0) or nil,
        divers = src.divers + math.floor(extra / 2),
        school = math.min(10 + Waves.PRESSURE.SCHOOL,
            SCHOOL_SIZE[math.min(n, #SCHOOL_SIZE)] + Waves.PRESSURE.SCHOOL + math.floor(extra / 2)),
        mothership = src.mothership or false,
        speed = 1 + 0.03 * (n - 1),          -- flight speed multiplier
        slots = {},
    }
    if n >= Waves.STRUCTURED and require("beat").ON then    -- (the beat: beat.lua)
        spec.beat = { every = require("beat").every(n) }
    end
    local T = theme and Waves.THEMES[theme]
    local by = T and (T.by[Waves.sector(n)] or T.by[#T.by])
    if T and by then
        return Waves.themed(spec, src, T, by, k, theme)
    end
    for row, line in ipairs(widen(src.layout, k)) do
        local cols = #line
        for col = 1, cols do
            local kind = LETTER[line:sub(col, col)]
            if kind then
                spec.slots[#spec.slots + 1] = {
                    x0 = (col - (cols + 1) / 2) * Waves.COL_PITCH,
                    y0 = (row - 1) * Waves.ROW_PITCH,
                    row = row, col = col, type = kind, zone = "top",
                }
            end
        end
    end
    -- The flanks: a column on each wall (col 1 against it), mirrored.
    if src.flank then
        local fl = widen(src.flank, k)
        for _, zone in ipairs({ "left", "right" }) do
            for row, line in ipairs(fl) do
                for col = 1, #line do
                    local kind = LETTER[line:sub(col, col)]
                    if kind then
                        spec.slots[#spec.slots + 1] = { x0 = 0, y0 = 0, row = row, col = col, rows = #fl,
                            type = kind, zone = zone }
                    end
                end
            end
        end
    end
    -- The flanks' fish come on top of the wave's budget, not out of it.
    for _, s in ipairs(spec.slots) do
        if s.zone ~= "top" then spec.budget = spec.budget + 1 end
    end
    if spec.budget < #spec.slots then spec.budget = #spec.slots end
    return spec
end

-- A themed wave's spec: the wave's own pacing (spec, from its row src),
-- scaled by the theme, and the theme's slots in its shape.
-- A themed wave's own clocks (its `by` timers, the Convoy's carriers, the
-- vents) are set for its depth's first themed wave (THEME_REF) and come 5%
-- sooner every wave past it, the plain waves' pace past wave 12 (2026-12-05,
-- the owner: the new patterns should "adopt the quantity and speed of
-- replenishment that the previous waves exhibited"; they had stayed fixed,
-- in endless too).
Waves.THEME_REF = { 2, 6, 10 }
function Waves.themePace(n)
    return 0.95 ^ math.max(0, n - Waves.THEME_REF[Waves.sector(n)])
end

-- Parity with a plain wave (2026-12-05, the owner: "The new attack patterns
-- still haven't been buffed. Conga comes in slow and easy to kill with few
-- enemies"; before that: "Make sure new attack patterns also adopt the
-- quantity and speed of replenishment that the previous waves exhibited").
-- Measured, the themed waves held 25-90% of a plain wave's fish at once and
-- spent 61-91% of its budget. Now a themed wave holds at least PLACES of a
-- plain wave's places: short of them, the plain wave's own rows join behind
-- the theme's (the back row first), then its walls if the theme has none;
-- and it spends at least a plain wave's budget (Waves.themed). Its own
-- shape and trick are unchanged; a theme of some fish only (T.only, letters)
-- has the rows it is given in those fish, a drone or a diver for any other.
Waves.PARITY = { PLACES = 0.9 }
function Waves.parity(spec, T)
    local only
    local letters = (T and T.only) or (spec.beat and Waves.SUPPORT)
    if letters then
        only = {}
        for c in letters:gmatch(".") do only[LETTER[c]] = true end
    end
    local function kind(sl)
        if not only or only[sl.type] then return sl.type end
        return (sl.col % 2 == 0) and "diver" or "drone"
    end
    local plain = Waves.build(spec.wave)
    local want = math.ceil(Waves.PARITY.PLACES * #plain.slots)
    if #spec.slots >= want then return plain.budget end
    local rowsUsed, walls = 0, false
    for _, sl in ipairs(spec.slots) do
        if sl.zone == "top" then rowsUsed = math.max(rowsUsed, sl.row) end
        if sl.zone == "left" or sl.zone == "right" then walls = true end
    end
    local byRow, rows = {}, {}
    for _, sl in ipairs(plain.slots) do
        if sl.zone == "top" then
            if not byRow[sl.row] then byRow[sl.row] = {}; rows[#rows + 1] = sl.row end
            table.insert(byRow[sl.row], sl)
        end
    end
    table.sort(rows)
    for _, r in ipairs(rows) do
        if #spec.slots >= want then break end
        rowsUsed = rowsUsed + 1
        for _, sl in ipairs(byRow[r]) do
            spec.slots[#spec.slots + 1] = { x0 = sl.x0, y0 = (rowsUsed - 1) * Waves.ROW_PITCH, row = rowsUsed, col = sl.col,
                type = kind(sl), zone = "top", support = true }
        end
    end
    if #spec.slots < want and not walls then
        for _, sl in ipairs(plain.slots) do
            if sl.zone == "left" or sl.zone == "right" then
                spec.slots[#spec.slots + 1] = { x0 = 0, y0 = 0, row = sl.row, col = sl.col, rows = sl.rows, type = kind(sl),
                    zone = sl.zone, support = true }
            end
        end
    end
    return plain.budget
end

function Waves.themed(spec, src, T, by, k, id)
    spec.theme, spec.shape, spec.entry = id, T.shape, T.entry
    spec.budget = math.floor(spec.budget * (T.budget or 1) + 0.5)
    if T.fire then spec.fire = spec.fire * T.fire end
    if spec.beat then
        spec.beat.every = spec.beat.every * (T.fire or 1)
        if T.rows then spec.volleyRows, spec.beat.patterns = true, { "gap" } end
    end
    if T.dive then spec.dive = spec.dive * T.dive end
    local pace = Waves.themePace(spec.wave)
    for _, key in ipairs({ "mine", "pulse", "hook", "ambush", "snipe", "congaFire", "lob", "coil", "chain", "ray" }) do
        if by[key] then spec[key] = by[key] * Waves.PRESSURE.TIMERS * pace end
    end
    if by.brood then spec.brood = true end
    if by.convoy then spec.convoy = { n = by.convoy.n, escort = by.convoy.escort, pace = pace } end
    if by.vents then spec.vents = { n = by.vents.n, every = by.vents.every * pace } end
    if by.whalefall then spec.whalefall = { every = by.whalefall.every * pace, feed = by.whalefall.feed } end
    if by.sardines then spec.sardines = { n = by.sardines.n, r = by.sardines.r } end
    if by.seeps then spec.seeps = { n = by.seeps.n } end
    if by.net then spec.net = true end
    spec.slots = {}
    if T.shape == "conga" then
        for n, chain in ipairs(by.chains) do
            local len = math.floor(#chain * k + 0.5)
            for i = 1, len do
                local c = chain:sub((i - 1) % #chain + 1, (i - 1) % #chain + 1)
                spec.slots[#spec.slots + 1] = { zone = "conga", row = n, col = i, type = LETTER[c], x0 = 0, y0 = 0 }
            end
        end
    end
    if by.columns then
        local C = by.columns
        local rows = math.floor(C.rows * k + 0.5)
        local gap = math.max(1, math.floor(C.gap * k + 0.5))
        for c = 1, C.n do
            local g0 = math.floor(C.gaps[(c - 1) % #C.gaps + 1] * k + 0.5)
            for r = 1, rows do
                if r < g0 or r >= g0 + gap then
                    local ch = C.types:sub((r - 1) % #C.types + 1, (r - 1) % #C.types + 1)
                    spec.slots[#spec.slots + 1] = { zone = "column", col = c, row = r, count = rows, cols = C.n,
                        x0 = 0, y0 = 0, type = LETTER[ch] }
                end
            end
        end
    end
    if T.shape == "conga" and not by.layout then
        -- (chains alone)
    elseif T.shape == "ring" or T.shape == "ball" then
        for layer, ring in ipairs(by.rings) do
            local n = math.floor(ring.n * k + 0.5)
            for i = 1, n do
                local c = ring.types:sub((i - 1) % #ring.types + 1, (i - 1) % #ring.types + 1)
                spec.slots[#spec.slots + 1] = { zone = T.shape, row = layer, col = i, count = n,
                    r0 = ring.r * k, type = LETTER[c] }
            end
        end
    else
        local block, blank = 0, true                    -- (Battle Lines: a slot's line, its block of rows)
        for row, line in ipairs(T.rows and widenCols(by.layout, k) or widen(by.layout, k)) do
            local cols = #line
            local empty = not line:find("[^%.]")
            if not empty and blank then block = block + 1 end
            blank = empty
            for col = 1, cols do
                local kind = LETTER[line:sub(col, col)]
                if kind then
                    spec.slots[#spec.slots + 1] = { x0 = (col - (cols + 1) / 2) * Waves.COL_PITCH, y0 = (row - 1) * Waves.ROW_PITCH,
                        row = row, col = col, type = kind, zone = "top", line = T.rows and block or nil }
                end
            end
        end
        local flank = by.flank or (T.shape == "top" and src.flank) or nil
        if flank then
            local fl = widen(flank, k)
            for _, zone in ipairs({ "left", "right" }) do
                for row, line in ipairs(fl) do
                    for col = 1, #line do
                        local kind = LETTER[line:sub(col, col)]
                        if kind then
                            spec.slots[#spec.slots + 1] = { x0 = 0, y0 = 0, row = row, col = col, rows = #fl, type = kind, zone = zone }
                        end
                    end
                end
            end
        end
        spec.flanksOpen = T.shape == "pincer" or nil            -- (a pincer's walls come at once)
    end
    local plainBudget = Waves.parity(spec, T)
    for _, sl in ipairs(spec.slots) do                           -- (a wall's fish on top of the budget, as ever)
        if sl.zone == "left" or sl.zone == "right" then spec.budget = spec.budget + 1 end
    end
    spec.budget = math.max(spec.budget, plainBudget)             -- (at least a plain wave's: Waves.PARITY)
    if spec.budget < #spec.slots then spec.budget = #spec.slots end
    return spec
end

-- The Threat's fish factor (threat.lua Threat.fishFactor: x0.70 at Threat 0
-- up to x1.00 at Threat 5, the owner, 2026-12-06) and the Threat rules'
-- bigger shoals, applied to a built wave's fish in ONE place, here, for
-- every kind of wave (plain, themed, endless): swarm.lua spawnWave calls it.
-- The wave's budget, the fish it spends in all (its formation's places and
-- the reinforcements; never below its places), times both; the Convoy's
-- escorts and the Sardine Run's ball, fish a wave holds outside the budget,
-- times the Threat's factor. Whole fish, rounded to the nearest, a school or
-- an escort never under one. The bosses and champions are no part of it.
function Waves.thin(spec, budgetMul, fishMul)
    budgetMul, fishMul = budgetMul or 1, fishMul or 1
    spec.budget = math.max(#spec.slots, math.floor(spec.budget * budgetMul * fishMul + 0.5))
    if spec.convoy and fishMul ~= 1 then
        local n = math.max(1, math.floor(#spec.convoy.escort * fishMul + 0.5))
        spec.convoy.escort = spec.convoy.escort:sub(1, n)
    end
    if spec.sardines and fishMul ~= 1 then
        spec.sardines.n = math.max(1, math.floor(spec.sardines.n * fishMul + 0.5))
    end
    return spec
end

-- How many times today's fish wave n holds with the pace table (its plain
-- form's budget, walls included, over the same with the table's entry at 1):
-- the meat a wave brings grows by it, so the level cost does too (game.lua
-- Game.levelNeed), keeping the levels at about the waves they came at. With
-- a Threat level (threat), times that level's fish factor: a run at Threat 0
-- holds 0.70 of the fish, brings 0.70 of the meat, and its levels and shop
-- cost 0.70 of the meat. (Without one, the base wave table's.)
local scaleCache = {}
function Waves.fishScale(n, threat)
    local f = threat and require("threat").fishFactor(threat) or 1
    return Waves.baseScale(n) * f
end

function Waves.baseScale(n)
    n = math.max(1, n or 1)
    local mul = Waves.budgetMul(n)
    local c = scaleCache[n]
    if c and c.mul == mul and c.p == Waves.PRESSURE.BUDGET then return c.scale end
    local src = TABLE[math.min(n, #TABLE)]
    local k = Waves.scale(n)
    local base = (src.budget + math.max(0, n - #TABLE) * 12) * k * k * Waves.PRESSURE.BUDGET
    local spec = Waves.build(n)
    local walls = spec.budget - math.floor(base * mul + 0.5)
    local scale = spec.budget / (math.floor(base + 0.5) + walls)
    scaleCache[n] = { mul = mul, p = Waves.PRESSURE.BUDGET, scale = scale }
    return scale
end

return Waves
