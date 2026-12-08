-- The shop's Crest cards (the owner, 2026-12-02: "We need to create more
-- 'crest' cards"; their picks, research/crest-cards.md, local): the crest
-- flashes and the banners (crestfx.lua).
local CardFx = require("cardfx")
local Crest = require("crestfx")
local Marks = require("marks")
local Pool = require("pool")
local Game = require("game")
local Traits = require("traits")
local Families = require("families")
local H = love.filesystem.load("helpers.lua")()

local function fish(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 500, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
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

local function center(g) return g.player.x + g.player.w / 2, g.player.y + g.player.h / 2 end

-- Ten hits on fish a (the crest flashes on every 10th: cardfx2.lua crestHit).
local function tenHits(g, a)
    for _ = 1, Crest.EVERY do require("cardfx2").crestHit(g, a, 1) end
end

-- A run whose family fam is at rank r (the banner's rules read the ranks).
local function ranked(id, tier, fam, r)
    local g = with(id, tier)
    g.ranks = g.ranks or {}
    g.ranks[fam] = r
    return g
end

local function enemyShot(g, x, y)
    g.bullets[#g.bullets + 1] = { x = x - 4.5, y = y - 4.5, w = 9, h = 9, owner = "alien", kind = "pellet", vx = 0, vy = 0 }
end

return {
    -- (The systems synthesis, 2026-12-02: the flashes moved off the dash,
    -- the Fins' job, to every 10th hit, as the Crest's Thunderclap counts.)
    ["Wasp Crest: every 10th hit poisons the fish around the one hit"] = function(t)
        local g = with("wasp_crest", 2)
        local x, y = center(g)
        local a, b, far = fish(g, x + 20, y), fish(g, x + 70, y), fish(g, x + 300, y)
        for _ = 1, Crest.EVERY - 1 do require("cardfx2").crestHit(g, a, 1) end
        t.ok(not b.venom, "nine hits: no flash")
        require("cardfx2").crestHit(g, a, 1)
        t.eq(b.venomStacks, 2, "the 10th: within 90 px, 2 stacks")
        t.ok(not far.venom, "not 280 px away")
    end,

    ["Bile Crest: corrodes; III leaves acid where you are"] = function(t)
        local g = with("bile_crest", 3)
        local x, y = center(g)
        local b = fish(g, x + 110, y)
        tenHits(g, fish(g, x + 10, y))
        t.eq(b.corrodeStacks, 2, "130 px at III: 2 stacks")
        local pooled = false
        for _, p in ipairs(g.trait.pools) do if p.src == "bile_crest" then pooled = true end end
        t.ok(pooled, "an acid pool")
    end,

    ["Lamp Crest: paralyses the fish around you; III's flash lights the dark"] = function(t)
        local g = with("lamp_crest", 3)
        local x, y = center(g)
        local b = fish(g, x + 100, y)
        tenHits(g, fish(g, x + 10, y))
        t.ok((b.para or 0) >= 0.5, "paralysed 0.5 s")
        local e = H.hasEvent(g, "crestflash")
        t.ok(e and e.light, "the flash, lighting the dark")
    end,

    ["Puffball Crest: releases spores; III's kills release one more"] = function(t)
        local g = with("puffball_crest", 3)
        local x, y = center(g)
        tenHits(g, fish(g, x + 10, y))
        local n, hatch = 0, true
        for _, b in ipairs(g.bullets) do
            if b.spore and b.src == "puffball_crest" then n = n + 1; hatch = hatch and b.hatch end
        end
        t.eq(n, 3, "3 spores at III")
        t.ok(hatch, "each one's kill releases one more")
    end,

    -- (III's wipe is a cloud on you since the owner's Ink rework, 2026-12-04.)
    ["Sepia Crest: inks the fish around you; III a cloud on you takes the shots nearby"] = function(t)
        local g = with("sepia_crest", 3)
        local x, y = center(g)
        local b = fish(g, x + 120, y)
        enemyShot(g, x + 30, y); enemyShot(g, x + 300, y)
        tenHits(g, fish(g, x + 10, y))
        require("ink").update(g, 1 / 120)                       -- (the cloud takes them in its own tick)
        t.ok(Marks.inked(b), "inked within 130 px")
        local left = 0
        for _, s in ipairs(g.bullets) do if s.owner == "alien" then left = left + 1 end end
        t.eq(left, 1, "the near shot is gone, the far one not")
    end,

    ["Red Crest: wounds the fish around you; III refills the chain's timer"] = function(t)
        local g = with("red_crest", 3)
        local x, y = center(g)
        local b = fish(g, x + 100, y)
        g.chain, g.chainTimer = 4, 0.1
        tenHits(g, fish(g, x + 10, y))
        t.ok(b.bleed and b.bleed >= 3, "bleeding 3 s")
        t.near(g.chainTimer, g.stats.chainWindow, 1e-9, "the chain's timer refilled")
    end,

    ["Pearl Crest: swallows the shots around you; III loads a shell for each"] = function(t)
        local g = with("pearl_crest", 3, "spitfin")
        local x, y = center(g)
        g.shellCharges = 0
        enemyShot(g, x + 30, y); enemyShot(g, x - 40, y)
        tenHits(g, fish(g, x + 10, y))
        require("cardfx2").tick(g, 1 / 120)                    -- (the swallow comes at the next tick)
        local left = 0
        for _, s in ipairs(g.bullets) do if s.owner == "alien" then left = left + 1 end end
        t.eq(left, 0, "both swallowed")
        t.eq(g.shellCharges, 2, "a shell each")
    end,

    -- Regression (the crash sweep, 2026-12-02): a flash set off by a spit's
    -- hit is inside the shot pass; its swallow and wipe must wait a tick.
    ["a flash from a spit's hit, with enemy shots about, swallows them next tick"] = function(t)
        local g = with("pearl_crest", 3, "spitfin")
        g.items.sepia_crest = 3
        g.fireCooldown = 0
        g.player.invulnerable = 99
        local x, y = center(g)
        for k = 1, 6 do fish(g, x - 60 + k * 20, y - 140, 1000) end
        for k = 1, 8 do enemyShot(g, x - 40 + k * 10, y - 20) end
        g.crestHits = Crest.EVERY - 1
        for _ = 1, 90 do g:update(1 / 120, {}) end
        t.ok(true, "no crash")
    end,

    -- The banners: each tier strengthens one more of the family's rank rules,
    -- once the family reaches that rank; offered from its rank 2.
    ["a banner is offered only from its family's rank 2"] = function(t)
        local g = H.started(1)
        local seen = false
        for k = 1, 60 do
            local offers = Pool.offer(g.rng, g, 6, {})
            for _, id in ipairs(offers) do t.ok(id ~= "acid_banner", "no Acid Banner below rank 2") end
        end
        g.ranks = { ACID = 2 }
        for k = 1, 300 do
            for _, id in ipairs(Pool.offer(g.rng, g, 6, {})) do if id == "acid_banner" then seen = true end end
        end
        t.ok(seen, "offered at rank 2")
    end,

    ["Venom Banner: Virulence 4 higher; II Contagion passes all; III Plague Carrier every 1 s"] = function(t)
        local g = ranked("venom_banner", 1, "VENOM", 6)
        local base = require("cardfx").venomCap(g)
        t.eq(Traits.venomCap(g), Crest.B.virulence + base, "I: 4 higher")
        t.ok(not Crest.banner(g, "VENOM", 4), "I strengthens the rank-2 rule only")
        Pool.upgrade(g, "venom_banner"); Pool.upgrade(g, "venom_banner")
        t.ok(Crest.banner(g, "VENOM", 4) and Crest.banner(g, "VENOM", 6), "III: all three")
        g.ranks.VENOM = 4
        t.ok(not Crest.banner(g, "VENOM", 6), "but a rule only from its rank")
        -- Contagion: a dying fish passes all its stacks
        g.ranks.VENOM = 6
        local x, y = center(g)
        local a, b = fish(g, x + 200, y), fish(g, x + 260, y)
        Marks.poison(g, a, 6)
        Traits.onKill(g, a)
        t.eq(b.venomStacks, 6, "all six passed")
    end,

    ["Acid Banner: Maw pools burn 4 s; II Brittle's whole hit; III pools corrode 2 more"] = function(t)
        local g = ranked("acid_banner", 3, "ACID", 6)
        local x, y = center(g)
        local a = fish(g, x + 200, y)
        Traits.onHit(g, a)
        local pool
        for _, p in ipairs(g.trait.pools) do if p.src == "rank:ACID" then pool = p end end
        t.near(pool.life, Crest.B.acidPoolTime * 2, 1e-9, "4 s, doubled by Corrosive Sea")
        t.eq(pool.corrode, Crest.B.seaCorrode, "2 more stacks")
        -- Brittle: a fish at full corrode shatters the whole hit within 80 px
        local b, c = fish(g, x + 260, y, 1000), fish(g, x + 330, y, 1000)
        Marks.corrode(g, b, 10)
        CardFx.rankHit(g, b, 10)
        t.ok(c.hp < 1000, "70 px away: the shatter reaches 80 px (it was 50)")
    end,

    ["Light Banner: +2 lures; II paralysed take 80% more; III Conduct paralyses 2"] = function(t)
        local g = ranked("light_banner", 3, "LIGHT", 6)
        local lures
        for _, m in ipairs(Traits.mods(g)) do if m.stat == "lureCount" then lures = m.add end end
        t.eq(lures, 2, "+2 lures")
        local x, y = center(g)
        local a, b = fish(g, x + 200, y), fish(g, x + 260, y)
        a.para = 1
        t.near(Traits.hitMul(g, a) / Traits.hitMul(g, b), Crest.B.paraTaken, 1e-9, "80% more")
        local c, d = fish(g, x + 230, y), fish(g, x + 290, y)
        CardFx.rankHit(g, a, 1)
        local n = 0
        for _, o in ipairs({ b, c, d }) do if (o.para or 0) > 0 then n = n + 1 end end
        t.eq(n, 2, "Conduct: the 2 nearest")
    end,

    ["Spore Banner: Spore Mother every 5th kill; II 5 seeded spores; III 3 fish turned each wave"] = function(t)
        local g = ranked("spore_banner", 3, "SPORE", 6)
        local x, y = center(g)
        local before = #g.bullets
        for _ = 1, 5 do Traits.onKill(g, fish(g, x + 200, y)) end
        t.ok(#g.bullets > before, "spores at the 5th kill")
        Traits.onWaveStart(g)
        t.eq(g.trait.waveTurn, 3, "three to turn this wave")
    end,

    -- (Retiered with the owner's Ink rework, 2026-12-04: Spilled Ink, Cover.)
    ["Ink Banner: spilled clouds 50% bigger; II Cover's first hit out of ink deals double"] = function(t)
        local Ink = require("ink")
        local g = ranked("ink_banner", 2, "INK", 4)
        local x, y = center(g)
        Ink.onInkedDeath(g, x + 200, y)
        local c = g.inkClouds[#g.inkClouds]
        t.near(c.r, Ink.SPILL.r * Crest.B.spillMul * g.world.scale, 1e-9, "50% wider")
        t.near(c.life, Ink.SPILL.life * Crest.B.spillMul, 1e-9, "and longer")
        g.inkCover = true
        t.near(Ink.coverMul(g), Crest.B.coverMul, 1e-9, "Cover: double")
        t.near(Ink.coverMul(g), 1, 1e-9, "spent by that hit")
        local plain = ranked("ink_banner", 1, "INK", 4)
        plain.inkCover = true
        t.near(Ink.coverMul(plain), Ink.COVER.mul, 1e-9, "I: Cover's own 50%")
    end,

    ["Blood Banner: chains 1.6 s longer; II never below 6 once at 6; III bosses 3x"] = function(t)
        local g = ranked("blood_banner", 3, "BLOOD", 6)
        local add
        for _, m in ipairs(Traits.mods(g)) do if m.stat == "chainWindow" then add = m.add end end
        t.near(add, Crest.B.frenzy, 1e-9, "1.6 s longer")
        g.chain = 7; t.eq(Traits.chainFloor(g), 6, "at 7: falls to 6")
        g.chain = 4; t.eq(Traits.chainFloor(g), 3, "at 4: still Bloodrush's 3")
        t.eq(Traits.bossBiteMul(g), 3, "bosses 3x")
    end,

    ["Shell Banner: a crack paralyses 2 s within 300 px; II Coral Crown twice a wave"] = function(t)
        local g = ranked("shell_banner", 2, "SHELL", 4)
        local x, y = center(g)
        local a = fish(g, x + 280, y)
        Traits.onCrack(g)
        t.ok((a.para or 0) >= 2, "2 s, 280 px away")
        Traits.onWaveStart(g)
        local HEAL = require("health").HEAL
        g.hp = 5
        g.trait.shellsLoaded = 0
        for _ = 1, 8 do Traits.onShellLoaded(g) end
        t.eq(g.hp, 5 + 2 * require("health").of(g, HEAL), "healed at the 4th and the 8th shell")
        for _ = 1, 4 do Traits.onShellLoaded(g) end
        t.eq(g.hp, 5 + 2 * require("health").of(g, HEAL), "twice a wave")
    end,

    -- The lab (2026-12-02): Fruiting Body's spores carried Skewer through
    -- whole schools, and Toxic Bloom's bursts set off bursts in a cascade.
    ["a spore is the brood's: it carries none of the attack's pierce (Skewer)"] = function(t)
        local g = with("skewer", 1)
        t.ok(g.stats.globPierce >= 1000, "Skewer: the attack through every fish")
        CardFx.spores(g, 300, 300, 3, "test")
        for _, b in ipairs(g.bullets) do
            if b.spore then t.eq(b.pierce, 0, "a spore pierces nothing") end
        end
    end,

    ["Toxic Bloom: a burst's stacks set off no burst; your own poisoning does"] = function(t)
        local g = with("toxic_bloom", 2)
        local a, b = fish(g, 300, 300, 1e6), fish(g, 330, 300, 1e6)
        Marks.poison(g, b, 3)                                 -- (3 + the burst's 6 would reach 8)
        Marks.poison(g, a, 8)
        require("cardfx2").tick(g, 1 / 120)                  -- a bursts
        t.ok((b.venomStacks or 0) >= 8, "the burst fed b to 8")
        local stacks = b.venomStacks
        require("cardfx2").tick(g, 1 / 120)
        t.eq(b.venomStacks, stacks, "fed by a burst: no burst")
        Marks.poison(g, b, 1)                                 -- your own poisoning
        require("cardfx2").tick(g, 1 / 120)
        t.ok(not b.venomStacks, "then it bursts")
    end,

    ["every creature runs with the shop's Crest at III without error"] = function(t)
        for _, c in ipairs(require("creatures").ORDER) do
            local g = H.started(2, c)
            g.items = g.items or {}
            for _, id in ipairs(Crest.FLASH_ORDER) do g.items[id] = 3 end      -- (every one at once: past the Crest's two places)
            for _, fam in ipairs(Families.ORDER) do g.items[Crest.BANNER[fam]] = 3 end
            Game.applyUpgrades(g)
            for _, fam in ipairs(Families.ORDER) do g.ranks[fam] = 6 end
            g.player.invulnerable = 99
            H.run(g, 20)
            t.ok(true, c)
        end
    end,
}
