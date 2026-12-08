-- The Fins' new cards (cardfx.lua; the card set, phase D, D4): what your
-- dash does or leaves.
local CardFx = require("cardfx")
local Pool = require("pool")
local Game = require("game")
local Traits = require("traits")
local Arsenal = require("arsenal")
local Cards = require("cards")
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

local function center(g)
    local p = g.player
    return p.x + p.w / 2, p.y + p.h / 2
end

-- A charge spent and regrowing (for the cards that give dashes back).
local function spent(g)
    g.dashCharges = g.stats.dashCharges - 1
    g.dashRegen = { g.stats.dashCooldown }
end

local function dashUp(g)
    g:update(DT, { moveY = -1, dash = true })
    H.run(g, Game.DASH_TIME + DT, {})
end

local function fins(fn) fn() end   -- (every part is on the new cards)

return {
    ["Barbed Fins: a dash bite poisons 3 (5 from II); III's leaps to the 2 nearest; the Eel's burst too"] = function(t)
        fins(function()
            -- (W65: the bite kills any fish, so its poison bursts onto the
            -- fish within CardFx.SPREAD of the kill.)
            local g = with("barbed_fins", 1)
            local px, py = center(g)
            local a = fish(g, px, py - 60, 500)
            local near = fish(g, px + 100, py - 60, 500)
            local far = fish(g, px + 300, py - 60, 500)
            dashUp(g)
            t.ok(a.dead, "the dash bit it: a kill")
            t.eq(near.venomStacks, 3, "its poison burst onto the fish within 120 px")
            t.eq(far.venomStacks, nil, "not farther")
            g = with("barbed_fins", 3)
            local k, k1, k2, k3, k4 = fish(g, 300, 400, 500), fish(g, 380, 400, 500), fish(g, 500, 400, 500), fish(g, 560, 400, 500), fish(g, 620, 400, 500)
            CardFx.dashBit(g, k, true)
            t.eq(k1.venomStacks, 5, "III: a kill's spread")
            t.eq(k2.venomStacks, 5, "and leapt on, past it")
            t.eq(k3.venomStacks, 5, "to the second")
            t.eq(k4.venomStacks, nil, "two only")
            g.aliens = {}
            local b, c, d, e = fish(g, 300, 200, 500), fish(g, 340, 200, 500), fish(g, 380, 200, 500), fish(g, 700, 200, 500)
            CardFx.dashBit(g, b)
            t.eq(b.venomStacks, 5)
            t.eq(c.venomStacks, 5, "leapt")
            t.eq(d.venomStacks, 5, "leapt to the second")
            t.eq(e.venomStacks, nil, "two only")
            local eel = with("barbed_fins", 1, "harpoon_eel")
            local f = fish(eel, 300, 200, 500)
            CardFx.onHit(eel, f, 1, "burst")
            t.eq(f.venomStacks, 3, "the Eel's dash burst")
        end)
    end,

    ["Acid Wake: acid along the dash for 2 s (3 from II), corroding a stack a second; III burns too"] = function(t)
        fins(function()
            local g = with("acid_wake", 2)
            local pools = g.trait.pools
            local n0 = #pools
            CardFx.dashEnd(g, 100, 300, 260, 300)
            t.eq(#pools - n0, 5, "every 40 px along 160")
            local p = pools[#pools]
            t.eq(p.life, 3)
            t.eq(p.dps, 0, "no burn before III")
            local a = fish(g, 260, 300, 500)
            Traits.tick(g, DT)
            t.eq(a.corrodeStacks, 1, "a stack at once")
            for _ = 1, math.ceil(1 / DT) do Traits.tick(g, DT) end
            t.eq(a.corrodeStacks, 2, "and one a second")
            t.eq(a.hp, 500)
            local g3 = with("acid_wake", 3)
            CardFx.dashEnd(g3, 100, 300, 100, 300)
            local b = fish(g3, 100, 300, 500)
            for _ = 1, 10 do Traits.tick(g3, DT) end
            t.ok(b.hp < 500, "III burns")
        end)
    end,

    ["Glow Decoy: divers chase the decoy; after 1 s it flashes, paralysing (III flashes twice)"] = function(t)
        fins(function()
            local g = with("glow_decoy", 1)
            local px, py = center(g)
            Traits.onDash(g)
            local d = g.arsenal.decoys[#g.arsenal.decoys]
            t.ok(d and d.lure, "a glowing decoy")
            local a = fish(g, px + 60, py, 500)
            for _ = 1, math.floor(0.9 / DT) do Arsenal.tick(g, DT) end
            t.ok(not a.para, "not yet")
            for _ = 1, math.ceil(0.2 / DT) do Arsenal.tick(g, DT) end
            t.ok((a.para or 0) >= 0.9, "the flash")
            t.eq(a.hp, 500, "harmless")
            t.eq(#g.arsenal.decoys, 0, "one flash at I")
            local g3 = with("glow_decoy", 3)
            Traits.onDash(g3)
            for _ = 1, math.ceil(1.05 / DT) do Arsenal.tick(g3, DT) end
            t.eq(#g3.arsenal.decoys, 1, "III: still there after the first")
            for _ = 1, math.ceil(1.05 / DT) do Arsenal.tick(g3, DT) end
            t.eq(#g3.arsenal.decoys, 0, "gone after the second")
            -- A hunting diver turns to the decoy, with no lead.
            local h = H.started(1)
            local list = H.settle(h)
            local e = list[1]
            e.state, e.wps, e.wp, e.huntT, e.passes = "diving", { { e.cx, e.cy + 100, hunt = true } }, 1, 0, 1
            e.speed, e.vx, e.vy = e.speed or 200, 0, 200
            h.arsenal = h.arsenal or {}
            h.arsenal.decoys = { { x = 111, y = 444, t = 5, t0 = 5, r = 110, para = 1, flashes = 1, lure = true } }
            h:update(DT, {})
            local wp = e.wps[1]
            t.near(wp[1], 111, 1e-6, "aims at the decoy")
            t.near(wp[2], 444, 1e-6)
        end)
    end,

    ["Charged Fins: a rested dash (2 s since the last) flashes, paralysing; III arcs to 3 beyond"] = function(t)
        fins(function()
            local g = with("charged_fins", 1)
            local px, py = center(g)
            local near, far = fish(g, px + 80, py, 500), fish(g, px + 200, py, 500)
            Traits.onDash(g)
            CardFx.dashEnd(g, px, py, px, py)
            t.ok((near.para or 0) > 0, "the first dash is rested")
            t.ok(not far.para, "within 100 px")
            near.para = nil
            Traits.onDash(g)
            CardFx.dashEnd(g, px, py, px, py)
            t.ok(not near.para, "straight after: not rested")
            local cf = g.cardfx
            CardFx.finsTick(g, DT)
            t.ok(not cf.cued, "no cue yet")
            g.run.time = g.run.time + 2
            CardFx.finsTick(g, DT)
            t.ok(cf.cued and H.hasEvent(g, "refund"), "the cue: rested again")
            Traits.onDash(g)
            CardFx.dashEnd(g, px, py, px, py)
            t.ok((near.para or 0) > 0, "2 s later: rested")
            local g3 = with("charged_fins", 3)
            local x, y = center(g3)
            local beyond = {}
            for k = 1, 4 do beyond[k] = fish(g3, x + 150 + k * 20, y, 100) end
            Traits.onDash(g3)
            CardFx.dashEnd(g3, x, y, x, y)
            for k = 1, 3 do
                t.ok(beyond[k].hp < 100 and (beyond[k].para or 0) > 0, "arc " .. k)
            end
            t.eq(beyond[4].hp, 100, "three arcs")
        end)
    end,

    ["Spore Puff: a dash sheds 3 hunting spores (5 from II); III's spore kills hatch hatchlings"] = function(t)
        fins(function()
            local g = with("spore_puff", 2)
            Traits.onDash(g)
            local n = 0
            for _, b in ipairs(g.bullets) do if b.spore and b.src == "spore_puff" then n = n + 1 end end
            t.eq(n, 5)
            local g3 = with("spore_puff", 3)
            Traits.onDash(g3)
            local s = g3.bullets[1]
            t.ok(s and s.hatchling, "III's spores hatch")
            local before = #g3.arsenal.hatch
            local dead = fish(g3, 300, 200, 0)
            dead.dead = true
            CardFx.onHit(g3, dead, 1, "attack", s)
            t.eq(#g3.arsenal.hatch, before + 1, "a hatchling")
        end)
    end,

    ["Roe Drop: a dash drops a roe sac that bursts near fish (80 px from II); III scatters 3 spores"] = function(t)
        fins(function()
            local g = with("roe_drop", 3)
            Traits.onDash(g)
            local m = g.arsenal.mines[#g.arsenal.mines]
            t.ok(m and m.roe, "a roe sac")
            t.eq(m.r, 80)
            g.bullets = {}
            local a = fish(g, m.x + 30, m.y, 500)
            Arsenal.tick(g, DT)
            t.ok(a.hp < 500, "it burst")
            t.eq(#g.arsenal.mines, 0)
            t.ok((g.run.damage or {}).roe_drop, "credited to Roe Drop")
            local spores = 0
            for _, b in ipairs(g.bullets) do if b.spore then spores = spores + 1 end end
            t.eq(spores, 3)
        end)
    end,

    -- (Clouds since the owner's Ink rework, 2026-12-04: 120 px across, 170
    -- from II, at each dash's start and end; they take the shots in them.)
    ["Ink Gland: a cloud at each dash's start and end takes the shots in it; III inks fish"] = function(t)
        fins(function()
            local g = with("ink_gland", 3)
            local px, py = center(g)
            local inside = { x = px - 60, y = py - 3, w = 6, h = 6, owner = "alien", vx = 0, vy = 0, kind = "bolt" }
            local outside = { x = px + 200, y = py - 3, w = 6, h = 6, owner = "alien", vx = 0, vy = 0, kind = "bolt" }
            g.bullets = { inside, outside }
            local a = fish(g, px + 40, py + 40, 500)
            g:update(DT, { moveY = -1, dash = true })
            local still = {}
            for _, b in ipairs(g.bullets) do still[b] = true end
            t.ok(not still[inside], "taken at 60 px (170 across: 85)")
            t.ok(still[outside], "not at 200 px")
            t.ok((a.inkT or 0) > 0, "III inks the fish inside")
            t.near(g.inkClouds[1].r, require("ink").GLAND.r[3] * g.world.scale, 1e-9)
            for _ = 1, 60 do g:update(DT, {}) end
            t.eq(#g.inkClouds, 2, "and one where it ended")
            t.ok(not Cards.forCreature("ink_gland", "deepshell"), "not the Deepshell's")
        end)
    end,

    ["Slip Skin: a dash through a shot gives back half a dash (3/4 from II), once a dash; III inks"] = function(t)
        fins(function()
            local g = with("slip_skin", 1)
            spent(g)
            local p = g.player
            Traits.onDash(g)
            g.bullets = { { x = p.x, y = p.y, w = 6, h = 6, owner = "alien", vx = 0, vy = 0 } }
            CardFx.slip(g)
            t.near(g.dashRegen[1], g.stats.dashCooldown * 0.5, 1e-9, "half a dash back")
            CardFx.slip(g)
            t.near(g.dashRegen[1], g.stats.dashCooldown * 0.5, 1e-9, "once a dash")
            -- In play: a dash up through a shot sitting in its path.
            local function regrowLeft(withShot)
                local h = with("slip_skin", 2)
                local hx, hy = center(h)
                if withShot then
                    h.bullets = { { x = hx - 3, y = hy - 40, w = 6, h = 6, owner = "alien", vx = 0, vy = 0, kind = "bolt" } }
                end
                dashUp(h)
                return h.dashRegen[1] or 0
            end
            t.ok(regrowLeft(true) < regrowLeft(false) - 0.5 * g.stats.dashCooldown, "the slip, in play")
            local g3 = with("slip_skin", 3)
            spent(g3)
            local x, y = center(g3)
            local a = fish(g3, x + 80, y, 500)
            Traits.onDash(g3)
            g3.bullets = { { x = g3.player.x, y = g3.player.y, w = 6, h = 6, owner = "alien", vx = 0, vy = 0 } }
            CardFx.slip(g3)
            t.ok((a.inkT or 0) > 0, "III inks fish nearby")
        end)
    end,

    ["Razor Fins: the dash cuts fish within 40 px of its path (55 from II); III's bite kills give back 25%"] = function(t)
        fins(function()
            t.eq(CardFx.razorReach(with("razor_fins", 1)), 40)
            t.eq(CardFx.razorReach(with("razor_fins", 3)), 55)
            local function cut(id)
                local g = id and with(id, 1) or with("barbed_fins", 1)
                local p = g.player
                local a = fish(g, p.x + p.w + 30 + 16.5, p.y - 40, 500)
                dashUp(g)
                return a.dead or a.hp < 500
            end
            t.ok(cut("razor_fins"), "30 px off the path: cut")
            t.ok(not cut(nil), "without it: missed")
            local g3 = with("razor_fins", 3)
            spent(g3)
            local a = fish(g3, 300, 200, 1)
            CardFx.finsKill(g3, a, true)
            t.near(g3.dashRegen[1], g3.stats.dashCooldown * 0.75, 1e-9, "a quarter back")
        end)
    end,

    ["Barracuda Fang: a dash biting 3 fish gives it back (2 from II, and III); III's bite kills add 2 to the chain"] = function(t)
        fins(function()
            local g = with("barracuda_fang", 3)
            spent(g)
            local a = fish(g, 300, 200, 1)
            Traits.onDash(g)
            Traits.onBite(g, a)
            t.eq(g.dashCharges, g.stats.dashCharges - 1, "one bite: not yet")
            Traits.onBite(g, a)
            t.eq(g.dashCharges, g.stats.dashCharges, "two: given back (III keeps II's 2)")
            local chain = g.chain or 0
            CardFx.finsKill(g, a, true)
            t.eq(g.chain, chain + 2)
        end)
    end,

    ["Pearl Gullet: the dash swallows shots into shells (30% harder from II); the Deepshell's corrode; III's leave acid"] = function(t)
        fins(function()
            t.eq(CardFx.pearlHit(with("pearl_gullet", 1)), 1)
            t.near(CardFx.pearlHit(with("pearl_gullet", 3)), 1.3, 1e-9, "III keeps II's")
            local d1 = with("pearl_gullet", 1, "deepshell")
            t.near(CardFx.pearlHit(d1), 1.3, 1e-9, "the Deepshell's own")
            t.near(CardFx.pearlHit(with("pearl_gullet", 2, "deepshell")), 1.6, 1e-9)
            t.ok(Traits.absorbs(with("pearl_gullet", 1), nil), "a Spitfin swallows on its dash")
            local a = fish(d1, 300, 200, 500)
            CardFx.onHit(d1, a, 1, "attack", { shell = true })
            t.eq(a.corrodeStacks, 1, "the Deepshell's shells corrode")
            local s = with("pearl_gullet", 1)
            local b = fish(s, 300, 200, 500)
            CardFx.onHit(s, b, 1, "attack", { shell = true })
            t.eq(b.corrodeStacks, nil, "a Spitfin's do not")
            local g3 = with("pearl_gullet", 3)
            local shell = { x = 300, y = 300, w = 8, h = 8, owner = "player", shell = true }
            g3.bullets = { shell }
            local n0 = #g3.trait.pools
            CardFx.finsTick(g3, DT)
            shell.y = shell.y - 10
            CardFx.finsTick(g3, DT)
            shell.y = shell.y - 30
            CardFx.finsTick(g3, DT)
            t.eq(#g3.trait.pools - n0, 2, "a pool every 36 px of its flight")
        end)
    end,

    ["Quill Trail: 4 quills (6 from II, and III); a quill cuts one fish; III's swallow shots"] = function(t)
        fins(function()
            local g = with("quill_trail", 3)
            Traits.onDash(g)
            Arsenal.onDashEnd(g)
            local q = g.arsenal.quills
            t.eq(#q, 6, "III keeps II's 6")
            t.ok(q[1].once and q[1].swallow)
            local x, y = q[1].x, q[1].y
            g.arsenal.quills = { q[1] }
            local shotOn = { x = x - 3, y = y - 3, w = 6, h = 6, owner = "alien", vx = 0, vy = 0, kind = "bolt" }
            g.bullets = { shotOn }
            local a, b = fish(g, x, y, 500), fish(g, x + 2, y, 500)
            Arsenal.tick(g, DT)
            t.eq(#g.bullets, 0, "swallowed the shot")
            t.ok((a.hp < 500) ~= (b.hp < 500), "one fish cut")
            Arsenal.tick(g, DT)
            t.eq(#g.arsenal.quills, 0, "spent")
        end)
    end,

}
