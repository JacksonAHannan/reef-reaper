-- Reef Reaper -- marks: what a hit can leave on a fish (the card set, phase
-- D; research/card-set.md 1.1-1.2, local, and the owner's answers,
-- 2026-11-30). Pure Lua: no LOVE calls.
--
-- Each mark is its own status, so a card that paralyses or turns a fish no
-- longer poisons it too (the Glass Medusa's sting, her kit, still does all
-- three: game.lua stingFish):
--   poison    stacks (game.lua Game.poison, VENOM_*)
--   corrode   stacks, up to CORRODE_MAX: each makes the fish take
--             CORRODE_EACH more from everything, for its time (Acid's mark;
--             the owner: damage in 10% steps, per-stack ramps 10% a stack)
--   paralyse  the fish is held still (a.para); never the mothership or a boss
--             (a boss part: a.boss, game.lua partTarget)
--   ink       the fish can't fire at you for its time: what it fires goes at
--             the nearest other fish instead, as your shot (Crossfire, the
--             owner's pick, 2026-12-01), and it has lost you: its dives go
--             where you were as it was inked. Ink in the water, the clouds,
--             and Ink's ranks: ink.lua (the owner's rework, 2026-12-04).
--   turn      the fish attacks its own school until it kills one (a.frenzy);
--             it bites for TURN_BITE x your damage (the owner: "A fixed bite
--             scaled by your damage"), the Medusa's frenzy too

local Marks = {}

Marks.CORRODE_EACH, Marks.CORRODE_MAX, Marks.CORRODE_TIME = 0.10, 5, 4
Marks.TURN_BITE = 2                 -- a turned fish's bite, x your damage (an Estimate)

local B = {}
function Marks.bind(t) for k, v in pairs(t) do B[k] = v end end

local function immune(a) return a.type == "mothership" or a.boss end

-- Add poison stacks (each refreshes the poison's time).
function Marks.poison(state, a, stacks)
    for _ = 1, stacks or 1 do B.poison(state, a) end
end

-- Add corrode stacks; the time refreshes to the longest.
function Marks.corrode(state, a, stacks, time)
    local X = require("cardfx2")                                -- Deep Corrosion (the expansion's Crest)
    local cap = Marks.CORRODE_MAX + X.corrodeExtra(state)
    a.corrodeStacks = math.min(cap, (a.corrodeStacks or 0) + (stacks or 1))
    a.corrodeT = math.max(a.corrodeT or 0, time or Marks.CORRODE_TIME, X.corrodeTime(state))
end

-- How much more fish a takes from everything while corroded, as a multiplier.
function Marks.corrodeMul(a)
    if (a.corrodeT or 0) > 0 then return 1 + Marks.CORRODE_EACH * (a.corrodeStacks or 0) end
    return 1
end

-- Hold a fish still for time s (the longest wins). False when it can't be.
function Marks.paralyse(state, a, time)
    if immune(a) then return false end
    time = time + require("cardfx2").paraLonger(state)        -- Eye of the Storm III
    a.para = math.max(a.para or 0, time)
    B.emit(state, "paralyse", a.cx, a.cy, { enemy = a })
    return true
end

-- Ink a fish for time s: it fires on its own school (Crossfire) and has
-- lost you (lostX, lostY: where you were). Newly inked, with Sepia Spit III
-- grown, it fires at once (ink.lua panic). inkAt: when it was last inked
-- (Far Sight III runs a hit's ink on: cardfx.lua).
function Marks.ink(state, a, time)
    if a.boss then return end                                  -- (never a boss: the owner, 2026-12-07)
    local fresh = not Marks.inked(a)
    a.inkT = math.max(a.inkT or 0, time)
    a.inkAt = (state.run and state.run.time) or 0
    if fresh then
        if B.playerCenter then a.lostX, a.lostY = B.playerCenter(state) end
        if state.items and require("cards").tier(state.items, "sepia_spit") >= 3 then require("ink").panic(state, a) end
    end
end
function Marks.inked(a) return (a.inkT or 0) > 0 end

-- Turn a fish on its school (no poison). False when it can't be, or is
-- turned already.
function Marks.turn(state, a)
    if a.frenzy or a.type == "mothership" or a.boss then return false end
    a.maxHp = a.maxHp or a.hp
    a.frenzy, a.frenzyCD = B.FRENZY_TIME, 0.15
    B.emit(state, "frenzy", a.cx, a.cy, { enemy = a })
    return true
end

-- A turned fish's bite on its prey: TURN_BITE x your damage (an older form
-- still swallows a younger whole).
function Marks.turnBite(state, biter, prey)
    prey.turnBitAt = state.waveTime or 0                         -- (Puppeteer's Eye III: cardfx2.lua)
    if (biter.form or 1) > (prey.form or 1) then return prey.maxHp or prey.hp end
    return Marks.TURN_BITE * state.stats.damage * B.damageMul(state) * require("cardfx2").turnMul(state)
end

-- Each tick: the marks' times run down.
function Marks.tick(a, dt)
    if a.corrodeT then
        a.corrodeT = a.corrodeT - dt
        if a.corrodeT <= 0 then a.corrodeT, a.corrodeStacks = nil, nil end
    end
    if a.inkT then
        a.inkT = a.inkT - dt
        if a.inkT <= 0 then a.inkT, a.lostX, a.lostY = nil, nil, nil end
    end
end

return Marks
