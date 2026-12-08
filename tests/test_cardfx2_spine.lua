-- The card expansion's Spine (cardfx2.lua; research/card-expansion.md): the
-- shape of your attack.
local CardFx = require("cardfx")
local X = require("cardfx2")
local Marks = require("marks")
local Pool = require("pool")
local Game = require("game")
local Traits = require("traits")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function fish(g, cx, cy, hp, max)
    local a = { type = "drone", hp = hp or 50, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    a.maxHp = max or a.hp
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

-- One glob of the spit, as addGlob makes it (decorated by the cards).
local function spit(g, x, y, vx, vy)
    return Traits.api().addGlob(g, x or 300, y or 400, vx or 0, vy or -600, "basic", 1)
end
local function repeatFor(seconds, fn)
    local n = math.floor(seconds / DT + 0.5)
    for _ = 1, n do fn(DT) end
end
local function globs(g)
    local n = 0
    for _, b in ipairs(g.bullets) do if b.owner == "player" then n = n + 1 end end
    return n
end

return {
    ["Venom Streamers: globs trail venom that poisons fish touching it; III spreads at death"] = function(t)
        local g = with("venom_streamers", 3)
        local b = spit(g, 300, 400)
        t.eq(b.trail, "venom")
        X.tick(g, DT)
        t.ok(#g.cardfx2.trails >= 1, "a trail point where it is")
        local a = fish(g, 300, 405, 100)
        local c = fish(g, 330, 405, 100)
        g.bullets = {}
        X.tick(g, DT)
        t.eq(a.venomStacks, 1, "a fish in the trail is poisoned")
        X.tick(g, 0.5)
        t.eq(a.venomStacks, 1, "once a second")
        local stacks = c.venomStacks or 0
        Traits.api().damageFish(g, a, 999)
        t.ok((c.venomStacks or 0) >= stacks + 2, "III: a fish dying in it spreads 2")
    end,

    ["Venom Darts: every 2 s darts fly at the fish near you; each lands 2 stacks"] = function(t)
        local g = with("venom_darts", 2)
        local p = g.player
        fish(g, p.x, p.y - 200); fish(g, p.x + 60, p.y - 220); fish(g, p.x - 60, p.y - 220)
        X.tick(g, 1.9)
        t.eq(globs(g), 0)
        X.tick(g, 0.2)
        t.eq(globs(g), 3, "3 darts at II")
        local a = fish(g, 900, 100)
        CardFx.onHit(g, a, 1, "attack", g.bullets[1])
        t.eq(a.venomStacks, 2)
    end,

    ["Acid Lance: globs fly 30% faster and corrode the fish they hit; III pierces one more"] = function(t)
        local g = with("acid_lance", 1)
        local b = spit(g, 300, 400, 0, -600)
        t.near(b.vy, -780, 1e-6, "30% faster")
        local a = fish(g, 300, 200)
        CardFx.onHit(g, a, 1, "attack", b)
        t.eq(a.corrodeStacks, 1)
        local p0 = g.stats.globPierce or 0
        Pool.upgrade(g, "acid_lance"); Pool.upgrade(g, "acid_lance")
        Game.applyUpgrades(g)
        t.eq((g.stats.globPierce or 0) - p0, 1, "III: one more fish")
    end,

    ["Bursting Globs: a glob that ends leaves an acid pool; III's burns"] = function(t)
        local g = with("bursting_globs", 3)
        local b = spit(g)
        b.spent = true
        local a = fish(g, 300, 200)
        CardFx.onHit(g, a, 1, "attack", b)
        local pool = g.trait.pools[#g.trait.pools]
        t.ok(pool and pool.corrode == 1, "a pool where it hit")
        t.near(pool.t, 2.5, 1e-9); t.near(pool.dps, 0.5, 1e-9)
        local n = #g.trait.pools
        local c = spit(g)
        CardFx.globGone(g, c)
        t.eq(#g.trait.pools, n + 1, "and where one leaves the water")
    end,

    ["Static Wake: globs zap fish they pass close by, once each; III paralyses"] = function(t)
        local g = with("static_wake", 3)
        local b = spit(g, 300, 400, 0, 0)
        local a = fish(g, 340, 400, 100)
        local far = fish(g, 500, 400, 100)
        X.tick(g, DT)
        t.ok(a.hp < 100, "zapped within 50 px")
        t.eq(far.hp, 100)
        local hp = a.hp
        X.tick(g, DT)
        t.eq(a.hp, hp, "once a glob")
        t.ok((a.para or 0) > 0, "III paralyses")
    end,

    ["Flash Bulbs: every 3rd glob flashes where it ends, paralysing fish near"] = function(t)
        local g = with("flash_bulbs", 1)
        local a = fish(g, 300, 200)
        local b1, b2, b3 = spit(g), spit(g), spit(g)
        t.ok(not b1.bulb and not b2.bulb and b3.bulb, "the 3rd")
        b3.spent = true
        CardFx.onHit(g, a, 1, "attack", b3)
        t.near(a.para, 0.5, 1e-9)
    end,

    ["Seeking Spit: globs home; III's misses hatch a spore"] = function(t)
        local g = with("seeking_spit", 3)
        local b = spit(g)
        t.ok(b.mods and b.mods.seek and b.mods.seek > 4, "sharp homing at II")
        CardFx.globGone(g, b)
        local spores = 0
        for _, o in ipairs(g.bullets) do if o.spore then spores = spores + 1 end end
        t.eq(spores, 1, "a spore where it left")
    end,

    -- W89 (the owner, 2026-12-08: "a weird green effect lingering at the top
    -- of the screen"): the spore was decorated as the spit, so it was a
    -- seeker too; made at the top edge flying up, it left at once, missed,
    -- and hatched another there, without end.
    ["Seeking Spit III: its spore swims back in, and never hatches another (W89)"] = function(t)
        local g = with("seeking_spit", 3)
        local b = spit(g, 300, g.world.top - 20, 0, -600)    -- (a miss, out through the top)
        CardFx.globGone(g, b)
        local sp = g.bullets[#g.bullets]
        t.ok(sp and sp.spore, "the spore")
        t.ok(not sp.seeker, "not a seeker of the spit's")
        t.ok(sp.vy > 0, "back down into the water, the way the glob came")
        local before = #g.bullets
        CardFx.globGone(g, sp)
        t.eq(#g.bullets, before, "a spore leaving the water hatches nothing")
    end,

    -- (The owner, 2026-12-08: the spore swims at the nearest fish.)
    ["Seeking Spit III: with a fish in the water, its spore swims at the nearest"] = function(t)
        local g = with("seeking_spit", 3)
        local o = fish(g, 600, 400)
        local b = spit(g, 300, g.world.top - 20, 0, -600)
        CardFx.globGone(g, b)
        local sp = g.bullets[#g.bullets]
        t.ok(sp and sp.spore, "the spore")
        local dx, dy = o.cx - sp.x - (sp.w or 0) / 2, o.cy - sp.y - (sp.h or 0) / 2
        t.ok(sp.vx > 0 and sp.vy > 0, "toward the fish, down and right")
        t.ok(math.abs(math.atan2(sp.vy, sp.vx) - math.atan2(dy, dx)) < 0.15, "at it")
    end,

    ["A spore is not the spit: the Spine's cards pass it by, its source set as it is made (W89)"] = function(t)
        local g = with("seeking_spit", 3)
        Pool.take(g, "venom_streamers")
        Game.applyUpgrades(g)
        g.dmgSrc = nil
        CardFx.spores(g, 300, 300, 3, "spore_storm")
        t.eq(g.dmgSrc, nil, "the source put back")
        local n = 0
        for _, o in ipairs(g.bullets) do
            if o.spore then
                n = n + 1
                t.ok(not o.seeker and not o.trail, "no Spine card on a spore")
                t.eq(o.src, "spore_storm")
                t.eq(o.mods.seek, Traits.SPORE_SEEK, "its own homing")
            end
        end
        t.eq(n, 3)
        t.ok(spit(g).seeker and spit(g).trail, "the spit still takes them")
    end,

    ["Seeking Spit III in play: a miss at the top hatches one spore, and the top stays clear (W89)"] = function(t)
        local g = with("seeking_spit", 3)
        g.budgetLeft = 0
        g.aliens = { fish(g, 1100, 650, 1e9) }               -- (far from the miss: out of a spore's reach)
        spit(g, 200, g.world.top + 4, 0, -600)
        local seen, made = setmetatable({}, { __mode = "k" }), 0
        repeatFor(3, function(dt)
            g:update(dt, {})
            for _, o in ipairs(g.bullets) do
                if o.spore and not seen[o] then seen[o], made = true, made + 1 end
            end
        end)
        t.eq(made, 1, "one spore for the one miss")
        for _, o in ipairs(g.bullets) do
            t.ok(not (o.spore and o.y < g.world.top + 20), "no spore left at the top")
        end
    end,

    ["Budding Globs: the first hit buds 2 (3) globs at 40%, once"] = function(t)
        local g = with("budding_globs", 1)
        local b = spit(g)
        local a = fish(g, 300, 200, 999)
        CardFx.onHit(g, a, 1, "attack", b)
        t.eq(globs(g), 3, "the glob and 2 buds")
        CardFx.onHit(g, a, 1, "attack", b)
        t.eq(globs(g), 3, "only its first hit")
        t.eq(g.bullets[2].hits[a], true, "the buds fly on past the fish")
    end,

    ["Siphon Spout: the spit fires 1 (2) globs behind you; III's ink"] = function(t)
        local g = with("siphon_spout", 3)
        CardFx.volley(g, 300, 400, 0, -1, 600, 1)
        t.eq(globs(g), 2)
        t.ok(g.bullets[1].vy > 0 and g.bullets[2].vy > 0, "both behind")
        local a = fish(g, 300, 600)
        CardFx.onHit(g, a, 1, "attack", g.bullets[1])
        t.ok(Marks.inked(a), "III inks")
    end,

    ["Ink Lines: globs leave ink that slows enemy shots crossing it; III wipes them"] = function(t)
        local g = with("ink_lines", 1)
        spit(g, 300, 400, 0, 0)
        X.tick(g, DT)
        g.bullets[#g.bullets + 1] = { x = 300, y = 400, w = 9, h = 9, owner = "alien", kind = "pellet", vx = 0, vy = 300 }
        X.tick(g, DT)
        local e = g.bullets[#g.bullets]
        t.near(e.vy, 150, 1e-6, "slowed to half, once")
        X.tick(g, DT)
        t.near(e.vy, 150, 1e-6)
        Pool.upgrade(g, "ink_lines"); Pool.upgrade(g, "ink_lines")
        g.cardfx2.trails = {}
        g.bullets[1].trailT = 0                                -- (its next point, at III)
        g.bullets[#g.bullets + 1] = { x = 300, y = 400, w = 9, h = 9, owner = "alien", kind = "pellet", vx = 0, vy = 300 }
        X.tick(g, DT)
        local n = 0
        for _, o in ipairs(g.bullets) do if o.owner == "alien" then n = n + 1 end end
        t.eq(n, 0, "III wipes them")
    end,

    ["Bloodhound Spit: a killing glob turns to a wounded fish and flies on; III bleeds it"] = function(t)
        local g = with("bloodhound", 3)
        local b = spit(g)
        b.spent = true
        local a = fish(g, 300, 200, 1)
        local w = fish(g, 450, 200, 20, 50)
        a.dead = true
        CardFx.onHit(g, a, 1, "attack", b)
        t.ok(not b.spent and b.vx > 0, "on its way to the next fish")
        CardFx.onHit(g, w, 1, "attack", b)
        t.ok((w.bleed or 0) > 0, "III: its next hit bleeds")
    end,

    ["Lamprey Globs: every 4th glob latches on, biting 3 times over 1 s"] = function(t)
        local g = with("lamprey_globs", 1)
        local a = fish(g, 300, 200, 100)
        local last
        for _ = 1, 4 do last = spit(g) end
        t.ok(last.lamprey, "the 4th")
        CardFx.onHit(g, a, 1, "attack", last)
        local hp = a.hp
        repeatFor(1.05, function(dt) X.tick(g, dt) end)
        t.ok(a.hp < hp, "bitten on")
        t.eq(#g.cardfx2.latches, 0, "3 bites, then gone")
    end,

    ["Heavy Pearls: globs half again as big (twice at II), slower; III shoves on the first hit"] = function(t)
        local g = with("heavy_pearls", 1)
        local plain = Traits.api().addGlob(g, 300, 400, 0, -600, "basic", 1)
        t.near(plain.scale, 1.5, 1e-9)
        t.near(plain.vy, -540, 1e-6, "10% slower")
        Pool.upgrade(g, "heavy_pearls"); Pool.upgrade(g, "heavy_pearls")
        local b = spit(g)
        t.near(b.scale, 2, 1e-9)
        local a = fish(g, 300, 200)
        local y0 = a.cy
        CardFx.onHit(g, a, 1, "attack", b)
        t.near(y0 - a.cy, 30, 1e-6, "shoved along its flight")
    end,

    ["Orbit Pearls: every 4th glob circles you, blocking shots, then flies at a fish"] = function(t)
        local g = with("orbit_pearls", 3)
        fish(g, 300, 100)
        local last
        for _ = 1, 3 do last = spit(g) end
        t.ok(last.orbit, "the 3rd at III")
        g.bullets = { last }
        local p = g.player
        repeatFor(0.3, function(dt) X.tick(g, dt) end)
        local cx, cy = last.x + last.w / 2, last.y + last.h / 2
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        t.near(math.sqrt((cx - px) ^ 2 + (cy - py) ^ 2), 56, 1, "circling you")
        g.shellCharges = 0
        for _ = 1, 4 do
            g.bullets[#g.bullets + 1] = { x = cx - 4, y = cy - 4, w = 9, h = 9, owner = "alien", kind = "pellet", vx = 0, vy = 0 }
            X.tick(g, 0)
        end
        t.eq(#g.bullets, 1, "the shots it touched are gone")
        t.eq(g.shellCharges, 1, "III: 4 swallowed load a shell")
        repeatFor(0.6, function(dt) X.tick(g, dt) end)
        t.eq(last.orbit, nil, "then off")
        t.ok(last.vy < 0, "at the fish")
    end,
}
