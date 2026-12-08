-- The Belly's new cards (cardfx.lua; the card set, phase D, D7): what
-- kills and eating do.
local CardFx = require("cardfx")
local Pool = require("pool")
local Game = require("game")
local Traits = require("traits")
local Arsenal = require("arsenal")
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
    g.aliens, g.bullets, g.pickups, g.budgetLeft = {}, {}, {}, 99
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

-- A fish's death, as the game runs it (traits.lua, then the new cards).
local function dies(g, a, bite)
    for i = #g.aliens, 1, -1 do if g.aliens[i] == a then table.remove(g.aliens, i) end end
    a.dead = true
    Traits.onKill(g, a, bite)
    CardFx.onKill(g, a, bite)
end

local function shot(x, y)
    return { x = x - 3, y = y - 3, w = 6, h = 6, owner = "alien", vx = 0, vy = 0, kind = "pellet" }
end

local function belly(fn) fn() end   -- (every part is on the new cards)

return {
    ["Red Tide Vial: a poisoned fish's death poisons fish within 70 px (105 from II), 2 stacks; III's last twice as long"] = function(t)
        belly(function()
            local g = with("red_tide_vial", 1)
            local a, near, far = fish(g, 300, 200, 500), fish(g, 360, 200, 500), fish(g, 400, 200, 500)
            a.venom, a.venomStacks = 3, 1
            dies(g, a)
            t.eq(near.venomStacks, 2, "two stacks")
            t.eq(far.venomStacks, nil, "70 px at I")
            local g3 = with("red_tide_vial", 3)
            local b, c = fish(g3, 300, 200, 500), fish(g3, 390, 200, 500)
            b.venom, b.venomStacks = 3, 1
            dies(g3, b)
            t.ok(c.venomStacks == 2 and c.venom >= 8, "105 px; twice as long")
        end)
    end,

    ["Death Bloom: big fish burst within 110 px (130 from II, and III); III poisons 4 stacks"] = function(t)
        belly(function()
            t.eq(Arsenal.T.death_bloom.r[3], 130)
            t.eq(Arsenal.T.death_bloom.dmg[3], 1, "R2: a 1.0 hit")
            local g = with("death_bloom", 3)
            local big, near = fish(g, 300, 200, 500), fish(g, 400, 200, 500)
            big.elite = "armoured"
            dies(g, big)
            Arsenal.tick(g, DT)
            t.ok(near.hp < 500, "hurt")
            t.eq(near.venomStacks, 4, "4 stacks at III")
        end)
    end,

    ["Acid Bloat: a corroded fish's death leaves acid for 2 s (3 from II); III's burns"] = function(t)
        belly(function()
            local g = with("acid_bloat", 1)
            local a = fish(g, 300, 200, 500)
            a.corrodeStacks, a.corrodeT = 1, 4
            local n0 = #g.trait.pools
            dies(g, a)
            local p = g.trait.pools[#g.trait.pools]
            t.eq(#g.trait.pools, n0 + 1)
            t.ok(p.corrode == 1 and p.life == 2 and p.dps == 0, "corroding, 2 s, no burn")
            local clean = fish(g, 500, 200, 500)
            local before = #g.trait.pools
            dies(g, clean)
            t.eq(#g.trait.pools, before, "not a clean fish")
            local g3 = with("acid_bloat", 3)
            local b = fish(g3, 300, 200, 500)
            b.corrodeStacks, b.corrodeT = 1, 4
            dies(g3, b)
            t.eq(g3.trait.pools[#g3.trait.pools].dps, 0.5, "III burns")
            t.ok(CardFx.canCause(with("caustic_spit", 1), "corrode", {}), "it needs a corroder: Caustic Spit is one")
        end)
    end,

    ["Storm Gut: every 12th kill (9th from II) paralyses and hits fish within 150 px; III arcs to 4 beyond"] = function(t)
        belly(function()
            local g = with("storm_gut", 1)
            local px, py = center(g)
            local near = fish(g, px + 100, py, 500)
            for _ = 1, 11 do dies(g, fish(g, 700, 100, 1)) end
            CardFx.bellyTick(g, DT)
            t.eq(near.hp, 500, "not yet")
            dies(g, fish(g, 700, 100, 1))
            CardFx.bellyTick(g, DT)
            t.ok(near.hp < 500 and (near.para or 0) > 0, "the 12th: a storm")
            local g3 = with("storm_gut", 3)
            local x, y = center(g3)
            local beyond = {}
            for k = 1, 5 do beyond[k] = fish(g3, x + 160 + k * 30, y, 500) end
            for _ = 1, 9 do dies(g3, fish(g3, 900, 100, 1)) end
            CardFx.bellyTick(g3, DT)
            local hit = 0
            for _, b in ipairs(beyond) do if b.hp < 500 then hit = hit + 1 end end
            t.eq(hit, 4, "arcs to 4 beyond")
        end)
    end,

    ["Rupture Cysts: a kill may rupture (15%, 20% from II), chaining; III's throw 3 spores"] = function(t)
        belly(function()
            local g = with("rupture_cysts", 3)
            g.rng = { random = function() return 0 end }
            local a, near = fish(g, 300, 200, 500), fish(g, 340, 200, 500)
            dies(g, a)
            t.eq(#g.trait.ruptures, 1, "ruptured")
            Traits.tick(g, DT)
            t.ok(near.hp < 500, "hurt nearby")
            local spores = 0
            for _, b in ipairs(g.bullets) do if b.spore then spores = spores + 1 end end
            t.eq(spores, 3)
            local g1 = with("rupture_cysts", 1)
            g1.rng = { random = function() return 0.16 end }
            dies(g1, fish(g1, 300, 200, 500))
            t.eq(#g1.trait.ruptures, 0, "15% at I")
        end)
    end,

    ["Carrion Lice: 2 lice a kill (3 from II, and III); III's louse kills hatch a spore that breeds no lice"] = function(t)
        belly(function()
            t.eq(Arsenal.T.carrion_lice.n[3], 3)
            local g = with("carrion_lice", 3)
            g.liceKill = true
            dies(g, fish(g, 300, 200, 1))
            g.liceKill = false
            local s
            for _, b in ipairs(g.bullets) do if b.spore then s = b end end
            t.ok(s and s.fromLice, "a spore")
            local lice = #g.arsenal.lice
            g.hitGlob = s
            dies(g, fish(g, 400, 200, 1))
            g.hitGlob = nil
            t.eq(#g.arsenal.lice, lice, "its kill releases none")
        end)
    end,

    -- (III's wipe is a cloud since the owner's Ink rework, 2026-12-04.)
    ["Ink Gut: a kill within 1 s of a dash inks fish within 100 px (140 from II); III leaves a cloud"] = function(t)
        belly(function()
            local g = with("ink_gut", 3)
            local a, near = fish(g, 300, 200, 500), fish(g, 400, 200, 500)
            g.bullets = { shot(330, 200) }
            Traits.onDash(g)
            dies(g, a)
            t.ok((near.inkT or 0) > 0, "inked")
            t.eq(#g.bullets, 1, "the cloud takes it in its own tick, not mid-way through the loop over shots")
            t.eq(#(g.inkClouds or {}), 1, "III: a cloud where it died")
            require("ink").update(g, DT)
            local left = 0
            for _, b in ipairs(g.bullets) do if b.owner == "alien" then left = left + 1 end end
            t.eq(left, 0, "the shot in it is taken")
            local late = with("ink_gut", 1)
            local b, c = fish(late, 300, 200, 500), fish(late, 350, 200, 500)
            Traits.onDash(late)
            late.run.time = late.run.time + 1.5
            dies(late, b)
            t.ok(not c.inkT, "too long after the dash")
        end)
    end,

    ["Ink Bladder: every 20 kills (15 from II) you vanish in an ink cloud; III inks fish"] = function(t)
        belly(function()
            local g = with("ink_bladder", 3)
            local px, py = center(g)
            local near = fish(g, px + 100, py, 500)
            g.player.invulnerable = 0
            for _ = 1, 14 do dies(g, fish(g, 900, 100, 1)) end
            g.bullets = { shot(px + 60, py) }
            t.eq(g.player.invulnerable, 0, "not yet")
            dies(g, fish(g, 900, 100, 1))
            t.ok(g.player.invulnerable >= 1, "untouchable")
            t.eq(#(g.inkClouds or {}), 1, "a cloud on you (the Ink rework: was a wipe)")
            require("ink").update(g, DT)
            local left = 0
            for _, b in ipairs(g.bullets) do if b.owner == "alien" then left = left + 1 end end
            t.eq(left, 0, "the shot in it is taken")
            t.ok(require("ink").seenAt(g), "and you're hidden in it")
            t.ok((near.inkT or 0) > 0, "III inks")
        end)
    end,

    ["Blood Scent: in a chain of 5 (4 from II, and III) kills hurt fish near; III's bleed"] = function(t)
        belly(function()
            t.eq(Arsenal.T.predator_scent.chain[3], 4)
            local g = with("predator_scent", 3)
            g.chain = 4
            local a, near = fish(g, 300, 200, 500), fish(g, 340, 200, 500)
            dies(g, a)
            Arsenal.tick(g, DT)
            t.ok(near.hp < 500, "hurt")
            t.ok(near.bleed and near.bleedSrc == "predator_scent", "III bleeds, credited to it")
        end)
    end,

    ["Blood Meal: wounded fish drop 1 more meat (2 from II); III's meat gives tempo, to 30%"] = function(t)
        belly(function()
            local g = with("feeding_frenzy", 2)
            local function meat() local n = 0; for _, k in ipairs(g.pickups) do if k.kind == "meat" then n = n + 1 end end; return n end
            local a = fish(g, 300, 200, 100)
            a.hp = 50
            CardFx.hitMul(g, a)                        -- (a hit on it while wounded)
            local m0 = meat()
            dies(g, a)
            t.eq(meat() - m0, 2, "two more")
            local whole = fish(g, 400, 200, 100)       -- (killed from full health: not wounded)
            local m1 = meat()
            dies(g, whole)
            t.eq(meat(), m1, "a fish killed whole drops no more")
            local g3 = with("feeding_frenzy", 3)
            Traits.onEat(g3, 4)
            t.near(g3.trait.hunger, 0.12, 1e-9, "3% a piece")
            Traits.onEat(g3, 40)
            t.near(g3.trait.hunger, 0.30, 1e-9, "to 30%")
        end)
    end,

    ["Shrapnel Bones: 3 splinters (4 from II); III one more each 10 max chitin"] = function(t)
        belly(function()
            local g = with("shrapnel_bones", 3)
            g.chitin, g.spare = 20, 0
            dies(g, fish(g, 300, 200, 1))
            local q = g.arsenal.shrapnel[#g.arsenal.shrapnel]
            t.eq(q.n, 6, "4 and 2 for 20 chitin")
            -- (W73: the most chitin grown, so a broken one throws as many.)
            g.chitin = 0
            dies(g, fish(g, 300, 200, 1))
            q = g.arsenal.shrapnel[#g.arsenal.shrapnel]
            t.eq(q.n, 6, "the chitin broken: still 2 for the 20 grown")
        end)
    end,

    -- The owner, 2026-12-01: "I wanted the spines to do 40% of spit damage,
    -- not 40% of enemy health".
    ["Shrapnel Bones: a splinter hits for 40% of your spit"] = function(t)
        belly(function()
            local g = with("shrapnel_bones", 1)
            g.stats.damage = 10
            local spit = require("traits").api().addGlob(g, 300, 190, 0, -1, "basic", 1).damage
            g.bullets = {}
            dies(g, fish(g, 300, 200, 1))
            g:update(1 / 120, {})
            local n = 0
            for _, b in ipairs(g.bullets) do
                if b.src == "shrapnel_bones" then
                    n = n + 1
                    t.near(b.damage, 0.4 * spit, 1e-6, "40% of the spit")
                end
            end
            t.ok(n >= 3, "the splinters flew")
        end)
    end,

    ["Leech Barb: 40 meat heals (30 from II, and III); III grows a spare layer at full health"] = function(t)
        belly(function()
            t.eq(Traits.LEECH_MEAT[3], 30)
            local g = with("leech_barb", 3)
            g.hp, g.spare = g.stats.hpMax, 0
            Traits.onEat(g, 30)
            t.eq(g.spare, 1, "a spare layer")
            local g2 = with("leech_barb", 2)
            g2.hp, g2.spare = g2.stats.hpMax, 0
            Traits.onEat(g2, 30)
            t.eq(g2.spare, 0, "II: none at full")
            g2.hp = 10
            Traits.onEat(g2, 30)
            t.eq(g2.hp, 10 + require("health").of(g2, require("health").HEAL), "II: heals below full")
        end)
    end,

    -- (W73, the owner's pick, 2026-12-08: "healing past full becomes chitin".)
    ["Leech Barb: what it heals past full mends the chitin; III's spare layer only with both full"] = function(t)
        belly(function()
            local g = with("leech_barb", 2)
            local most = g.stats.hpMax
            g.hp, g.chitin = most - 5, 0
            Traits.onEat(g, 30)
            t.eq(g.hp, most, "5 healed")
            t.near(g.chitin, 15, 1e-9, "the other 15 of its 20 mend the chitin")
            Traits.onWaveStart(g)
            g.hp, g.chitin = most, 0
            Traits.onEat(g, 30)
            t.near(g.chitin, 20, 1e-9, "at full health, all of it mends")
            t.eq(g.spare or 0, 0)
            local g3 = with("leech_barb", 3)
            g3.hp, g3.chitin, g3.spare = g3.stats.hpMax, 10, 0
            Traits.onEat(g3, 30)
            t.eq(g3.chitin, 20, "III: the chitin broken, it mends first")
            t.eq(g3.spare, 0, "no spare layer")
            Traits.onWaveStart(g3)
            Traits.onEat(g3, 30)
            t.eq(g3.spare, 1, "both full: a spare layer")
        end)
    end,

    ["a kill by a glob, mid-way through the loop over the shots, can wipe shots safely (the sweep's crash)"] = function(t)
        belly(function()
            local g = with("ink_gut", 3)
            Pool.take(g, "ink_bladder")
            Game.applyUpgrades(g)
            local px, py = center(g)
            Traits.onDash(g)
            g.cardfx.bladderKills = 14
            for k = 1, 6 do
                local a = fish(g, px - 150 + k * 50, py - 200, 1)
                g.bullets[#g.bullets + 1] = { x = a.cx - 2, y = a.cy - 2, w = 4, h = 4, owner = "player", vx = 0, vy = 0,
                    damage = 5, hits = {} }
                g.bullets[#g.bullets + 1] = shot(a.cx + 8, a.cy + 30)
            end
            local ok, err = pcall(function() g:update(DT, {}) end)
            t.ok(ok, tostring(err))
            g:update(DT, {})
            local left = 0
            for _, b in ipairs(g.bullets) do if b.owner == "alien" then left = left + 1 end end
            t.ok(left < 6, "the wipes happened, a tick later")
        end)
    end,

}
