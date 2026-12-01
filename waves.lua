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

local Waves = {}

Waves.COL_PITCH = 54
Waves.ROW_PITCH = 44
Waves.TOP = 100            -- centre y of the back row
Waves.LAST_DEFINED = 12

local LETTER = { D = "drone", V = "diver", P = "plated", S = "sniper", U = "sporepuff",
                 B = "spineburr", L = "lanternfish", H = "hookfang",
                 O = "bombardier", J = "pulsejelly", T = "torchfin", A = "shadowfin",
                 W = "bellshell", Y = "brooder" }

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
      layout = { ".HST..TSH.", "PPOBPJBOPP", "VVVVVVVVVV", "LLLLLLLLLL", "DDUDDDDUDD" }, flank = { "PD", "VV", "LL", "DD" } },
    { budget = 80, dive = 1.9, fire = 1.8, divers = 3, snipe = 4.2, mothership = true, mine = 6.0, hook = 5.5,
      lob = 4.2, pulse = 5.0, beam = 6.6, sweep = 8.0, pilfer = 10.5,
      layout = { ".HSTSSTSH.", "OPWJBBJWPO", "VVVVVVVVVV", "VVDDDDDDVV", "LLLLLLLLLL", "DUDDUUDDUD" },
      flank = { "PP", "VV", "LL", "DD", "VV" } },
    { budget = 88, dive = 1.8, fire = 1.7, divers = 3, snipe = 4.0, mothership = true, mine = 5.5, hook = 5.2,
      lob = 4.0, pulse = 4.8, beam = 6.3, ambush = 8.0, sweep = 7.5, pilfer = 10,
      layout = { "AS.HSSHTSA", "PWOJBBJOWP", "VVVVVVVVVV", "LLLLLLLLLL", "DUDDUUDDUD", "DD.DDDD.DD" },
      flank = { "PP", "VV", "LL", "DD", "VV" } },
    { budget = 96, dive = 1.7, fire = 1.6, divers = 3, snipe = 3.6, mothership = true, mine = 5.0, hook = 5.0,
      lob = 3.9, pulse = 4.6, beam = 6.0, ambush = 7.5, sweep = 7.2, pilfer = 9.5, brood = true,
      layout = { "SATHSSHTAS", "POWJBBJWOP", "VVVVVVVVVV", "VVYLLLLYVV", "DUDUDDUDUD", "LLLLLLLLLL" },
      flank = { "PP", "VV", "LL", "DD", "VV" } },
    -- The Abyss: every species, the Riftworms from wave 10, the giant shadow
    -- on 11 and 12 (its gape on 12).
    { budget = 104, dive = 1.6, fire = 1.5, divers = 4, snipe = 3.4, mothership = true, mine = 5.0, hook = 4.8,
      lob = 3.8, pulse = 4.5, beam = 5.8, ambush = 7.0, sweep = 7.0, pilfer = 9, brood = true,
      layout = { "SATHSSHTAS", "POJBWWBJOP", "VVVVVVVVVV", "VVYLLLLYVV", "DDDDDDDDDD", "LLLLLLLLLL" },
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
      layout = { "SATHSSHTAS", "POJBWWBJOP", "VVVVVVVVVV", "VVYVVVVYVV", "LLLLLLLLLL", "DDDDDDDDDD" },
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

-- Build wave n: copies the table entry (past wave 12, the last entry with a
-- growing budget and shrinking intervals) and lays out the slots. Slot x0 is
-- relative to the formation's centre line; y0 is relative to the back row.
function Waves.build(n)
    local src = TABLE[math.min(n, #TABLE)]
    local extra = math.max(0, n - #TABLE)
    local k = Waves.scale(n)
    local spec = {
        wave = n,
        scale = k,
        budget = math.floor((src.budget + extra * 12) * k * k * Waves.PRESSURE.BUDGET + 0.5),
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

return Waves
