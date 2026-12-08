-- The card expansion's Maw (cardfx2.lua; research/card-expansion.md): what
-- your attack does when it hits.
local CardFx = require("cardfx")
local X = require("cardfx2")
local Marks = require("marks")
local Pool = require("pool")
local Game = require("game")
local Traits = require("traits")
local H = love.filesystem.load("helpers.lua")()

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

local function enemyShots(g)
    local n = 0
    for _, b in ipairs(g.bullets) do if b.owner == "alien" then n = n + 1 end end
    return n
end
local function playerGlobs(g)
    local n = 0
    for _, b in ipairs(g.bullets) do if b.owner == "player" then n = n + 1 end end
    return n
end

return {
    ["Lionfish Barbs: a poisoned fish takes 1 more stack (2 at II); III spreads one at 8"] = function(t)
        local g = with("lionfish_barbs", 1)
        local a, clean = fish(g, 300, 200), fish(g, 400, 200)
        CardFx.onHit(g, a, 1)
        t.eq(a.venomStacks, nil, "a clean fish: nothing")
        Marks.poison(g, a, 1)
        CardFx.onHit(g, a, 1)
        t.eq(a.venomStacks, 2, "one more")
        Pool.upgrade(g, "lionfish_barbs"); Pool.upgrade(g, "lionfish_barbs")
        for _ = 1, 3 do CardFx.onHit(g, a, 1) end
        t.eq(a.venomStacks, 8)
        t.eq(clean.venomStacks, 1, "at 8, one spreads to the nearest clean fish")
    end,

    ["Cone Snail Dart: every 5th hit fires a dart at a clean fish; it lands 3 stacks"] = function(t)
        local g = with("cone_dart", 1)
        local a, b = fish(g, 300, 200), fish(g, 450, 200)
        for _ = 1, 4 do CardFx.onHit(g, a, 1) end
        t.eq(playerGlobs(g), 0)
        CardFx.onHit(g, a, 1)
        t.eq(playerGlobs(g), 1, "the dart")
        local dart = g.bullets[1]
        t.ok(dart.coneDart and dart.vx > 0, "a dart flying at the clean fish")
        CardFx.onHit(g, b, 1, "attack", dart)
        t.eq(b.venomStacks, 3)
    end,

    ["Acid Drool: hits drip a corroding pool, 1 s (2 s from II); III's burns"] = function(t)
        local g = with("acid_drool", 1)
        local a = fish(g, 300, 200)
        CardFx.onHit(g, a, 1)
        local p = g.trait.pools[#g.trait.pools]
        t.ok(p and p.corrode == 1 and p.dps == 0, "a corroding pool")
        t.near(p.t, 1, 1e-9)
        Pool.upgrade(g, "acid_drool"); Pool.upgrade(g, "acid_drool")
        CardFx.onHit(g, a, 1)
        p = g.trait.pools[#g.trait.pools]
        t.near(p.t, 2, 1e-9); t.near(p.dps, 0.5, 1e-9, "III burns")
    end,

    ["Dissolving Spit: a glob goes through a fish at 5 corrode stacks (3 at II); III corrodes the next"] = function(t)
        local g = with("dissolving_spit", 1)
        local a, b = fish(g, 300, 200), fish(g, 300, 150)
        local glob = { spent = true }
        Marks.corrode(g, a, 4)
        CardFx.onHit(g, a, 1, "attack", glob)
        t.ok(glob.spent, "4 stacks: it stops")
        Marks.corrode(g, a, 1)
        CardFx.onHit(g, a, 1, "attack", glob)
        t.ok(not glob.spent and glob.hits[a], "5 stacks: it goes on, past this fish")
        Pool.upgrade(g, "dissolving_spit"); Pool.upgrade(g, "dissolving_spit")
        local c = fish(g, 300, 260)
        Marks.corrode(g, c, 3)
        glob = { spent = true }
        CardFx.onHit(g, c, 1, "attack", glob)
        t.ok(not glob.spent, "3 stacks from II")
        CardFx.onHit(g, b, 1, "attack", glob)
        t.eq(b.corrodeStacks, 2, "III: the next fish corrodes 2")
    end,

    -- (A chance a hit, the owner's pick, 2026-12-02: every 3rd hit on a
    -- fish rarely came, the fish dead first.)
    ["Static Spit: a chance on any hit paralyses (20%, 25% from II); III arcs for half"] = function(t)
        local function rolls(g, v) g.rng = { random = function(_, a, b) if a then return b and a or 1 end return v end } end
        local g = with("static_spit", 1)
        local a = fish(g, 300, 200)
        rolls(g, 0.21)
        for _ = 1, 4 do CardFx.onHit(g, a, 4) end
        t.eq(a.para, nil, "a roll over 20%: never")
        rolls(g, 0.19)
        CardFx.onHit(g, a, 4)
        t.near(a.para, 0.5, 1e-9, "under 20%: the first hit")
        Pool.upgrade(g, "static_spit"); Pool.upgrade(g, "static_spit")
        local b = fish(g, 360, 200, 100)
        local c = fish(g, 430, 200)                          -- (b in its arc's reach, a not)
        rolls(g, 0.24)
        CardFx.onHit(g, c, 4)
        t.near(c.para, 1, 1e-9, "1 s from II, under 25%")
        t.ok(b.hp < 100, "III: the shock arcs")
    end,

    ["Photophore Spit: a lit fish's death flashes, paralysing fish near it; III hits them"] = function(t)
        local g = with("photophore_spit", 3)
        local a, b = fish(g, 300, 200, 5), fish(g, 350, 200, 100)
        CardFx.onHit(g, a, 1)
        t.ok(a.photoLit, "lit")
        Traits.api().damageFish(g, a, 99)
        t.ok(a.dead)
        t.near(b.para, 1, 1e-9, "paralysed 1 s")
        t.ok(b.hp < 100, "III: and hit")
    end,

    -- (A chance a hit, as Static Spit's: the owner's pick, 2026-12-03; three
    -- hits on one fish rarely came, the fish dead first.)
    ["Seeding Spit: a chance on any hit sprouts the fish (20%, 25% from II); III bursts 3 at death"] = function(t)
        local function rolls(g, v) g.rng = { random = function(_, a, b) if a then return b and a or 1 end return v end } end
        local g1 = with("seeding_spit", 1)
        local s = fish(g1, 300, 200, 100)
        rolls(g1, 0.21)
        for _ = 1, 4 do CardFx.onHit(g1, s, 1) end
        t.ok(not s.sprout, "a roll over 20%: never")
        rolls(g1, 0.19)
        CardFx.onHit(g1, s, 1)
        t.ok(s.sprout, "under 20%: the first hit")
        Pool.upgrade(g1, "seeding_spit")
        local s2 = fish(g1, 300, 300, 100)
        rolls(g1, 0.24)
        CardFx.onHit(g1, s2, 1)
        t.ok(s2.sprout, "under 25% from II")
        local g = with("seeding_spit", 3)
        local a = fish(g, 300, 200, 100)
        fish(g, 500, 200, 100)
        rolls(g, 0)
        CardFx.onHit(g, a, 1)
        t.ok(a.sprout, "sprouting")
        X.tick(g, 1.6)
        t.eq(playerGlobs(g), 1, "a spore after 1.5 s")
        Traits.api().damageFish(g, a, 999)
        t.eq(playerGlobs(g), 4, "III: 3 more as it dies")
    end,

    ["Cordyceps Bite: a hit on a fish below 1/4 health turns it; III throws 2 spores"] = function(t)
        local g = with("cordyceps_bite", 1)
        local a, b = fish(g, 300, 200, 20, 50), fish(g, 400, 200, 10, 50)
        CardFx.onHit(g, a, 1)
        t.eq(a.frenzy, nil, "at 2/5: not yet")
        CardFx.onHit(g, b, 1)
        t.ok(b.frenzy, "below 1/4: turned")
        Pool.upgrade(g, "cordyceps_bite"); Pool.upgrade(g, "cordyceps_bite")
        local c = fish(g, 300, 300, 15, 50)
        CardFx.onHit(g, c, 1)
        t.ok(c.frenzy, "below 1/3 from II")
        t.eq(playerGlobs(g), 2, "III: 2 spores as it turns")
    end,

    ["Murk Spit: hits slow fish 1 s (2 s at II); III inks a slowed fish"] = function(t)
        local g = with("murk_spit", 1)
        local a = fish(g, 300, 200)
        CardFx.onHit(g, a, 1)
        t.near(a.slowT, 1, 1e-9)
        Pool.upgrade(g, "murk_spit"); Pool.upgrade(g, "murk_spit")
        CardFx.onHit(g, a, 1)
        t.ok(Marks.inked(a), "III: a slowed fish is inked")
        t.near(a.slowT, 2, 1e-9)
    end,

    ["Shroud Spit: hits wipe enemy shots near the fish; III gives back dash"] = function(t)
        local g = with("shroud_spit", 3)
        local a = fish(g, 300, 200)
        g.bullets[#g.bullets + 1] = { x = 320, y = 200, w = 9, h = 9, owner = "alien", kind = "pellet", vx = 0, vy = 0 }
        g.bullets[#g.bullets + 1] = { x = 500, y = 200, w = 9, h = 9, owner = "alien", kind = "pellet", vx = 0, vy = 0 }
        g.dashRegen = { 1.0 }
        CardFx.onHit(g, a, 1)
        t.eq(enemyShots(g), 2, "not inside the shot pass")
        X.tick(g, 0)
        t.eq(enemyShots(g), 1, "the next tick: the shot by the fish is wiped, the far one kept")
        t.ok(g.dashRegen[1] < 1.0, "III: some dash back")
    end,

    ["Serrated Teeth: hits on wounded fish bleed; III spills the bleed at death"] = function(t)
        local g = with("serrated_teeth", 1)
        local a, b = fish(g, 300, 200, 50), fish(g, 340, 200, 30, 50)
        CardFx.onHit(g, a, 1)
        t.eq(a.bleed, nil, "a healthy fish: no bleed")
        CardFx.onHit(g, b, 1)
        t.ok((b.bleed or 0) > 0, "a wounded one bleeds")
        Pool.upgrade(g, "serrated_teeth"); Pool.upgrade(g, "serrated_teeth")
        CardFx.onHit(g, b, 1)
        t.near(b.bleed, 6, 1e-9, "6 s from II")
        Traits.api().damageFish(g, b, 999)
        t.ok((a.bleed or 0) > 0, "III: its death bleeds the fish beside it")
    end,

    ["Gutting Bite: hits finish fish below 10% (20% at II); III adds 2 to the chain"] = function(t)
        local g = with("gutting_bite", 1)
        local a, b = fish(g, 300, 200, 8, 50), fish(g, 400, 200, 4, 50)
        CardFx.onHit(g, a, 1)
        t.ok(not a.dead, "16%: kept")
        CardFx.onHit(g, b, 1)
        t.ok(b.dead, "8%: finished")
        Pool.upgrade(g, "gutting_bite"); Pool.upgrade(g, "gutting_bite")
        g.chain = 0
        CardFx.onHit(g, a, 1)
        t.ok(a.dead, "below 20% from II")
        t.ok(g.chain >= 3, "III: 2 more on the chain (and the kill's own)")
    end,

    -- (W73, the owner's pick, 2026-12-08: "hits mend 10 chitin instead of
    -- healing 20".)
    ["Pearl Spit: every 30 hits mend 10 chitin, once a wave; III loads a shell with the chitin whole"] = function(t)
        local g = with("pearl_spit", 1)
        local a = fish(g, 300, 200, 9999)
        g.hp, g.chitin = 10, 0
        for _ = 1, 29 do CardFx.onHit(g, a, 1) end
        t.eq(g.chitin, 0)
        CardFx.onHit(g, a, 1)
        t.eq(g.chitin, 10, "the 30th mends 10 chitin")
        t.eq(g.hp, 10, "and heals nothing")
        for _ = 1, 30 do CardFx.onHit(g, a, 1) end
        t.eq(g.chitin, 10, "once a wave")
        Pool.upgrade(g, "pearl_spit"); Pool.upgrade(g, "pearl_spit")
        g.chitin, g.shellCharges = g.stats.chitinMax, 0
        for _ = 1, 20 do CardFx.onHit(g, a, 1) end
        t.eq(g.shellCharges, 1, "III: with the chitin whole, a shell")
    end,

    ["Clamshell Lip: every 6th hit on a fish near you loads a shell; III shoves it"] = function(t)
        local g = with("clam_lip", 1)
        local p = g.player
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        local nearFish, farFish = fish(g, px, py - 100, 9999), fish(g, px, py - 400, 9999)
        g.shellCharges = 0
        for _ = 1, 6 do CardFx.onHit(g, farFish, 1) end
        t.eq(g.shellCharges, 0, "far hits: nothing")
        for _ = 1, 6 do CardFx.onHit(g, nearFish, 1) end
        t.eq(g.shellCharges, 1, "the 6th close hit loads a shell")
        Pool.upgrade(g, "clam_lip"); Pool.upgrade(g, "clam_lip")
        local y0 = nearFish.cy
        CardFx.onHit(g, nearFish, 1)
        t.near(y0 - nearFish.cy, 40, 1e-6, "III: shoved 40 px away")
    end,
}
