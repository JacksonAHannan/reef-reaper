-- Grafts: Devour the Boss (the owner's picks, 2026-11-30 and 2026-12-02;
-- grafts.lua, graftfx.lua): after bosses 1 and 2 the boss's parts come as
-- cards, each creature's own: three paths, then the path's two variants.
local Grafts = require("grafts")
local GraftFx = require("graftfx")
local Pool = require("pool")
local Game = require("game")
local CardFx = require("cardfx")
local Marks = require("marks")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function grafted(creature, path, variant)
    local g = H.started(1, creature)
    H.calm(g)
    g.aliens, g.bullets, g.budgetLeft = {}, {}, 99
    g.fireCooldown = math.huge
    Grafts.take(g, "graft:" .. creature .. ":" .. path)
    if variant then Grafts.take(g, "graft:" .. creature .. ":" .. path .. ":" .. variant) end
    GraftFx.setup(g)
    Game.applyUpgrades(g)
    H.whole(g)
    g.player.invulnerable = 0
    return g
end

local function fish(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 5000, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    a.maxHp = a.hp
    g.aliens[#g.aliens + 1] = a
    return a
end

local function center(g) return g.player.x + g.player.w / 2, g.player.y + g.player.h / 2 end

-- Dash bites on fish a, n times (as cardfx.lua's dashBit is called).
local function bites(g, a, n) for _ = 1, n do CardFx.dashBit(g, a) end end

return {
    ["every creature has three paths and two variants each, readable as cards"] = function(t)
        for _, c in ipairs(require("creatures").ORDER) do
            t.ok(Grafts.BY[c], c)
            for _, path in ipairs(Grafts.PATHS) do
                local id = "graft:" .. c .. ":" .. path
                t.ok(Pool.def(id) and require("lang").has("graft." .. c .. "." .. path .. ".name"), id)
                t.ok(Pool.text(id, c, 1), id .. " text")
                for _, v in ipairs({ "a", "b" }) do t.ok(Pool.def(id .. ":" .. v), id .. ":" .. v) end
                t.ok(require("families").list(id)[1], id .. " has a family")
            end
        end
    end,

    ["after boss 1 the three paths; after boss 2 the path's two variants"] = function(t)
        local g = H.started(1, "spitfin")
        t.eq(#Grafts.offers(g, 1), 3)
        Grafts.take(g, "graft:spitfin:bell")
        local o = Grafts.offers(g, 2)
        t.eq(#o, 2); t.eq(o[1], "graft:spitfin:bell:a"); t.eq(o[2], "graft:spitfin:bell:b")
    end,

    ["a graft counts toward its family: one gem, two with its variant"] = function(t)
        local g = grafted("spitfin", "bell")
        t.eq(require("traits").familyCounts(g).INK, 1)
        Grafts.take(g, "graft:spitfin:bell:a")
        t.eq(require("traits").familyCounts(g).INK, 2)
    end,

    ["the boss's parts come first, then its keystone pick"] = function(t)
        local live = Grafts.LIVE
        Grafts.LIVE = true
        local g = H.started(1, "spitfin")
        g.wave, g.run.bosses = 5, 1                       -- (past the first boss: its picks due)
        g.graftPickDue, g.bossPickDue, g.keystoneSpoils, g.levelsBanked = true, true, true, 0
        g.mode = "waveclear"; g.waveTimer = 0; g.budgetLeft = 0; g.aliens = {}
        g:update(DT, {})
        t.eq(g.mode, "draft"); t.eq(g.draft.kind, "graft")
        t.eq(#g.draft.offers, 3)
        t.ok(not g:draftReroll(), "no reroll of a boss's parts")
        g:draftPick(3)                                    -- the bell
        t.eq(g.graft.path, "bell")
        t.ok(g.mode == "shop" or g.mode == "draft", "then on (the keystone pick, or the shop)")
        if g.shop and g.shop.spoils then
            for _, id in ipairs(g.shop.offers) do t.ok(Pool.def(id).keystone, "keystones only: " .. id) end
        end
        Grafts.LIVE = live
    end,

    ["the bell: costs 10 chitin, takes a hit, refills after 4 dash bites"] = function(t)
        local LAYER = require("health").LAYER
        local plain = H.started(1, "spitfin")
        local g = grafted("spitfin", "bell")
        t.eq(g.stats.chitinMax, math.max(LAYER, plain.stats.chitinMax - LAYER), "10 fewer, never the last 10")
        local two = grafted("spitfin", "bell")
        two.statBuffs = { shell = 1 }                     -- (Thicker Shell: two layers)
        Game.applyUpgrades(two)
        local plain2 = H.started(1, "spitfin"); plain2.statBuffs = { shell = 1 }; Game.applyUpgrades(plain2)
        t.eq(two.stats.chitinMax, plain2.stats.chitinMax - LAYER, "30 chitin: 20")
        local life = H.life(g)
        H.shootPlayer(g); g:update(DT, {})
        t.eq(H.life(g), life, "the bell took it")
        t.eq(g.bell.charges, 0)
        local a = fish(g, 300, 200)
        bites(g, a, 3)
        t.eq(g.bell.charges, 0, "three bites: not yet")
        bites(g, a, 1)
        t.eq(g.bell.charges, 1, "four: lit again")
    end,

    -- The Plated Nacre Bell (the owner's pick, 2026-12-03, after a run it
    -- carried: it refilled from its own hits, Clamshell Lip loading the rest):
    -- a hit on it still loads a shell, but none of those rebuild it; three
    -- shells loaded otherwise do.
    ["the Deepshell's plated bell: the shells its own hits load do not rebuild it"] = function(t)
        local g = grafted("deepshell", "bell", "a")
        t.eq(g.bell.charges, 2, "plated: two")
        local s0 = g.shellCharges or 0
        GraftFx.bellHit(g)
        GraftFx.bellHit(g)
        t.eq(g.bell.charges, 0, "broken")
        t.eq((g.shellCharges or 0) - s0, 2, "each hit on it loaded a shell")
        t.eq(g.bell.progress, 0, "none of them toward its rebuild")
        for _ = 1, 3 do GraftFx.shellLoaded(g) end
        t.eq(g.bell.charges, 2, "three loaded otherwise: whole again")
    end,

    ["the Moray's barnacles grow a bite at a time, up to 3"] = function(t)
        local g = grafted("moray", "bell")
        t.eq(g.bell.charges, 0, "bare")
        local a = fish(g, 300, 200)
        bites(g, a, 5)
        t.eq(g.bell.charges, 3, "three at most")
    end,

    ["the overcharge: three dash bites in 3 s; the Spitfin spits twice as fast, its hits paralyse"] = function(t)
        local g = grafted("spitfin", "lantern")
        local a = fish(g, 300, 200)
        bites(g, a, 2)
        t.ok(not GraftFx.over(g), "two: not yet")
        bites(g, a, 1)
        t.ok(GraftFx.over(g), "three: overcharged")
        t.eq(GraftFx.fireMul(g), 0.5)
        local b = fish(g, 400, 200)
        CardFx.onHit(g, b, 1, "attack")
        t.ok((b.para or 0) > 0, "paralysed")
        H.run(g, GraftFx.L.time + 0.1)
        t.ok(not GraftFx.over(g), "and it ends")
    end,

    ["Rift: four bites to start, and biting keeps it going"] = function(t)
        local g = grafted("spitfin", "lantern", "b")
        local a = fish(g, 300, 200)
        bites(g, a, 3)
        t.ok(not GraftFx.over(g), "three: not for the Rift")
        bites(g, a, 1)
        t.ok(GraftFx.over(g))
        H.run(g, GraftFx.L.time - 0.5); bites(g, a, 1); H.run(g, 1.0)
        t.ok(GraftFx.over(g), "a bite kept it going")
    end,

    ["the Medusa's tentacle stings the fish along its dash"] = function(t)
        local g = grafted("glass_medusa", "tentacle")
        local on, off = fish(g, 300, 300), fish(g, 300, 500)
        CardFx.dashEnd(g, 100, 300, 500, 300)
        t.eq(on.venomStacks, 3, "on the path: 3 stacks")
        t.ok(not off.venom, "off it: none")
    end,

    ["the Moray's Jaw makes fish bleed; a dash bite on a bleeder regrows a charge, once a dash"] = function(t)
        local g = grafted("moray", "tentacle")
        local a = fish(g, 300, 200)
        CardFx.onHit(g, a, 1, "jaw")
        t.ok(a.bleed, "bleeding")
        g.bombCharges = 0
        local x, y = center(g)
        CardFx.onDash(g, x, y)
        bites(g, a, 2)
        t.eq(g.bombCharges, 1, "one charge, once a dash")
    end,

    ["every creature plays with every graft without error"] = function(t)
        for _, c in ipairs(require("creatures").ORDER) do
            for _, path in ipairs(Grafts.PATHS) do
                for _, v in ipairs({ false, "a", "b" }) do
                    local g = H.started(2, c)
                    Grafts.take(g, "graft:" .. c .. ":" .. path)
                    if v then Grafts.take(g, "graft:" .. c .. ":" .. path .. ":" .. v) end
                    GraftFx.setup(g)
                    Game.applyUpgrades(g)
                    g.player.invulnerable = 99
                    H.run(g, 6)
                end
            end
        end
        t.ok(true)
    end,
}
