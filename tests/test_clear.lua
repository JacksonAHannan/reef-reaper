-- The meat collection after a clear ("waveclear"): the creature swims and
-- eats, and everything else that moves or counts down keeps going. A phase
-- that skips an update leaves that effect frozen on screen (the user's
-- playtest, 2026-11-29: "Orbitals stay as paused projectiles after stage
-- clear and during meat collection"; poison clouds froze the same way). A new
-- effect with its own update belongs in this test.
local Game = require("game")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A run of creature holding items, its wave just cleared.
local function cleared(creature, items, before)
    local g = Game.new({ seed = 4 })
    g:setCreature(creature or "spitfin")
    g:keypressed("return")
    for _, id in ipairs(items or {}) do H.give(g, id) end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    if before then before(g) end
    g.budgetLeft, g.aliens = 0, {}
    g:update(DT, {})                              -- the wave ends
    return g
end

return {
    -- A Latcher's slow lets go in the clear (the fish built around the dash,
    -- 2026-12-04: attackers.lua Attackers.LATCH): the wave's fish are gone,
    -- so the creature swims at full speed while it eats.
    -- A Ghost Net (2026-12-05: attackers.lua Attackers.NET) sinks and sways
    -- on in the clear, and lets the creature swim free.
    ["a Ghost Net sinks on in the clear, and slows nothing"] = function(t)
        local N = require("attackers").NET
        local g = cleared("spitfin", nil, function(g)
            g.spec.net = true
            g.netClock = N.AT + 1
            g:update(DT, {})
        end)
        t.eq(g.mode, "waveclear")
        local net, p = g.net, g.player
        t.ok(net, "the net still there")
        p.x, p.y = net.x - p.w / 2, net.y + net.h / 2 - p.h / 2
        local y0, x0 = net.y, net.x
        for _ = 1, math.floor(1 / DT) do g:update(DT, {}) end
        t.ok(net.y > y0, "still sinking")
        t.ok(math.abs(net.x - x0) > 1e-6, "still swaying")
        t.eq(g.netSlow, nil, "no slow in the clear")
    end,

    ["a Latcher's slow lets go in the clear"] = function(t)
        local g = cleared("spitfin", nil, function(s) s.latchSlow = 0.6 end)
        t.eq(g.mode, "waveclear")
        g:update(DT, {})
        t.eq(g.latchSlow, nil, "full speed")
        local x0 = g.player.x
        for _ = 1, 20 do g:update(DT, { moveX = 1 }) end
        t.ok(g.player.x - x0 > g.stats.moveSpeed * 20 * DT * 0.8, "swimming free")
    end,

    -- The Eel's snaps a Maw adds (the snap, 2026-12-04: Traits.queueSnaps)
    -- still snap in the clear.
    ["the Eel's queued snaps still snap in the clear"] = function(t)
        local g = cleared("harpoon_eel", nil, function(s)
            require("traits").queueSnaps(s, 1, 0.1, -math.pi / 2, false)
        end)
        t.eq(g.mode, "waveclear")
        local snapped = false
        for _ = 1, math.ceil(0.3 / DT) do
            g:update(DT, {})
            snapped = snapped or H.hasEvent(g, "dashburst") ~= nil
        end
        t.ok(snapped, "it snapped")
    end,

    -- Your ink's clouds fade, and its hiding wears off, in the clear (the
    -- owner's Ink rework, 2026-12-04: ink.lua).
    ["your ink's clouds fade and you are seen again in the clear"] = function(t)
        local Ink = require("ink")
        local g = cleared("spitfin", nil, function(s)
            local p = s.player
            Ink.cloud(s, p.x + p.w / 2, p.y + p.h / 2, 60, 1)
        end)
        t.eq(g.mode, "waveclear")
        t.eq(#g.inkClouds, 1, "still there")
        t.ok(Ink.seenAt(g), "hidden in it")
        H.run(g, 1 + Ink.SEEN + 0.1, {})
        t.eq(#g.inkClouds, 0, "it faded")
        t.ok(not Ink.seenAt(g), "seen again")
    end,

    -- A Bombardier's sac still in flight when the wave clears lands and
    -- bursts, harmless (attackers.lua Attackers.settle).
    ["a sac in flight lands and bursts harmlessly in the clear"] = function(t)
        local Attackers = require("attackers")
        local g = cleared("spitfin", nil, function(s)
            local p = s.player
            s.lobs = { { x0 = 100, y0 = 100, x1 = p.x + p.w / 2, y1 = p.y + p.h / 2, t = 0, r = 58, form = 2 } }
        end)
        t.eq(g.mode, "waveclear")
        t.eq(#g.lobs, 1, "still in flight")
        g.player.invulnerable = 0
        local hp, chitin = g.hp, g.chitin
        H.run(g, Attackers.LOB.FLIGHT + Attackers.LOB.FUSE + 0.1, {})
        t.eq(#g.lobs, 0, "it landed and burst")
        t.eq(g.hp, hp, "harmless"); t.eq(g.chitin, chitin)
        local pellets = 0
        for _, b in ipairs(g.bullets) do if b.owner == "alien" then pellets = pellets + 1 end end
        t.eq(pellets, 0, "no ring of pellets")
    end,

    ["the Anglerfish's aura keeps its pulse in the clear"] = function(t)
        local g = cleared("anglerfish")
        t.eq(g.mode, "waveclear")
        g.auraT = 0
        local pulses = g.auraPulse or 0
        H.run(g, Game.AURA.TICK * 2 + 0.05, {})
        t.eq(g.mode, "waveclear")
        t.ok((g.auraPulse or 0) >= pulses + 2, "it still pulses")
    end,

    ["lures keep circling in the clear"] = function(t)
        local g = cleared("spitfin")
        g.stats.lureCount = 2                          -- a Lantern Bulb ring
        g:update(H.DT, {})
        t.eq(g.mode, "waveclear")
        local L = g.lures[1]
        local x0, y0 = L.x, L.y
        H.run(g, 0.3, {})
        t.eq(g.mode, "waveclear")
        t.ok(math.abs(g.lures[1].x - x0) + math.abs(g.lures[1].y - y0) > 5, "they still circle")
    end,

    ["pools burn down in the clear"] = function(t)
        local g = cleared()
        g.trait.pools = { { x = 300, y = 300, t = 1, dps = 1, acid = true } }
        H.run(g, 0.3, {})
        t.eq(g.mode, "waveclear")
        t.near(g.trait.pools[1].t, 0.7, 0.03, "an acid pool counts down")
    end,

    ["the card expansion's trails and latches keep fading in the clear"] = function(t)
        local g = cleared()
        g.cardfx2 = { pools = {}, things = {}, trails = { { x = 300, y = 300, t = 1, kind = "ink" } },
            latches = { { a = { cx = 0, cy = 0, w = 10, h = 10, hp = 5, dead = true }, bites = 2, t = 0.3, dmg = 1 } },
            pods = { { x = 300, y = 300, t = 1 } }, sparks = { { x = 400, y = 300, t = 1 } },
            fruits = { { x = 300, y = 300, t = 1 } }, lures = { { x = 300, y = 300, t = 1, bit = {} } } }
        H.run(g, 0.3, {})
        t.eq(g.mode, "waveclear")
        t.near(g.cardfx2.trails[1].t, 0.7, 0.03, "a trail point fades")
        t.eq(#g.cardfx2.latches, 0, "a latch on a dead fish lets go")
        t.near(g.cardfx2.pods[1].t, 0.7, 0.03, "a seed pod ripens")
        t.near(g.cardfx2.sparks[1].t, 0.7, 0.03, "a spark fades")
        t.near(g.cardfx2.fruits[1].t, 0.7, 0.03, "a fruiting body ripens")
        t.near(g.cardfx2.lures[1].t, 0.7, 0.03, "a gut lure fades")
    end,

    ["the card expansion's companions keep circling in the clear"] = function(t)
        local g = cleared("spitfin", { "urchin", "polyp_ring" })
        H.run(g, 0.1, {})
        local u = g.cardfx2.gills.urchin[1]
        local x0, y0 = u.x, u.y
        H.run(g, 0.3, {})
        t.eq(g.mode, "waveclear")
        u = g.cardfx2.gills.urchin[1]
        t.ok(math.abs(u.x - x0) + math.abs(u.y - y0) > 5, "the urchin moves on")
    end,

    ["the card expansion's heart beats keep time in the clear"] = function(t)
        local g = cleared("spitfin", { "lighthouse" })
        H.run(g, 0.1, {})
        local t0 = g.cardfx2.beats.lighthouse
        H.run(g, 0.3, {})
        t.eq(g.mode, "waveclear")
        t.near(t0 - g.cardfx2.beats.lighthouse, 0.3, 0.03, "its beat counts down")
        g.cardfx2.beam = { t = 0, a0 = 0, hit = {}, para = 0.5 }
        H.run(g, 0.3, {})
        t.ok(g.cardfx2.beam and g.cardfx2.beam.t > 0.25, "a sweeping beam sweeps on")
    end,

    -- The Moray's tired Jaw and the meat its Jaw pulls home (the owner's
    -- picks, 2026-12-02).
    ["the Moray's tired Jaw rests, and its meat comes home, in the clear"] = function(t)
        local piece
        local g = cleared("moray", nil, function(s)
            s.jawTiredT = 2
            local p = s.player
            piece = { kind = "meat", cx = p.x + 200, cy = p.y - 200, vx = 0, vy = 0, t = 0, phase = 0, src = "drone",
                home = Game.JAW_MEAT_HOME }
            s.pickups = { piece }
        end)
        t.eq(g.mode, "waveclear")
        local left = g.jawTiredT
        H.run(g, 0.5, {})
        t.ok(g.jawTiredT < left - 0.3, "the tired clock runs")
        t.ok(not H.contains(g.pickups, piece), "the meat came home")
    end,

    ["a spent dash regrows in the clear"] = function(t)
        local g = cleared("spitfin", nil, function(s)
            s:update(DT, { moveX = 1, dash = true })
        end)
        local left = g.dashRegen[1]
        t.ok(left and left > 0, "a charge is regrowing")
        H.run(g, 0.2, {})
        t.ok(not g.dashRegen[1] or g.dashRegen[1] < left - 0.1, "and it keeps regrowing")
    end,


    -- CHITIN AT YOUR CREATURE (clarity.lua, a readability prototype,
    -- 2026-12-05): main.lua steps the bars every frame in every mode; a hit
    -- just before the clear flashes out and the bars dim in the clear, the
    -- chitin broken then staying broken (W70).
    ["the health and chitin bars' flash and light run out in the clear; broken chitin stays broken there"] = function(t)
        local Clarity = require("clarity")
        local P = Clarity.newPips()
        local g = cleared("spitfin")
        t.eq(g.mode, "waveclear")
        Clarity.stepPips(P, DT, g.chitin, g.hp)
        g.chitin = g.chitin - 10                        -- (a hit as the wave ends)
        local frames = math.ceil((Clarity.ALERT + 0.1) / DT)
        for _ = 1, frames do
            g:update(DT, {})
            Clarity.stepPips(P, DT, g.chitin, g.hp)
        end
        t.eq(g.mode, "waveclear")
        t.eq(P.crack, 0, "the flash ran out")
        t.eq(P.alert, 0, "the bars went back to faint")
        t.eq(g.chitin, g.stats.chitinMax - 10, "broken chitin stays broken in the clear")
    end,

    ["orbiting familiars keep turning in the clear"] = function(t)
        local g = cleared("spitfin", { "bone_shards" })
        H.run(g, 0.05, {})
        local s0 = g.arsenal.spin
        H.run(g, 0.3, {})
        t.eq(g.mode, "waveclear")
        t.ok(g.arsenal.spin > s0, "Bone Shards still spin")
    end,
}
