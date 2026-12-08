-- Reef Reaper -- fusions: the body's duos (the systems synthesis, 2026-12-02,
-- the owner's pick: "attune and fuse"; research/systems-review.md 4.2,
-- local; attunement, a gem more for a part whose cards share a family, was
-- cut on 2026-12-05, and a part's pair means this alone). Pure Lua: no LOVE
-- calls.
--
-- A part's places are a pair. When a part holds two cards whose families
-- make one of the duos below (a bridge card counts for both its families),
-- they are a pair (three cards or more can make several: whichever is at
-- III + III first fuses, the owner, 2026-12-07, and a part fuses once);
-- once both are at III they fuse (the owner, 2026-12-04:
-- "it shouldn't be when the creature molts, the player should be able to
-- fuse the parts by getting both to tier 3"; it was at the next molt): the
-- two take one place between them (the part grows a place free) and the
-- duo's rule turns on. Both cards keep their own effects. Selling or
-- replacing either breaks the fusion. Seven duos first (the owner's pick):
-- a ring, each family in two. Numbers are Estimates. A run without fusions
-- yet (a new profile: milestones.lua) has no pairs, so nothing fuses, shows
-- or is offered.

local Fuse = {}

local Families = require("families")
local Lang = require("lang")

Fuse.DUOS = {
    caustic_rot = { fams = { "VENOM", "ACID" } },
    pearl_lance = { fams = { "ACID", "SHELL" } },
    ironjaw     = { fams = { "SHELL", "BLOOD" } },
    razor_wake  = { fams = { "BLOOD", "INK" } },
    decoy_brood = { fams = { "INK", "SPORE" } },
    glow_brood  = { fams = { "SPORE", "LIGHT" } },
    neurotoxin  = { fams = { "LIGHT", "VENOM" } },
}
-- A fusion's name and rule (lang/en.lua "fusion.<id>.*"; a creature's own
-- rule "fusion.<id>.alt.<creature>" when it has one: Pearl Lance, W74).
function Fuse.name(id) return Lang.t("fusion." .. id .. ".name") end
function Fuse.text(id, creature)
    local alt = creature and ("fusion." .. id .. ".alt." .. creature)
    if alt and Lang.has(alt) then return Lang.t(alt) end
    return Lang.t("fusion." .. id .. ".text")
end
Fuse.ORDER = { "caustic_rot", "pearl_lance", "ironjaw", "razor_wake", "decoy_brood", "glow_brood", "neurotoxin" }
Fuse.N = {
    rotEvery = 1,                   -- Caustic Rot: s a corrode stack
    lanceR = 36, lanceTime = 2,     -- Pearl Lance: the acid a shell leaves
    ironjaw = 0.10,                 -- Ironjaw: a layer's share more on dash bites
    wakeTime = 1.5, wakeR = 30,     -- Razor Wake
    wakeBleed = 2,                  -- s a wake's wound bleeds
    decoySpores = 2, decoyInk = 2,  -- Decoy Brood: spores, and s of ink
    glowPara = 0.3,                 -- Glow Brood
    neuroPara = 0.5,                -- Neurotoxin: a full-poison fish's paralysis
}

-- The duo two families make, or nil.
function Fuse.duoOf(f1, f2)
    for _, id in ipairs(Fuse.ORDER) do
        local d = Fuse.DUOS[id]
        if (d.fams[1] == f1 and d.fams[2] == f2) or (d.fams[1] == f2 and d.fams[2] == f1) then return id end
    end
    return nil
end

-- The duo two cards make (any of their families), or nil.
function Fuse.duoOfCards(a, b)
    for _, f1 in ipairs(Families.list(a)) do
        for _, f2 in ipairs(Families.list(b)) do
            local d = (f1 ~= f2) and Fuse.duoOf(f1, f2)
            if d then return d end
        end
    end
    return nil
end

local function grownIn(state, slot)
    local Body = require("body")
    local out = {}
    for id in pairs(state.items or {}) do
        if Body.slot(id) == slot then out[#out + 1] = id end
    end
    table.sort(out)                                             -- (the same pair every time)
    return out
end

-- Whether fusion f (in part slot) still stands: both its cards grown there.
local function stands(state, slot, f)
    local Body = require("body")
    return state.items and state.items[f.a] and state.items[f.b]
        and Body.slot(f.a) == slot and Body.slot(f.b) == slot
end

-- Whether the run has fusions (milestones.lua).
function Fuse.open(state) return require("milestones").runHas(state, "fusions") end

-- Every pair not yet fused, in the parts with no fusion: { { slot, a, b,
-- duo } }. The first of a part's pairs with both at III fuses (Fuse.check).
function Fuse.ready(state)
    local out = {}
    if not Fuse.open(state) then return out end
    for _, slot in ipairs(require("body").ORDER) do
        if not (state.fusions and state.fusions[slot]) then
            local list = grownIn(state, slot)
            for i = 1, #list - 1 do
                for j = i + 1, #list do
                    local d = Fuse.duoOfCards(list[i], list[j])
                    if d then out[#out + 1] = { slot = slot, a = list[i], b = list[j], duo = d, order = #out + 1 } end
                end
            end
        end
    end
    return out
end

-- The tier a pair's cards must both reach to fuse.
Fuse.TIER = 3

local function tierOf(state, id) return require("cards").tier(state.items, id) end

-- When card id was grown (pool.lua Pool.take); a card from before the
-- record (an older saved run) counts as grown before any that has one.
local function grownAt(state, id) return (state.grownAt and state.grownAt[id]) or 0 end

-- A part's pair whose two cards are both at Fuse.TIER fuses, one a part
-- (game.lua applyUpgrades runs this after any card changes, so the first
-- pair there is the one that fuses). Two that get there at once (the card
-- they share reached III last): the one whose other card was grown first
-- (the owner's pick, 2026-12-07), then by card id. Returns the fusions made.
function Fuse.check(state)
    local made = {}
    local pairs_ = Fuse.ready(state)
    -- A pair's cards' turns, earlier first: two pairs sharing a card differ
    -- in the other, so comparing (earlier, later) puts the pair whose other
    -- card was grown first ahead, whichever of them the shared card is.
    local function turns(f)
        local ta, tb = grownAt(state, f.a), grownAt(state, f.b)
        return math.min(ta, tb), math.max(ta, tb)
    end
    table.sort(pairs_, function(x, y)
        if x.slot ~= y.slot then return x.order < y.order end
        local x1, x2 = turns(x)
        local y1, y2 = turns(y)
        if x1 ~= y1 then return x1 < y1 end
        if x2 ~= y2 then return x2 < y2 end
        return x.order < y.order
    end)
    for _, f in ipairs(pairs_) do
        if not (state.fusions and state.fusions[f.slot])
            and tierOf(state, f.a) >= Fuse.TIER and tierOf(state, f.b) >= Fuse.TIER then
            state.fusions = state.fusions or {}
            state.fusions[f.slot] = { a = f.a, b = f.b, duo = f.duo }
            made[#made + 1] = f
        end
    end
    if #made > 0 then Fuse.refresh(state) end
    return made
end

-- A pair's progress: the tiers of its two cards (for the part's label).
function Fuse.tiers(state, f) return tierOf(state, f.a), tierOf(state, f.b) end

-- Whether card id's part can still make a fusion in this run: the run has
-- fusions, the part is open, and none has fused there (one a part). Every
-- word and mark about a fusion to come asks this.
function Fuse.possible(state, id)
    local Body = require("body")
    local slot = Body.slot(id)
    if not slot or not Fuse.open(state) or not Body.isOpen(state, slot) then return false end
    return not (state.fusions and state.fusions[slot])
end

-- The grown cards a card id (not grown) would pair with in its part, and
-- the duo each makes: { { partner, duo, out } }. out: growing id (with
-- variant) would take that partner off the full part (body.lua), so the two
-- pair only if another card makes room first.
function Fuse.partnersFor(state, id, variant)
    local Body = require("body")
    local out = {}
    if not Fuse.possible(state, id) then return out end
    local leaves = Body.replaces(state, id, variant)
    for _, other in ipairs(grownIn(state, Body.slot(id))) do
        local d = (other ~= id) and Fuse.duoOfCards(id, other)
        if d then out[#out + 1] = { partner = other, duo = d, out = other == leaves } end
    end
    return out
end

-- The pair growing card id would make, or nil: the shop's amber dashes (the
-- owner, 2026-12-07: they showed where a full part gave up the very partner).
-- Of several partners, the highest tier (then by card id): the one the card
-- would fuse with first, as Fuse.check takes them.
function Fuse.mark(state, id, variant)
    local best, bestTier
    for _, p in ipairs(Fuse.partnersFor(state, id, variant)) do
        local tier = tierOf(state, p.partner)
        if not p.out and (not best or tier > bestTier) then best, bestTier = p, tier end
    end
    return best
end

-- The duos a family makes, and with which family: { { duo, with } }.
function Fuse.duosOf(fam)
    local out = {}
    for _, id in ipairs(Fuse.ORDER) do
        local d = Fuse.DUOS[id]
        if d.fams[1] == fam then out[#out + 1] = { duo = id, with = d.fams[2] }
        elseif d.fams[2] == fam then out[#out + 1] = { duo = id, with = d.fams[1] } end
    end
    return out
end

-- Drop fusions whose cards went; note the duos standing (state.duos).
function Fuse.refresh(state)
    state.duos = {}
    for slot, f in pairs(state.fusions or {}) do
        if stands(state, slot, f) then state.duos[f.duo] = true else state.fusions[slot] = nil end
    end
end

-- The standing fusion card id is in, and its part, or nil (a fused pair is
-- one combined card: the owner, 2026-12-04; it sells as one and never goes
-- to the tray or makes room: shop.lua, body.lua).
function Fuse.ofCard(state, id)
    for slot, f in pairs(state.fusions or {}) do
        if (f.a == id or f.b == id) and stands(state, slot, f) then return f, slot end
    end
    return nil
end

-- A place more in a part whose pair has fused (they take one place).
function Fuse.places(state, slot)
    local f = state.fusions and state.fusions[slot]
    return (f and stands(state, slot, f)) and 1 or 0
end

function Fuse.has(state, duo) return state.duos and state.duos[duo] or false end

-- ---------------------------------------------------------------------------
-- The duos' rules (hooks from game.lua, cardfx.lua and traits.lua).

local function api() return require("traits").api() end

-- One tick of a poisoned fish (game.lua tickStatus): how much faster its
-- poison runs, and Caustic Rot's stacks.
function Fuse.poisonTick(state, a, dt)
    if not state.duos then return 1 end
    if state.duos.caustic_rot then
        a.rotT = (a.rotT or 0) + dt
        if a.rotT >= Fuse.N.rotEvery then
            a.rotT = a.rotT - Fuse.N.rotEvery
            require("marks").corrode(state, a, 1)
        end
    end
    if state.duos.neurotoxin and (a.para or 0) > 0 then return 2 end
    return 1
end

-- Pearl Lance on fish a, hit by a shell (or by the Tiger's gorging bite or
-- the Anglerfish's wide pulse, its shell: W74): corrode 1, and acid behind.
function Fuse.lanceHit(state, a)
    if not (state.duos and state.duos.pearl_lance) or not a or a.dead then return end
    require("marks").corrode(state, a, 1)
    require("cardfx2").pool(state, a.cx, a.cy, Fuse.N.lanceR, Fuse.N.lanceTime, 1, 0, "pearl_lance")
end

-- A hit of yours on fish a (cardfx.lua onHit).
function Fuse.onHit(state, a, glob)
    local D = state.duos
    if not D or not a or a.dead then return end
    local Marks = require("marks")
    if glob and glob.shell then Fuse.lanceHit(state, a) end
    if glob and glob.spore then
        if D.decoy_brood then Marks.ink(state, a, Fuse.N.decoyInk) end
        if D.glow_brood then Marks.paralyse(state, a, Fuse.N.glowPara) end
    end
    local full = require("game").VENOM_STACKS + require("traits").venomCap(state)
    if D.neurotoxin and a.venom and (a.venomStacks or 0) >= full then
        Marks.paralyse(state, a, Fuse.N.neuroPara)
    end
end

-- A fish died (cardfx.lua onKill; bite "dash" for a dash bite's).
function Fuse.onKill(state, a, bite)
    local D = state.duos
    if not D then return end
    if D.decoy_brood and require("marks").inked(a) then
        require("cardfx").spores(state, a.cx, a.cy, Fuse.N.decoySpores, "decoy_brood")
    end
    if D.glow_brood and (a.para or 0) > 0 then
        require("cardfx").spores(state, a.cx, a.cy, 1, "glow_brood")
    end
    if D.ironjaw and bite == "dash" and require("health").whole(state) then
        require("cardfx2").loadShell(state, a.cx, a.cy)
    end
end

-- How much harder a dash bite hits (game.lua dashBite): Ironjaw.
function Fuse.biteMul(state)
    if not (state.duos and state.duos.ironjaw) then return 1 end
    return 1 + Fuse.N.ironjaw * require("health").grownLayers(state)   -- (each 10 most chitin; W73: was the chitin left)
end

-- A dash ended at (x, y), from (fx, fy) (cardfx.lua dashEnd): Razor Wake's
-- wake along it, as pools.
Fuse.N.wakeEvery = 40
function Fuse.dashEnd(state, fx, fy, x, y)
    if not (state.duos and state.duos.razor_wake) then return end
    local pools = state.trait and state.trait.pools
    if not pools then return end
    local dx, dy = x - fx, y - fy
    local k = math.floor(math.sqrt(dx * dx + dy * dy) / Fuse.N.wakeEvery) + 1
    for i = 0, k - 1 do
        local u = (k == 1) and 1 or i / (k - 1)
        pools[#pools + 1] = { x = fx + dx * u, y = fy + dy * u, r = Fuse.N.wakeR, t = Fuse.N.wakeTime,
            life = Fuse.N.wakeTime, dps = 0, kind = "blood", src = "razor_wake", wound = Fuse.N.wakeBleed, hit = {} }
    end
end

-- A wake pool's fish (traits.lua pools): wounded once, an inked one twice.
function Fuse.wound(state, pool, a)
    if pool.hit[a] then return end
    pool.hit[a] = true
    local X = require("cardfx2")
    X.bleed(state, a, pool.src, pool.wound)
    if require("marks").inked(a) then X.bleed(state, a, pool.src, pool.wound) end
end

return Fuse
