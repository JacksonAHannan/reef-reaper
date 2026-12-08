-- Thralls bite a boss (W84; the owner, 2026-12-08: "Bite boss parts too"):
-- with no fish to hunt they bite its parts, each bite a fifth of a fish's, so
-- a full swarm adds about the bare spit's damage a second. keystones.lua.
local Game = require("game")
local Boss = require("boss")
local Champions = require("champions")
local Creatures = require("creatures")
local DmgFeed = require("dmgfeed")
local Keystones = require("keystones")
local Swarm = require("swarm")
local Traits = require("traits")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT
local T = Keystones.T.thrall

local function thrall(x, y) return { x = x, y = y, type = "drone", form = 1, life = T.life, cool = 0 } end

-- A fight with boss kind, the thrall card grown to tier, n thralls up at the
-- boss's middle, its entrance over, no spit of the creature's own.
local function fight(kind, n, tier)
    local g = H.started(4)
    H.give(g, "thrall")
    for _ = 2, tier or 1 do H.upgrade(g, "thrall") end
    Game.startBoss(g, kind or "jelly")
    g.boss.entering = 0
    g.player.invulnerable = 999
    g.fireCooldown = math.huge
    g:update(DT, {})                                  -- (its armor set up: bosskit.lua)
    local up = {}
    for i = 1, n or 1 do up[i] = thrall(g.boss.cx, g.boss.cy) end
    g.keystone = { thralls = up, rise = {}, undertowT = 0 }
    return g, g.boss
end

-- The boss's armor off, so what a bite deals reaches its health.
local function bare(b) b.armor, b.armorBroke = 0, true end

local function dealt(g) return (g.run.damage or {}).thrall or 0 end

local function health(b)
    local n = 0
    for _, p in ipairs(b.list) do n = n + p.hp end
    return n
end

-- A fish bite's damage (keystones.lua).
local function fishBite(g) return T.dmg * g.stats.damage * Traits.damageMul(g) end

