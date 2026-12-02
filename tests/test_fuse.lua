-- Fusions (the systems synthesis, 2026-12-02, the owner's pick: "attune and
-- fuse"): two cards in a part whose families make a duo fuse at the molt,
-- taking one place between them, and the duo's rule turns on (fuse.lua).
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

    ["a part holding a duo's two families is ready; the molt fuses it and frees a place"] = function(t)
        local g = grown({ "venom_glands", "caustic_spit" })       -- (Maw: Venom, Acid)
        local ready = Fuse.ready(g)
        t.eq(#ready, 1); t.eq(ready[1].slot, "MAW"); t.eq(ready[1].duo, "caustic_rot")
        local cap = Body.capacity(g, "MAW")
        t.ok(not Fuse.has(g, "caustic_rot"), "not before the molt")
        Fuse.molt(g)
        t.ok(Fuse.has(g, "caustic_rot"), "fused")
        t.eq(Body.capacity(g, "MAW"), cap + 1, "the pair takes one place: a place free")
        t.eq(#Fuse.ready(g), 0, "fused, no longer ready")
    end,

    ["selling a fused card breaks the fusion"] = function(t)
        local g = grown({ "venom_glands", "caustic_spit" })
        Fuse.molt(g)
        Pool.remove(g, "caustic_spit")
        Game.applyUpgrades(g)
        t.ok(not Fuse.has(g, "caustic_rot"), "broken")
        t.eq(Body.capacity(g, "MAW"), Body.PLACES, "the place goes back")
    end,

    ["the boss's molt fuses, announced"] = function(t)
        local g = grown({ "venom_glands", "caustic_spit" })
        g.moltPickDue, g.levelsBanked, g.bossPickDue = true, 0, false
        g.run.bosses = 1
        g.events = {}
        g.mode = "waveclear"; g.waveTimer = 0
        g:update(DT, {})
        t.ok(H.hasEvent(g, "fusion"), "a fusion event")
        t.ok(Fuse.has(g, "caustic_rot"))
    end,

    ["Caustic Rot: poisoned fish corrode a stack a second"] = function(t)
        local g = grown({ "venom_glands", "caustic_spit" })
        Fuse.molt(g)
        local a = fish(g, 300, 200, 5000)
        Marks.poison(g, a, 2)
        H.run(g, 2.05)
        t.ok((a.corrodeStacks or 0) >= 2, "two seconds: two stacks")
    end,

    ["Razor Wake: the dash's wake wounds the fish crossing it"] = function(t)
        local g = grown({ "ink_gland", "razor_fins" })            -- (Fins: Ink, Blood)
        Fuse.molt(g)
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

    ["Ironjaw: each chitin layer makes dash bites 10% harder"] = function(t)
        local g = H.started(1)
        g.duos, g.shields = { ironjaw = true }, 3
        t.near(Fuse.biteMul(g), 1.3, 1e-9)
    end,
}
