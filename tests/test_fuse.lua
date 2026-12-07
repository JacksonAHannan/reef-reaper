-- Fusions (the systems synthesis, 2026-12-02, the owner's pick: "attune and
-- fuse"): two cards in a part whose families make a duo fuse once both are
-- at III (the owner, 2026-12-04: "it shouldn't be when the creature molts";
-- it was at the molt), taking one place between them, and the duo's rule
-- turns on (fuse.lua).
local Fuse = require("fuse")
local Pool = require("pool")
local Body = require("body")
local Marks = require("marks")
local CardFx = require("cardfx")
local Game = require("game")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function grown(ids, creature)
    local g = H.started(1, creature)
    H.calm(g)
    g.aliens, g.bullets, g.budgetLeft = {}, {}, 99
    g.fireCooldown = math.huge
    for _, id in ipairs(ids) do Pool.take(g, id) end
    Game.applyUpgrades(g)
    return g
end

-- Grown, and both at III: fused (game.lua applyUpgrades runs Fuse.check).
local function fused(ids, creature)
    local g = grown(ids, creature)
    for _, id in ipairs(ids) do
        while Pool.tier(g, id) < 3 do Pool.upgrade(g, id) end
    end
    Game.applyUpgrades(g)
    return g
end

local function fish(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 500, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    a.maxHp = a.hp
    g.aliens[#g.aliens + 1] = a
    return a
end

return {
    ["seven duos, a ring: each family in two"] = function(t)
        local count = {}
        for _, id in ipairs(Fuse.ORDER) do
            for _, f in ipairs(Fuse.DUOS[id].fams) do count[f] = (count[f] or 0) + 1 end
        end
        for _, f in ipairs(require("families").ORDER) do t.eq(count[f], 2, f) end
        t.eq(Fuse.duoOf("VENOM", "ACID"), "caustic_rot")
        t.eq(Fuse.duoOf("ACID", "VENOM"), "caustic_rot", "either way round")
        t.eq(Fuse.duoOf("VENOM", "INK"), nil, "not every pair (yet)")
    end,

    ["a part holding a duo's two families is a pair; both at III fuse it, announced, and free a place"] = function(t)
        local g = grown({ "venom_glands", "caustic_spit" })       -- (Maw: Venom, Acid)
        local ready = Fuse.ready(g)
        t.eq(#ready, 1); t.eq(ready[1].slot, "MAW"); t.eq(ready[1].duo, "caustic_rot")
        local cap = Body.capacity(g, "MAW")
        Pool.upgrade(g, "venom_glands"); Pool.upgrade(g, "venom_glands")
        Pool.upgrade(g, "caustic_spit")
        g.events = {}
        Game.applyUpgrades(g)
        t.ok(not Fuse.has(g, "caustic_rot"), "III + II: not yet")
        t.ok(not H.hasEvent(g, "fusion"))
        Pool.upgrade(g, "caustic_spit")
        Game.applyUpgrades(g)
        t.ok(Fuse.has(g, "caustic_rot"), "III + III: fused")
        local e = H.hasEvent(g, "fusion")
        t.ok(e and e.duo == "caustic_rot" and e.slot == "MAW", "announced (its fanfare: main.lua)")
        t.eq(Body.capacity(g, "MAW"), cap + 1, "the pair takes one place: a place free")
        t.eq(#Fuse.ready(g), 0, "fused, no longer a pair to fuse")
        g.events = {}
        Game.applyUpgrades(g)
        t.ok(not H.hasEvent(g, "fusion"), "announced once")
    end,

    -- (The owner, 2026-12-04: "When a fusion happens, turn them into one
    -- combined card"; their pick: it acts as one card.)
    ["a fused pair is one card: it sells whole, never goes to the tray, never makes room"] = function(t)
        local Shop = require("shop")
        local g = fused({ "venom_glands", "caustic_spit" })
        g.mode = "shop"
        t.ok(Fuse.ofCard(g, "venom_glands") and Fuse.ofCard(g, "caustic_spit"), "both in it")
        t.ok(not Shop.toTray(g, "venom_glands"), "never to the tray")
        Pool.take(g, "numbing_spit")
        Game.applyUpgrades(g)
        t.eq(Body.replaces(g, "rending_teeth"), "numbing_spit", "a purchase makes room with the other card, not it")
        local v = Shop.sellValue(g, "venom_glands") + Shop.sellValue(g, "caustic_spit")
        local ok, got = Shop.sell(g, "caustic_spit")
        t.ok(ok); t.eq(got, v, "both cards' values")
        t.ok(not Pool.held(g, "venom_glands") and not Pool.held(g, "caustic_spit"), "both sold")
        t.ok(not Fuse.has(g, "caustic_rot"), "the fusion ends")
        t.ok(Pool.held(g, "numbing_spit"), "the part's other card stays")
    end,

    ["selling a fused card breaks the fusion"] = function(t)
        local g = fused({ "venom_glands", "caustic_spit" })
        t.ok(Fuse.has(g, "caustic_rot"))
        Pool.remove(g, "caustic_spit")
        Game.applyUpgrades(g)
        t.ok(not Fuse.has(g, "caustic_rot"), "broken")
        t.eq(Body.capacity(g, "MAW"), Body.PLACES, "the place goes back")
    end,

    ["the molt no longer fuses a pair under III"] = function(t)
        local g = grown({ "venom_glands", "caustic_spit" })
        g.moltPickDue, g.levelsBanked, g.bossPickDue = true, 0, false
        g.run.bosses = 1
        g.events = {}
        g.mode = "waveclear"; g.waveTimer = 0
        g:update(DT, {})
        t.ok(not H.hasEvent(g, "fusion"), "no fusion")
        t.ok(not Fuse.has(g, "caustic_rot"))
    end,

    -- (The owner, 2026-12-04: "some kind of indication of which parts create
    -- fusions together".)
    ["a card says what it fuses with: an offer, a pair's progress, and every duo its families make"] = function(t)
        local Inspect = require("inspect")
        local g = grown({ "venom_glands" })
        local function has(info, pat)
            for _, l in ipairs(info.lines) do if l.text:find(pat, 1, true) then return l end end
            return nil
        end
        local offer = Inspect.card(g, "caustic_spit", 1)
        t.ok(has(offer, "FUSES WITH YOUR VENOM GLANDS: CAUSTIC ROT"), "the offer names its fusion")
        t.eq(#Fuse.partnersFor(g, "caustic_spit"), 1)
        local every = has(offer, "IN ITS PART: CAUSTIC ROT")
        t.ok(every and every.inspectOnly, "every duo its family makes (the inspect alone)")
        Pool.take(g, "caustic_spit"); Game.applyUpgrades(g)
        t.ok(has(Inspect.card(g, "venom_glands", 1), "PAIRED WITH CAUSTIC SPIT: CAUSTIC ROT AT III + III (NOW I + I)"), "its progress")
        g = fused({ "venom_glands", "caustic_spit" })
        t.ok(has(Inspect.card(g, "venom_glands", 3), "FUSED: CAUSTIC ROT"), "fused")
    end,

    ["Caustic Rot: poisoned fish corrode a stack a second"] = function(t)
        local g = fused({ "venom_glands", "caustic_spit" })
        local a = fish(g, 300, 200, 5000)
        Marks.poison(g, a, 2)
        H.run(g, 2.05)
        t.ok((a.corrodeStacks or 0) >= 2, "two seconds: two stacks")
    end,

    ["Razor Wake: the dash's wake wounds the fish crossing it"] = function(t)
        local g = fused({ "ink_gland", "razor_fins" })            -- (Fins: Ink, Blood)
        t.ok(Fuse.has(g, "razor_wake"))
        local a = fish(g, 300, 200, 5000)
        CardFx.dashEnd(g, 200, 200, 400, 200)
        H.run(g, 0.1)
        t.ok(a.bleed, "wounded")
    end,

    ["Neurotoxin: a paralysed fish takes poison twice as fast"] = function(t)
        local g = H.started(1)
        g.duos = { neurotoxin = true }
        local a = { para = 1, venom = 1 }
        t.eq(Fuse.poisonTick(g, a, DT), 2)
        a.para = 0
        t.eq(Fuse.poisonTick(g, a, DT), 1)
    end,

    ["Ironjaw: each 10 chitin makes dash bites 10% harder"] = function(t)
        local g = H.started(1)
        g.duos, g.chitin = { ironjaw = true }, 30
        t.near(Fuse.biteMul(g), 1.3, 1e-9)
        g.chitin, g.spare = 15, 1
        t.near(Fuse.biteMul(g), 1.2, 1e-9, "whole tens, and a spare layer")
    end,

    -- (A new profile meets fusions after its first boss: milestones.lua.)
    ["before fusions open, a duo's pair at III stays two cards, and no card speaks of it"] = function(t)
        local g = grown({})
        g.run.closed = require("milestones").closed(require("save").defaults())
        for _, id in ipairs({ "venom_glands", "caustic_spit" }) do
            Pool.take(g, id)
            while Pool.tier(g, id) < 3 do Pool.upgrade(g, id) end
        end
        Game.applyUpgrades(g)
        t.ok(not Fuse.has(g, "caustic_rot"), "no fusion")
        t.eq(Fuse.ofCard(g, "venom_glands"), nil)
        t.eq(#Fuse.ready(g), 0)
        t.eq(#Fuse.partnersFor(g, "venom_glands"), 0)
        for _, l in ipairs(require("inspect").card(g, "venom_glands", 3).lines) do
            t.ok(not l.text:find("CAUSTIC ROT", 1, true) and not l.text:find("FUSE", 1, true), l.text)
        end
        g.run.closed = nil                                   -- (a later run, with them)
        Game.applyUpgrades(g)
        t.ok(Fuse.has(g, "caustic_rot"))
    end,
}