return {
    ["with no fish to hunt a thrall swims to the boss and bites it, credited to Thrall"] = function(t)
        local g, b = fight("jelly", 1)
        bare(b)
        local h = g.keystone.thralls[1]
        h.x, h.y = 60, g.world.h - 60
        local hp = health(b)
        local mode = DmgFeed.mode
        DmgFeed.clear()
        DmgFeed.mode = "all"
        local numbered = 0
        for _ = 1, math.floor(5 / DT) do
            g.aliens = {}                                 -- (no summons: nothing else to hunt)
            Keystones.tick(g, DT)
            numbered = math.max(numbered, DmgFeed.count())
        end
        DmgFeed.mode = mode
        DmgFeed.clear()
        t.ok(health(b) < hp, "the boss lost health")
        t.near(dealt(g), hp - health(b), 1e-6, "all of it the card's on the damage screen")
        t.ok(numbered > 0, "and it shows damage numbers")
        local x, y, w, hh = Boss.box(b, b.parts.core)
        t.ok(h.x > x and h.x < x + w and h.y > y and h.y < y + hh, "it stays on the bell")
    end,

    ["a bite on a part is a fifth of a fish's, plain: no dash's shred on the armor, no parry"] = function(t)
        local g, b = fight("jelly", 1)
        t.ok(b.armorMax and b.armor == b.armorMax, "armored")
        b.open = 0
        local armor, hp = b.armor, b.parts.core.hp
        Keystones.tick(g, DT)
        t.near(armor - b.armor, fishBite(g) * T.boss * Traits.bossHitMul(g), 1e-9, "its own damage, once")
        t.eq(b.parts.core.hp, hp, "the armor took it")
        t.eq(b.parried or 0, 0, "no parry")
        t.eq(b.biteTip, nil, "no tentacle's tip taken")
        local after = b.armor
        Keystones.tick(g, DT)
        t.eq(b.armor, after, "no second bite before it is ready")
    end,

    ["a full swarm adds at most the bare Spitfin's spit a second"] = function(t)
        local def = Creatures.get("spitfin")
        local g, b = fight("jelly", T.max)
        bare(b)
        local spit = def.volley * g.stats.damage * Traits.damageMul(g) / g.stats.fireCooldown
        local seconds = 4
        for _ = 1, math.floor(seconds / DT) do
            g.aliens = {}
            for _, h in ipairs(g.keystone.thralls) do h.life = T.life end
            Keystones.tick(g, DT)
        end
        t.eq(#g.keystone.thralls, T.max)
        local perSecond = dealt(g) / seconds / Traits.bossHitMul(g)
        t.ok(perSecond <= spit * 1.05, "at most the spit's: " .. perSecond .. " against " .. spit)
        t.ok(perSecond >= spit * 0.7, "and a real help: " .. perSecond .. " against " .. spit)
    end,

    ["they spread over a part, not all on one spot"] = function(t)
        local g = fight("jelly", T.max)
        for _ = 1, math.floor(2 / DT) do
            g.aliens = {}
            Keystones.tick(g, DT)
        end
        local list = g.keystone.thralls
        for i = 1, #list do
            for j = i + 1, #list do
                local d = math.sqrt((list[i].x - list[j].x) ^ 2 + (list[i].y - list[j].y) ^ 2)
                t.ok(d > 3, "thralls " .. i .. " and " .. j .. " apart")
            end
        end
    end,

    ["a fish comes first: the boss is left alone while one is in reach"] = function(t)
        local g, b = fight("jelly", 1)
        bare(b)
        local f = Swarm.spawnCrawler(g, "diver", b.cx - 400, b.cy + 200, 100)
        f.state = "cruise"
        local h = g.keystone.thralls[1]
        local x0, y0 = h.x, h.y
        local from = math.sqrt((f.cx - x0) ^ 2 + (f.cy - y0) ^ 2)
        t.ok(from < 900, "the fish is in reach")
        local hp = health(b)
        Keystones.tick(g, DT)
        t.eq(health(b), hp, "no bite on the boss it sat on")
        t.ok(math.sqrt((f.cx - h.x) ^ 2 + (f.cy - h.y) ^ 2) < from, "off after the fish")
    end,

    ["a boss still entering is not bitten: the thrall waits by you"] = function(t)
        local g, b = fight("jelly", 1)
        b.entering = 1
        local h, p = g.keystone.thralls[1], g.player
        h.x, h.y = 60, 120
        local function away() return math.sqrt((h.x - p.x - p.w / 2) ^ 2 + (h.y - p.y - p.h / 2) ^ 2) end
        local d0 = away()
        local hp = health(b)
        Keystones.tick(g, 0.2)
        t.ok(away() < d0 - 10, "it comes to you")
        t.eq(health(b), hp); t.eq(dealt(g), 0)
    end,

    ["a boss kill a thrall's bite pays raises another only at III"] = function(t)
        local was = T.chance
        T.chance = { 1, 1, 1 }
        local ok, err = pcall(function()
            for _, tier in ipairs({ 1, 3 }) do
                local g, b = fight("jelly", 1, tier)
                bare(b)
                local total = 0
                for _, p in ipairs(b.list) do total = total + p.max end
                b.killHp = total / Game.BOSS.KILLS - 0.001      -- (the next bite pays a kill)
                local chain = g.chain
                Keystones.tick(g, DT)
                t.eq(g.chain, chain + 1, "tier " .. tier .. ": a kill paid")
                t.eq(#g.keystone.rise, tier == 3 and 1 or 0, "tier " .. tier)
                t.eq(g.thrallKill, nil)
                t.eq(g.dmgSrc, nil)
            end
        end)
        T.chance = was
        if not ok then error(err, 0) end
    end,

    -- The Dread Squid's arms keep a box at the screen's sides while they are
    -- out of the water: nothing there to bite.
    ["they bite only what is in the water: not the Dread Squid's arms while they are out of it"] = function(t)
        local g, b = fight("squid", 1)
        t.ok(b.dread, "the Dread Squid")
        local arm = b.parts.arm1
        t.eq(b.arms[1], nil, "its arm out of the water")
        local x, y, w, hh = Boss.box(b, arm)
        local h = g.keystone.thralls[1]
        h.x, h.y = x + w / 2 + 4, y + hh / 2
        local x0, armor = h.x, b.armor
        for _ = 1, math.floor(4 / DT) do
            g.aliens = {}
            Keystones.tick(g, DT)
        end
        t.eq(arm.hp, arm.max, "the arm untouched")
        t.ok(h.x > x0 + 50, "off to the eye instead")
        t.ok(b.armor < armor or b.parts.core.hp < b.parts.core.max, "and bites it")
    end,

    ["every depth's boss is bitten, and a thrall can land the last bite"] = function(t)
        for _, kind in ipairs({ "jelly", "eel", "squid" }) do
            local g, b = fight(kind, T.max)
            bare(b)
            local hp = health(b)
            for _ = 1, math.floor(3 / DT) do
                g.player.invulnerable = 999
                g.fireCooldown = math.huge
                g.aliens = {}
                g:update(DT, {})
            end
            t.ok(health(b) < hp, kind .. ": bitten")
            t.ok(dealt(g) > 0, kind)
        end
        local g, b = fight("jelly", T.max)
        bare(b)
        b.parts.core.hp = 0.05
        Keystones.tick(g, DT)
        t.eq(g.boss, nil, "beaten")
        t.ok(dealt(g) > 0)
        g:update(DT, {})
        t.eq(g.mode, "waveclear")
    end,

    -- A champion is one of the swarm's fish: thralls bit it before W84.
    ["a champion is bitten as any fish, through its armour as a plain hit"] = function(t)
        local g = H.started(4)
        H.give(g, "thrall")
        H.calm(g)
        g.fireCooldown = math.huge
        local f = Swarm.spawnCrawler(g, "diver", 300, 300, 500)
        f.state, f.champion, f.taken, f.biteMul = "cruise", "bellwether", Champions.TAKEN, Champions.BITE
        g.aliens = { f }
        g.keystone = { thralls = { thrall(f.cx, f.cy) }, rise = {}, undertowT = 0 }
        local hp = f.hp
        Keystones.tick(g, DT)
        t.near(hp - f.hp, fishBite(g) * Champions.TAKEN * Traits.hitMul(g, f), 1e-9, "no dash's bite")
        t.ok(dealt(g) > 0)
    end,
    -- Their time waits for the boss (the owner, 2026-12-08): carried into a
    -- boss fight, they trail you on until it has entered and can be bitten.
    ["carried into a boss fight, they trail you until it can be bitten, their time stopped"] = function(t)
        local g = H.started(4)
        H.give(g, "thrall")
        g.player.invulnerable = 999
        g.fireCooldown = math.huge
        local h = thrall(g.player.x, g.player.y + 40)
        g.keystone = { thralls = { h }, rise = {}, undertowT = 0 }
        Keystones.onClear(g)
        Game.startBoss(g, "jelly")
        t.ok((g.boss.entering or 0) > 0, "the boss is entering")
        t.ok(g.keystone.following and g.keystone.waitBoss, "they wait")
        local life = h.life
        Keystones.tick(g, 0.5)
        t.eq(h.life, life, "their time stopped while it enters")
        t.ok(g.keystone.following, "still trailing")
        g.boss.entering = 0
        Keystones.tick(g, DT)
        t.ok(not g.keystone.following and not g.keystone.waitBoss, "off they go")
        t.ok(h.life < life, "their time runs again")
        -- A wave start is as before: off at once.
        local w = H.started(4)
        H.give(w, "thrall")
        local h2 = thrall(w.player.x, w.player.y + 40)
        w.keystone = { thralls = { h2 }, rise = {}, undertowT = 0 }
        Keystones.onClear(w)
        Keystones.launch(w)
        t.ok(not w.keystone.following and h2.dash, "a wave: at once")
    end,
}
