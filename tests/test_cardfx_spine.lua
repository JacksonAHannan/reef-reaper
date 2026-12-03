-- The Spine's new cards (cardfx.lua; the card set, phase D, D3): the shape
-- of your attack, and the Anglerfish's glow shapes.
local CardFx = require("cardfx")
local Shots = require("shots")
local Pool = require("pool")
local Game = require("game")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function fish(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 50, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    a.maxHp = a.hp
    g.aliens[#g.aliens + 1] = a
    return a
end

local function with(id, tier, creature)
    local g = H.started(1, creature)
    H.calm(g)
    g.aliens, g.bullets, g.budgetLeft = {}, {}, 99
    g.fireCooldown = math.huge
    Pool.take(g, id)
    for _ = 2, tier or 1 do Pool.upgrade(g, id) end
    Game.applyUpgrades(g)
    return g
end

local function spine(fn) fn() end   -- (every part is on the new cards)

return {
    ["Barbed Spines: globs pierce 1 more (2 from II, all at III, corroding); the Eel's harpoon 2 more"] = function(t)
        spine(function()
            local g0 = H.started(1)
            local g = with("pierce", 1)
            t.eq(g.stats.globPierce - g0.stats.globPierce, 1)
            g = with("pierce", 3)
            t.ok(g.stats.globPierce >= 1000, "every fish")
            local a = fish(g, 300, 200)
            CardFx.onHit(g, a, 1, "attack")
            t.eq(a.corrodeStacks, 1, "III corrodes")
            local e0 = H.started(1, "harpoon_eel")
            local e = with("pierce", 1, "harpoon_eel")
            t.eq(e.stats.harpoonPierce - e0.stats.harpoonPierce, 2)
        end)
    end,

    ["Arc Nerve: a hit arcs to 1 fish for half (2 from II); III paralyses the last"] = function(t)
        spine(function()
            local g = with("arc_nerve", 1)
            local a, b, c = fish(g, 300, 200), fish(g, 360, 200, 100), fish(g, 420, 200, 100)
            CardFx.onHit(g, a, 4, "attack")
            t.near(100 - b.hp, 2, 1e-9, "the nearest, for half")
            t.eq(c.hp, 100, "one jump at I")
            Pool.upgrade(g, "arc_nerve"); Pool.upgrade(g, "arc_nerve")
            CardFx.onHit(g, a, 4, "attack")
            t.ok(c.hp < 100, "two at III")
            t.ok((c.para or 0) > 0, "the last paralysed")
            -- The arc is drawn from its event (main.lua fx.drawArcs reads tx, ty).
            local arcs = 0
            for _, e in ipairs(g.events) do
                if e.kind == "arc" then
                    arcs = arcs + 1
                    t.ok(type(e.tx) == "number" and type(e.ty) == "number", "an arc's end, as the drawing reads it")
                end
            end
            t.ok(arcs > 0, "arcs were emitted")
        end)
    end,

    ["Spore Sacs: a 3-way fan (5-way from II); the Eel throws 2 harpoons (3); III's kills burst into spores"] = function(t)
        spine(function()
            t.eq(#with("spread", 1).weapon.fan, 2, "two either side of the middle: 3-way")
            t.eq(#with("spread", 2).weapon.fan, 4, "5-way")
            t.eq(CardFx.harpoons(with("spread", 2, "harpoon_eel")), 2, "the Eel's tier")
            local g = with("spread", 3)
            local dead = fish(g, 300, 200, 0)
            dead.dead = true
            CardFx.onHit(g, dead, 1, "attack", { damage = 1 })
            t.eq(#g.bullets, 1, "a spore")
            CardFx.onHit(g, dead, 1, "attack", g.bullets[1])
            t.eq(#g.bullets, 1, "a spore's own kill does not")
        end)
    end,

    ["the shot types' numbers: III keeps II's while the Spine is live, and come back after"] = function(t)
        spine(function()
            t.near(Shots.JET_DAMAGE[3], Shots.JET_DAMAGE[2], 1e-9, "Acid Jet III: II's heat")
            t.near(Shots.JET_DAMAGE[2], Shots.JET_DAMAGE[1] * 1.3, 0.01, "II: 30% hotter")
            t.eq(Shots.SPINE_COUNT[3], 16)
            t.eq(Shots.COIL_DAMAGE[2], 1, "the ring: no harder (R2)")
        end)
    end,

    -- (A chance a ring's hit, as Static Spit's at III: the owner's pick,
    -- 2026-12-03; two rings in a row on one fish rarely came.)
    ["Shock Coil III: a chance on any ring's hit (25%) paralyses 1 s"] = function(t)
        spine(function()
            local function rolls(g, v) g.rng = { random = function(_, a, b) if a then return b and a or 1 end return v end } end
            local g = with("shock_coil", 3)
            local a = fish(g, 300, 200)
            rolls(g, 0.26)
            for _ = 1, 3 do CardFx.onHit(g, a, 1, "shot") end
            t.ok(not a.para, "a roll over 25%: never")
            rolls(g, 0.24)
            CardFx.onHit(g, a, 1, "shot")
            t.near(a.para, 1, 1e-9, "under 25%: the first ring")
            local g2 = with("shock_coil", 2)
            local b = fish(g2, 300, 200)
            rolls(g2, 0)
            CardFx.onHit(g2, b, 1, "shot")
            t.ok(not b.para, "III's alone")
        end)
    end,

    ["Spine Burst III: a spine that hits nothing sticks 2 s, cutting fish"] = function(t)
        spine(function()
            local g = with("spine_burst", 3)
            CardFx.globGone(g, { x = 300, y = 200, w = 6, h = 6, spine = true, hits = {}, damage = 3 })
            local a = fish(g, 303, 203, 50)
            CardFx.tick(g, DT)
            t.near(50 - a.hp, 3, 1e-9, "cut")
            CardFx.tick(g, DT)
            t.near(50 - a.hp, 3, 1e-9, "once")
        end)
    end,

    ["Nettle Burst: a hit poisons fish within 40 px (60 from II); III's nettles sting again"] = function(t)
        spine(function()
            local g = with("nettle_burst", 3)
            local a, b = fish(g, 300, 200), fish(g, 350, 200)
            CardFx.onHit(g, a, 1, "attack")
            t.eq(a.venomStacks, 1)
            t.eq(b.venomStacks, 1, "within 60 at III")
            for _ = 1, math.ceil(0.55 / DT) do CardFx.tick(g, DT) end
            t.eq(b.venomStacks, 2, "the nettles sting again")
        end)
    end,

    ["Reel Line: globs reel home from the edge; the way home hits for 80% at II"] = function(t)
        spine(function()
            local g = with("reel_line", 2)
            local b = { x = 300, y = 200, w = 8, h = 8 }
            require("traits").decorateGlob(g, b)
            t.ok(b.mods and b.mods.reel and b.mods.reel.glob, "a glob reels")
            local h = { harpoon = true, mods = { reel = { tier = 2, out = 0 } }, damage = 10 }
            require("harpoon").keep(h, nil)
            t.near(h.damage, 8, 1e-9, "home at 80%")
        end)
    end,

    ["the Anglerfish's glow: Acid Jet makes it a beam ahead, Shock Coil a rolling ring"] = function(t)
        spine(function()
            local g = with("acid_jet", 1, "anglerfish")
            local p = g.player
            local px, py = p.x + p.w / 2, p.y + p.h / 2
            local r = Game.auraReach(g)
            local ahead = fish(g, px, py - r * 2, 50)
            local behind = fish(g, px, py + r * 0.8, 50)
            g.auraT = 0
            g:update(DT, { aimX = 0, aimY = -1 })
            t.ok(ahead.hp < 50, "ahead, twice the reach: burned")
            t.eq(behind.hp, 50, "behind: not")
            local c = with("shock_coil", 1, "anglerfish")
            local cp = c.player
            local cx, cy = cp.x + cp.w / 2, cp.y + cp.h / 2
            local far = fish(c, cx + Game.auraReach(c) * 1.6, cy, 50)
            c.auraT = 0
            c:update(DT, {})
            for _ = 1, 60 do c:update(DT, {}) end
            t.ok(far.hp < 50, "the ring rolled out past the glow's reach")
        end)
    end,

    ["the Anglerfish's glow: the shove, edge spores, and nettles on fish that leave"] = function(t)
        spine(function()
            local function pulse(g)
                g.auraT = 0
                g:update(DT, {})
            end
            local g = with("tidal_glow", 1, "anglerfish")
            local p = g.player
            local px, py = p.x + p.w / 2, p.y + p.h / 2
            local a = fish(g, px + 30, py, 500)
            pulse(g)
            t.near(a.cx, px + 70, 1, "shoved 40 px outward")
            local s = with("sporing_glow", 2, "anglerfish")
            fish(s, px, py - 300, 500)
            pulse(s)
            local spores = 0
            for _, b in ipairs(s.bullets) do if b.spore then spores = spores + 1 end end
            t.eq(spores, 2, "two spores from the edge")
            -- (The glow's own bookkeeping, pulse by pulse, apart from how fish swim.)
            local n = with("nettle_burst", 1, "anglerfish")
            local r = Game.auraReach(n)
            local f = fish(n, px + 20, py, 500)
            CardFx.afterPulse(n, px, py, r, 1)
            t.eq(f.nettleT, nil, "inside: no nettles yet")
            f.cx, f.x = px + r + 120, px + r + 120 - f.w / 2
            CardFx.afterPulse(n, px, py, r, 1)
            t.ok(f.nettleT and f.nettleT > 0, "it left the glow carrying nettles")
        end)
    end,
}
