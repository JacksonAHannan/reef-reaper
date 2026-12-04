-- Reef Reaper -- the shop's Crest cards (the owner, 2026-12-02: "We need to
-- create more 'crest' cards"; their picks: research/crest-cards.md, local).
-- Pure Lua: no LOVE calls.
--
-- The Crest held only keystones, one a run from a boss, so its second place
-- never filled. These are bought in the shop like any part's cards, two a
-- family (cards.lua CREST_SHOP):
--   * the crest flashes (common): every 10th hit flashes your crest in its
--     family's colour, putting that family's mark on the fish around the one
--     hit (Crest.onHit, from cardfx2.lua crestHit, as Thunderclap counts).
--     (They flashed on a dash's first bite until the systems synthesis,
--     2026-12-02: the dash is the Fins' job, rules and counts the Crest's.)
--   * the banners (rare, offered from the family's rank 2: pool.lua
--     needsRank): each tier makes one more of the family's rank rules
--     stronger. The rules read Crest.banner (traits.lua, cardfx.lua,
--     marks.lua, game.lua).

local Crest = {}

local function tier(state, id) return require("cards").tier(state.items, id) end
local function api() return require("traits").api() end

-- The flashes, by tier (r: px around the fish hit; Pearl's and the wipe
-- around you). Every number is an Estimate.
Crest.EVERY = 10
Crest.FLASH = {
    wasp_crest     = { family = "VENOM", r = { 90, 90, 130 }, stacks = { 1, 2, 3 } },
    bile_crest     = { family = "ACID", r = { 90, 90, 130 }, stacks = { 1, 2, 2 },
                       pool = { r = 56, time = 2, corrode = 1 } },
    lamp_crest     = { family = "LIGHT", r = { 90, 90, 130 }, para = { 0.3, 0.5, 0.5 }, light = 2 },
    puffball_crest = { family = "SPORE", spores = { 1, 2, 3 } },
    sepia_crest    = { family = "INK", r = { 90, 130, 130 }, ink = 2, wipe = 60 },
    red_crest      = { family = "BLOOD", r = { 90, 90, 130 }, bleed = { 2, 3, 3 } },
    pearl_crest    = { family = "SHELL", r = { 60, 90, 90 } },
}
Crest.FLASH_ORDER = { "wasp_crest", "bile_crest", "lamp_crest", "puffball_crest", "sepia_crest", "red_crest", "pearl_crest" }

-- The banners: each family's, and the rank rules' numbers under one.
Crest.BANNER = { VENOM = "venom_banner", ACID = "acid_banner", LIGHT = "light_banner", SPORE = "spore_banner",
                 INK = "ink_banner", BLOOD = "blood_banner", SHELL = "shell_banner" }
Crest.B = {
    virulence = 4,            -- Venom 2: poison stacks this much higher (was 2)
    contagionAll = true,      -- Venom 4: a dying fish passes all its poison (was half)
    plagueEvery = 1,          -- Venom 6: s between spreads (was 2)
    acidPoolTime = 4,         -- Acid 2: Corrosive Maw's pools burn this long (was 2.5)
    brittleR = 80,            -- Acid 4: the shatter is the whole hit, within this (was half, 50 px)
    seaCorrode = 2,           -- Acid 6: Corrosive Sea's pools corrode this much more (was 1)
    lures = 2,                -- Light 2: Abyssal Lantern's lures (was 1)
    paraTaken = 1.8,          -- Light 4: paralysed fish take this much (was 1.5)
    conduct = 2,              -- Light 6: Conduct paralyses this many (was 1)
    sporeEvery = 5,           -- Spore 2: Spore Mother's every nth kill (was 8)
    seeded = 5,               -- Spore 4: a turned fish bursts into this many spores (was 3)
    turncoat = 3,             -- Spore 6: fish turned at a wave's start (was 1)
    spillMul = 1.5,           -- Ink 2: Spilled Ink's clouds this much wider and longer (the Ink rework, 2026-12-04)
    coverMul = 2,             -- Ink 4: Cover's first hit out of ink (was 1.5)
    inkSplash = 40,           -- Ink 6: a taken shot's ink inks the fish within this too
    frenzy = 1.6,             -- Blood 2: s more for a kill chain (was 0.8)
    bloodrush = 6,            -- Blood 4: the chain's floor (was 3)
    apexBoss = 3,             -- Blood 6: dash bites and the Jaw on bosses (was 2)
    reefPara = 2, reefR = 300,   -- Shell 2: a crack paralyses this long, this far (was 1 s, 220 px)
    crownEvery = 4, crownTimes = 2,   -- Shell 4: a layer every nth shell, this often a wave (was 5th, once)
    sendPierce = 2,           -- Shell 6: the spat-back shot pierces this many before the last (3 fish)
}

