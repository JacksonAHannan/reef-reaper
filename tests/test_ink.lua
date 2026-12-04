-- Ink: clouds and cover (the owner's rework, 2026-12-04: research/ink-
-- rework.md, local; ink.lua). Ink is on a fish or in the water, and two rules
-- hold for both: it takes enemy shots (they become yours, at the nearest fish
-- or the boss) and fish can't see you through it. The ranks are in
-- test_ranks.lua; the cards' clouds in their parts' tests.
local Game = require("game")
local Ink = require("ink")
local Marks = require("marks")
local Pool = require("pool")
local Traits = require("traits")
local CardFx = require("cardfx")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function quiet(items, creature)
    local g = H.started(1, creature)
    H.calm(g)
    g.aliens, g.bullets, g.budgetLeft = {}, {}, 99
    g.fireCooldown = math.huge
    for _, id in ipairs(items or {}) do H.give(g, id) end
    Game.applyUpgrades(g)
    return g
end
local function fish(g, cx, cy, kind, hp)
    local a = { type = kind or "drone", hp = hp or 50, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    a.maxHp = a.hp
    g.aliens[#g.aliens + 1] = a
    return a
end
local function enemyShot(g, x, y)
    local b = { x = x - 3, y = y - 3, w = 6, h = 6, owner = "alien", vx = 0, vy = 0, kind = "pellet" }
    g.bullets[#g.bullets + 1] = b
    return b
end
local function count(g, owner)
    local n = 0
    for _, b in ipairs(g.bullets) do if b.owner == owner then n = n + 1 end end
    return n
end
local function center(g) return g.player.x + g.player.w / 2, g.player.y + g.player.h / 2 end

return {
    ["a cloud takes the enemy shots in it: each becomes your plain glob at the nearest fish"] = function(t)
        local g = quiet()
        local prey = fish(g, 300, 100)
        Ink.cloud(g, 300, 400, 60, 3)
        local inside, outside = enemyShot(g, 330, 400), enemyShot(g, 600, 400)
        Ink.update(g, DT)
        local left = {}
        for _, b in ipairs(g.bullets) do left[b] = true end
        t.ok(not left[inside], "the shot in it is taken")
        t.ok(left[outside], "the one outside flies on")
        local mine = g.bullets[#g.bullets]
        t.ok(mine.owner == "player" and mine.crossfire and mine.plain, "yours, a plain hit")
        t.ok(mine.vy < 0 and math.abs(mine.vx) < math.abs(mine.vy), "at the fish above it")
        t.ok(prey)
    end,

    ["at most TAKE.rate shots a second become yours; a cloud wipes the rest"] = function(t)
        local g = quiet()
        fish(g, 300, 100)
        Ink.cloud(g, 300, 400, 60, 3)
        for i = 1, Ink.TAKE.rate + 4 do enemyShot(g, 290 + i, 400) end
        Ink.update(g, DT)
        t.eq(count(g, "alien"), 0, "every shot in it is gone")
        t.eq(count(g, "player"), Ink.TAKE.rate, "the budget's worth are yours")
    end,

    ["hidden in a cloud: fish aim where they last saw you, and see you again SEEN s after you leave"] = function(t)
        local g = quiet()
        local x, y = center(g)
        local a = fish(g, x, y - 300)
        Ink.cloud(g, x, y, 60, 3)
        Ink.update(g, DT)
        t.ok(Ink.seenAt(g), "hidden")
        -- (Swim off: last seen where you went in.)
        g.player.x = g.player.x + 200
        Game.fireAlien(g, a.cx, a.cy, x + 200, y, 300, nil, a.type, a)
        local shot = g.bullets[#g.bullets]
        t.ok(math.abs(shot.vx) < 1e-6 and shot.vy > 0, "aimed where you went in, straight down, not at you")
        Ink.update(g, Ink.SEEN / 2)
        t.ok(Ink.seenAt(g), "still lost a moment after you leave")
        Ink.update(g, Ink.SEEN)
        t.ok(not Ink.seenAt(g), "seen again")
        Game.fireAlien(g, a.cx, a.cy, x + 200, y, 300, nil, a.type, a)
        shot = g.bullets[#g.bullets]
        t.ok(shot.vx > 0, "aimed at you again")
    end,

    ["a boss's shot aimed at you while you hide turns to where it last saw you; a far-off one does not"] = function(t)
        local g = quiet()
        local x, y = center(g)
        g.inkHide = { x = x - 200, y = y }
        local bx, by = x, y - 400
        local toYou = math.atan2(y - by, x - bx)
        local turned = Ink.bossAng(g, bx, by, toYou + 0.1)
        local want = math.atan2(y - by, x - 200 - bx) + 0.1
        t.near(turned, want, 1e-9, "aimed at you: turned, keeping its spread")
        t.near(Ink.bossAng(g, bx, by, toYou + 1.2), toYou + 1.2, 1e-9, "a spiral's far shot: as it was")
        g.inkHide = nil
        t.near(Ink.bossAng(g, bx, by, toYou), toYou, 1e-9, "seen: at you")
    end,

    ["a taken shot in a boss fight flies at the boss's nearest open part"] = function(t)
        local g = H.started(3)
        H.calm(g)
        g.aliens, g.bullets = {}, {}
        g.fireCooldown = math.huge
        Game.startBoss(g, "jelly")
        local b = g.boss
        b.entering, b.cy = 0, b.targetY
        local tx, ty = Traits.api().bossAim(g, b.cx, b.cy + 300)
        t.ok(tx, "the boss has an open part")
        local glob = Ink.shotAt(g, tx, ty + 300)
        t.ok(glob and glob.owner == "player", "yours")
        t.ok(glob.vy < 0, "up at the boss")
    end,

    ["an inked fish has lost you: where you were as it was inked"] = function(t)
        local g = quiet()
        local x, y = center(g)
        local a = fish(g, 300, 100)
        Marks.ink(g, a, 2)
        t.near(a.lostX, x, 1e-9); t.near(a.lostY, y, 1e-9)
        Marks.tick(a, 3)
        t.ok(not a.lostX, "its ink wore off: it sees you")
    end,

    ["Sepia Spit III: a bonehelm fires its fan of 3, a lanternmaw a bolt through 2"] = function(t)
        local g = quiet({ "sepia_spit" })
        Pool.upgrade(g, "sepia_spit"); Pool.upgrade(g, "sepia_spit")
        fish(g, 300, 400)
        local plated = fish(g, 300, 100, "plated")
        Marks.ink(g, plated, 2)
        t.eq(count(g, "player"), 3, "a fan of 3")
        local sniper = fish(g, 500, 100, "sniper")
        Marks.ink(g, sniper, 2)
        local bolt = g.bullets[#g.bullets]
        t.eq(count(g, "player"), 4, "one bolt")
        t.eq(bolt.pierce, 1, "through 2")
    end,

    ["Far Sight III: a hit that inks runs on to the 2 fish behind, not one beside"] = function(t)
        local g = quiet({ "far_sight" })
        Pool.upgrade(g, "far_sight"); Pool.upgrade(g, "far_sight")
        local x, y = center(g)
        local a = fish(g, x, y - 400)
        local b1, b2, b3 = fish(g, x, y - 460), fish(g, x + 20, y - 500), fish(g, x - 10, y - 515)
        local beside = fish(g, x + 110, y - 400)
        Traits.api().damageFish(g, a, 1)                 -- (Far Sight III inks a far fish it hits)
        CardFx.onHit(g, a, 1, "attack")
        t.ok(Marks.inked(a), "inked by the hit")
        t.ok(Marks.inked(b1) and Marks.inked(b2), "the 2 nearest behind")
        t.ok(not Marks.inked(b3), "only 2")
        t.ok(not Marks.inked(beside), "not the one beside it")
    end,

    ["Ghostwater: a glob crossing an enemy shot takes it"] = function(t)
        local g = quiet({ "ghostwater" })
        fish(g, 300, 100)
        local s = enemyShot(g, 300, 400)
        g.bullets[#g.bullets + 1] = { x = 297, y = 397, w = 6, h = 6, owner = "player", vx = 0, vy = 0,
            mods = { ghost = 1 } }
        Traits.shotPass(g)
        local left = {}
        for _, b in ipairs(g.bullets) do left[b] = true end
        t.ok(not left[s], "taken")
        t.ok(g.bullets[#g.bullets].crossfire, "and yours")
    end,

    ["a new run starts with no ink in the water and nothing hidden"] = function(t)
        local g = quiet()
        Ink.cloud(g, 300, 300, 60, 3)
        g.inkHide, g.inkCover = { x = 1, y = 1 }, true
        g:start(2)
        t.eq(g.inkClouds, nil); t.eq(g.inkHide, nil); t.eq(g.inkCover, nil)
    end,
}
