-- The Gills' new cards (cardfx.lua; the card set, phase D, D5): what
-- circles or surrounds you.
local CardFx = require("cardfx")
local Pool = require("pool")
local Game = require("game")
local Arsenal = require("arsenal")
local Familiars = require("familiars")
local Items = require("items")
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

local function shot(x, y, vx, vy)
    return { x = x - 3, y = y - 3, w = 6, h = 6, owner = "alien", vx = vx or 0, vy = vy or 0, kind = "pellet" }
end

local function ticks(fn, seconds) for _ = 1, math.ceil(seconds / DT) do fn() end end

local function gills(fn) H.withPart("GILLS", true, fn) end

return {
    ["Stinging Cells: a poison stack a second within 60 px (80 from II); III spills a dying fish's poison"] = function(t)
        gills(function()
            local g = with("stinging_cells", 1)
            local px, py = center(g)
            local near, far = fish(g, px + 50, py, 500), fish(g, px + 75, py, 500)
            ticks(function() CardFx.gillsTick(g, DT) end, 1.01)
            t.eq(near.venomStacks, 1, "a stack after a second")
            t.eq(far.venomStacks, nil, "60 px at I")
            ticks(function() Arsenal.tick(g, DT) end, 0.5)
            t.eq(near.hp, 500, "no burn: the old cells' aura is off")
            local g3 = with("stinging_cells", 3)
            local x, y = center(g3)
            local dying, next = fish(g3, x + 40, y, 500), fish(g3, x + 150, y, 500)
            dying.venomStacks, dying.venom = 4, 3
            dying.dead = true
            CardFx.gillsKill(g3, dying)
            t.eq(next.venomStacks, 4, "its stacks spill onto the nearest")
        end)
    end,

    ["Jellyfish Halo: 1 jelly, 2 from II (III keeps 2); III paralyses a fish at 4 stacks or more"] = function(t)
        gills(function()
            t.eq(Arsenal.T.jellyfish_halo.n[3], 2, "III keeps II's two")
            local function paralysedAny(tier)
                local g = with("jellyfish_halo", tier)
                local px, py = center(g)
                local ring = {}
                for k = 1, 16 do
                    local ang = k * math.pi / 8
                    local a = fish(g, px + math.cos(ang) * 110, py + math.sin(ang) * 110, 500)
                    a.venomStacks, a.venom = 4, 3
                    ring[#ring + 1] = a
                end
                ticks(function() Arsenal.tick(g, DT) end, 0.5)
                for _, a in ipairs(ring) do if (a.para or 0) > 0 then return true end end
                return false
            end
            t.ok(paralysedAny(3), "III paralyses")
            t.ok(not paralysedAny(2), "II does not")
        end)
        H.withPart("GILLS", false, function() t.eq(Arsenal.T.jellyfish_halo.n[3], 3, "the old III's three") end)
    end,

    ["Remora: spits at the nearest fish (faster from II, and III); III's spit corrodes 2"] = function(t)
        gills(function()
            t.near(Items.REMORA_EVERY[3], Items.REMORA_EVERY[2], 1e-9)
            local g = with("remora", 3)
            local px, py = center(g)
            local a = fish(g, px, py - 200, 500)
            Familiars.update(g, DT)
            local glob
            for _, b in ipairs(g.bullets) do if b.src == "remora" then glob = b end end
            t.ok(glob and glob.corrode == 2, "III's spit corrodes")
            CardFx.onHit(g, a, 1, "attack", glob)
            t.eq(a.corrodeStacks, 2)
        end)
    end,

    ["Acid Bubbles: 3 bubbles (4 from II) pop on fish, corroding 2, and regrow in 2 s; III splashes"] = function(t)
        gills(function()
            local g = with("acid_bubbles", 1)
            CardFx.gillsTick(g, DT)
            t.eq(#g.cardfx.bubbles, 3)
            local b1 = g.cardfx.bubbles[1]
            local a = fish(g, b1.x, b1.y, 500)
            CardFx.gillsTick(g, DT)
            t.eq(a.corrodeStacks, 2, "popped on it")
            t.near(g.cardfx.bubbles[1].t, 2, 1e-9, "regrowing")
            t.eq(a.hp, 500, "it corrodes; it does not hurt")
            local g2 = with("acid_bubbles", 2)
            CardFx.gillsTick(g2, DT)
            t.eq(#g2.cardfx.bubbles, 4, "four from II")
            local g3 = with("acid_bubbles", 3)
            CardFx.gillsTick(g3, DT)
            t.eq(#g3.cardfx.bubbles, 4)
            local c1 = g3.cardfx.bubbles[1]
            local hit, beside = fish(g3, c1.x, c1.y, 500), fish(g3, c1.x + 30, c1.y, 500)   -- (30 px: past the bubble, in the splash)
            CardFx.gillsTick(g3, DT)
            t.ok(hit.corrodeStacks == 2 and beside.corrodeStacks == 2, "III's splash within 40 px")
        end)
    end,

    ["Lantern Bulb: two lures (three from II, and III); III's lure kills burst into a spore"] = function(t)
        gills(function()
            local base = H.started(1).stats.lureCount
            t.eq(with("lantern_bulb", 1).stats.lureCount - base, 2)
            t.eq(with("lantern_bulb", 3).stats.lureCount - base, 3)
            local g = with("lantern_bulb", 3)
            local a = fish(g, 300, 200, 0)
            a.dead = true
            g.lureKill = true
            CardFx.gillsKill(g, a)
            g.lureKill = nil
            local spores = 0
            for _, b in ipairs(g.bullets) do if b.spore then spores = spores + 1 end end
            t.eq(spores, 1)
            CardFx.gillsKill(g, a)
            t.eq(#g.bullets, 1, "not another's kill")
        end)
    end,

    ["Bait Ball: 3 fish (4 from II, and III); III's dart out to nip fish within 120 px"] = function(t)
        gills(function()
            t.eq(Items.BAIT_FISH[3], 4)
            local g = with("bait_ball", 3)
            local px, py = center(g)
            local a = fish(g, px + 100, py, 500)
            local far = 0
            ticks(function()
                Familiars.update(g, DT)
                for _, f in ipairs(g.familiars.bait.fish) do
                    far = math.max(far, math.sqrt((f.x - px) ^ 2 + (f.y - py) ^ 2))
                end
            end, 0.5)
            t.ok(far > Items.BAIT_ORBIT + 30, "darted out of its circle")
            t.ok(a.hp < 500, "and nipped")
            local g2 = with("bait_ball", 2)
            local b = fish(g2, center(g2) + 100, select(2, center(g2)), 500)
            ticks(function() Familiars.update(g2, DT) end, 0.5)
            t.eq(b.hp, 500, "II stays in its circle")
        end)
    end,

    ["Pilot Fish: swallows a shot every 3 s (2 from II, and III), loading a shell; III swallows all within 150 px when you crack"] = function(t)
        gills(function()
            t.eq(Items.PILOT_EVERY[3], 2)
            local g = with("pilot_fish", 3)
            Familiars.update(g, DT)
            local pf = g.familiars.pilot
            local shells = g.shellCharges or 0
            g.bullets = { shot(pf.x, pf.y) }
            Familiars.update(g, DT)
            t.eq(#g.bullets, 0, "swallowed")
            t.eq(g.shellCharges, shells + 1, "a shell")
            g.bullets = { shot(pf.x + 100, pf.y), shot(pf.x - 120, pf.y + 40), shot(pf.x, pf.y + 400) }
            CardFx.onCrack(g)
            t.eq(#g.bullets, 1, "every shot within 150 px")
        end)
    end,

    ["Bone Shards: 2 shards (3 from II, and III); III's block flings a splinter at the nearest fish"] = function(t)
        gills(function()
            t.eq(Arsenal.T.bone_shards.n[3], 3)
            local g = with("bone_shards", 3)
            local px, py = center(g)
            fish(g, px, py - 300, 500)
            Arsenal.tick(g, DT)
            local o = g.arsenal.orbit[1]
            g.bullets = { shot(o.x, o.y) }
            Arsenal.tick(g, DT)
            local splinter
            for _, b in ipairs(g.bullets) do if b.src == "bone_shards" then splinter = b end end
            t.ok(splinter, "a splinter")
            t.ok(splinter and splinter.vy < 0, "at the fish above")
        end)
    end,

    ["Ink Veil: shots crossing 100 px (140 from II) slow to half, once; III inks fish inside"] = function(t)
        gills(function()
            local g = with("ink_veil", 1)
            local px, py = center(g)
            local inside, outside = shot(px, py - 90, 0, 200), shot(px, py - 130, 0, 200)
            g.bullets = { inside, outside }
            CardFx.gillsTick(g, DT)
            t.eq(inside.vy, 100, "halved")
            t.eq(outside.vy, 200, "outside the ring")
            CardFx.gillsTick(g, DT)
            t.eq(inside.vy, 100, "once")
            local g3 = with("ink_veil", 3)
            local x, y = center(g3)
            local a = fish(g3, x + 120, y, 500)
            CardFx.gillsTick(g3, DT)
            t.ok((a.inkT or 0) > 0, "inked inside 140 px")
        end)
    end,

    ["Shadow Twin: one aimed shot in three (two from II) goes to the double; III's bursts when hit, inking"] = function(t)
        gills(function()
            local g = with("shadow_twin", 1)
            local px, py = center(g)
            CardFx.gillsTick(g, DT)
            local tw = g.cardfx.twin
            t.ok(tw and math.abs(tw.x - px) > 20, "a step to the side")
            local toTwin = 0
            for _ = 1, 6 do
                local x = CardFx.aimAt(g, px, py)
                if x ~= px then toTwin = toTwin + 1 end
            end
            t.eq(toTwin, 2, "one in three")
            local x = CardFx.aimAt(g, px + 400, py - 300)
            t.eq(x, px + 400, "a shot aimed elsewhere keeps its aim")
            local g2 = with("shadow_twin", 2)
            CardFx.gillsTick(g2, DT)
            local x2 = center(g2)
            toTwin = 0
            for _ = 1, 6 do if CardFx.aimAt(g2, center(g2)) ~= x2 then toTwin = toTwin + 1 end end
            t.eq(toTwin, 3, "one in two")
            local g3 = with("shadow_twin", 3)
            CardFx.gillsTick(g3, DT)
            local w = g3.cardfx.twin
            local a = fish(g3, w.x + 60, w.y, 500)
            g3.bullets = { shot(w.x, w.y) }
            CardFx.gillsTick(g3, DT)
            t.eq(#g3.bullets, 0, "the shot burst it")
            t.ok((a.inkT or 0) > 0, "inking fish nearby")
            t.ok(w.gone, "gone a while")
            t.eq(select(1, CardFx.aimAt(g3, center(g3))), center(g3), "nothing to aim at while gone")
        end)
    end,

    ["Leech Tendrils: a lash every 0.7 s (0.55 from II), one fish at III too; III makes it bleed"] = function(t)
        gills(function()
            t.eq(Arsenal.T.leech_tendrils.n[3], 1)
            local g = with("leech_tendrils", 3)
            local px, py = center(g)
            local a = fish(g, px + 100, py, 500)
            ticks(function() Arsenal.tick(g, DT) end, 0.6)
            t.ok(a.hp < 500, "lashed")
            t.ok(a.bleed and a.bleed > 0, "bleeding")
            ticks(function() Arsenal.tick(g, DT) end, 0.3)
            local dmg = g.run.damage or {}
            t.ok((dmg.leech_tendrils or 0) > 0, "its lashes and bleed are its own on the damage screen")
            t.eq(dmg.stinging_cells, nil, "not Stinging Cells'")
            t.eq(dmg.rending_teeth, nil, "nor Rending Teeth's")
        end)
    end,

    ["Pack Hunter: a lunge every 3 s (2 from II, and III); III's bite kills a wounded fish outright"] = function(t)
        gills(function()
            t.eq(Arsenal.T.pack_hunter.every[3], 2)
            local g = with("pack_hunter", 3)
            local px, py = center(g)
            local a = fish(g, px + 100, py - 100, 1000)
            a.hp = 700                                      -- (wounded: under 75%)
            ticks(function() Arsenal.tick(g, DT) end, 2.05)
            t.ok(a.dead or a.hp <= 0, "killed outright")
            t.ok(((g.run.damage or {}).pack_hunter or 0) > 0, "credited to Pack Hunter")
            local g2 = with("pack_hunter", 2)
            local x, y = center(g2)
            local b = fish(g2, x + 100, y - 100, 1000)
            b.hp = 700
            ticks(function() Arsenal.tick(g2, DT) end, 2.05)
            t.ok(b.hp > 600, "II only bites")
        end)
    end,

    ["not live, the old Gills numbers stand"] = function(t)
        H.withOld(function()
            t.eq(Arsenal.T.bone_shards.n[3], 4)
            t.eq(Items.BAIT_FISH[3], 5)
            t.near(Items.PILOT_EVERY[3], 1.25, 1e-9)
            t.near(Arsenal.T.pack_hunter.every[3], 1.5, 1e-9)
        end)
    end,
}