-- Whether the banner of family fam strengthens its rank-step rule: tier I
-- the rank-2 rule, II the rank-4 one too, III all three, each once the
-- family has reached that rank.
local STEP_TIER = { [2] = 1, [4] = 2, [6] = 3 }
function Crest.banner(state, fam, step)
    local id = Crest.BANNER[fam]
    if not id or tier(state, id) < (STEP_TIER[step] or 99) then return false end
    return require("traits").rank(state, fam, step)
end

-- A banner's number for the rule at fam's rank step: the banner's, or base.
function Crest.num(state, fam, step, key, base)
    if Crest.banner(state, fam, step) then return Crest.B[key] end
    return base
end

-- Every hit of yours on fish a (cardfx2.lua crestHit): every EVERY-th, each
-- crest flash grown flashes.
function Crest.onHit(state, a)
    local grown = false
    for _, id in ipairs(Crest.FLASH_ORDER) do if tier(state, id) > 0 then grown = true; break end end
    if not grown then return end
    state.crestHits = (state.crestHits or 0) + 1
    if state.crestHits < Crest.EVERY then return end
    state.crestHits = 0
    Crest.flash(state, a)
end

-- The flashes, round fish a (and round you for the swallow, the wipe and
-- the light).
function Crest.flash(state, a)
    local A = api()
    local Marks = require("marks")
    local X = require("cardfx2")
    local x, y = a.cx, a.cy
    local px, py = A.playerCenter(state)
    for _, id in ipairs(Crest.FLASH_ORDER) do
        local n = tier(state, id)
        if n > 0 then
            local F = Crest.FLASH[id]
            local r = F.r and F.r[n]
            local light, got
            if id == "wasp_crest" then
                X.near(state, x, y, r, function(o) Marks.poison(state, o, F.stacks[n]) end)
            elseif id == "bile_crest" then
                X.near(state, x, y, r, function(o) Marks.corrode(state, o, F.stacks[n]) end)
                if n >= 3 then X.pool(state, x, y, F.pool.r, F.pool.time, F.pool.corrode, 0, id) end
            elseif id == "lamp_crest" then
                X.near(state, x, y, r, function(o) Marks.paralyse(state, o, F.para[n]) end)
                light = n >= 3 and F.light or nil
            elseif id == "puffball_crest" then
                require("cardfx").spores(state, x, y, F.spores[n], id, n >= 3)
            elseif id == "sepia_crest" then
                X.near(state, x, y, r, function(o) Marks.ink(state, o, F.ink) end)
                if n >= 3 then require("ink").cloud(state, px, py, F.wipe, 2) end   -- III: a cloud on you (the Ink rework; was a wipe)
            elseif id == "red_crest" then
                X.near(state, x, y, r, function(o) X.bleed(state, o, id, F.bleed[n]) end)
                if n >= 3 and (state.chain or 0) > 0 then state.chainTimer = state.stats.chainWindow end
            elseif id == "pearl_crest" then
                -- (A hit is inside the shot pass, which must not see the shot
                -- list shrink: the swallow comes at the next tick.)
                local load = n >= 3
                X.wipeLater(state, px, py, r, nil, function(k)
                    if load then for _ = 1, k do X.loadShell(state, px, py) end end
                end)
            end
            local ex, ey = x, y
            if id == "pearl_crest" or id == "lamp_crest" then ex, ey = px, py end   -- (round you)
            A.emit(state, "crestflash", ex, ey, { family = F.family, radius = r or 90, light = light, swallowed = got })
        end
    end
end

return Crest
