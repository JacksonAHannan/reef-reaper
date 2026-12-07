-- Shared helpers for the simulation tests (loaded with love.filesystem.load).
local Game = require("game")
local Pool = require("pool")
require("champions").ON = false   -- (tests of a wave's own fish clear it by emptying it: test_champions turns them on)
require("descent").ON = false     -- (tests of a boss's spoils go straight to the molt: test_descent turns it on)
-- A wave's own fish, as its table lays them out: the themed waves are
-- tested on their own (test_themes.lua turns them on).
Game.THEMES_ON = false
-- And off the beat (beat.lua: volleys and turns from wave 5): the deep
-- waves' fish shoot and attack on their own clocks, as before W55 (and as
-- the first four waves still do). The beat's own tests turn it on.
require("beat").ON = false

local H = {}
H.DT = 1 / 120

-- A started run (the Spitfin, or creature: the Moray for the Jaw, which is
-- its alone since the user's playtest notes, 2026-11-29).
function H.started(seed, creature)
    local g = Game.new({ seed = seed or 1 })
    if creature then g:setCreature(creature) end
    g:keypressed("return")
    return g
end

-- One hit from the end (W52: health.lua): a sliver of health, no chitin and
-- none regrowing for a good while, no spare layer. Returns g.
function H.lastHit(g)
    g.hp, g.chitin, g.spare, g.chitinWait = 1, 0, 0, 1e9
    return g
end

-- What the creature has left to lose: its health, its chitin, a spare layer
-- counted far over both (health.lua). A hit lowers it; standing it compares.
function H.life(g)
    return (g.hp or 0) + (g.chitin or 0) + (g.spare or 0) * 1000
end

-- Whole: the most health and chitin, no spare layer. Returns g.
function H.whole(g)
    g.hp, g.chitin, g.spare = g.stats.hpMax, g.stats.chitinMax, 0
    return g
end

-- A started run of a new profile: the systems still to open closed
-- (milestones.lua; a run from H.started has every one).
function H.newPlayer(seed, creature)
    local g = Game.new({ seed = seed or 1 })
    if creature then g:setCreature(creature) end
    g:setGates(require("milestones").closed(require("save").defaults()))
    g:keypressed("return")
    return g
end

-- A fresh run that begins at wave n: skips an empty pick after wave n-1.
function H.startAtWave(n, seed, creature)
    local g = H.started(seed, creature)
    g.mode, g.wave, g.bullets = "draft", n - 1, {}
    g.levelsBanked, g.bossPickDue = 0, false
    g.draft = { kind = "trophy", offers = {} }
    g:draftSkip()
    H.calmTide(g)
    return g
end

-- After the picks the next wave's tide is chosen (tides.lua): take Calm
-- Waters, the wave as it comes, when that screen is up.
function H.calmTide(g)
    if g.mode == "shop" then g:shopLeave() end         -- the shop after every wave (shop.lua)
    -- (Levels still banked: leaving takes their picks first, the Den; take
    -- the first each time, then leave again.)
    for _ = 1, 20 do
        if not (g.mode == "draft" and g.draft and g.draft.fromShop) then break end
        g:draftPick(1)
        if g.mode == "shop" then g.shopLeaveNext = nil; g:shopLeave() end
    end
    if g.mode == "tide" then g:chooseTide(1) end
    return g
end

-- End the run's current wave and open its first pick: a mutation draft
-- (with `levels` banked, default 1), or a trophy draft when levels is 0 and
-- the wave earns one. offers replaces the drawn cards.
function H.toDraft(g, offers, levels)
    g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
    g.levelsBanked = levels or 1
    g:update(H.DT, {})                       -- the wave ends: waveclear
    g.waveTimer = 0
    g:update(H.DT, {})                       -- the clear ends: the shop (the Den) opens
    -- (The Den, 2026-12-02: the levels wait in the shop; its GROW opens
    -- their picks, which go back to it when spent.)
    if g.mode == "shop" and (g.levelsBanked or 0) > 0 then g:shopGrow() end
    -- (A level is a stat pick now, shop.lua; given offers make it a card
    -- pick as levels used to be, for the tests of card picks.)
    if offers and g.draft then
        g.draft.kind, g.draft.offers = "item", offers
        g.draft.variants, g.draft.tiers = g.draft.variants or {}, g.draft.tiers or {}
    end
    return g
end

-- Give a run an item through draftPick, without moving on a wave
-- (research/items-design.md: one copy of each, so there is no count). Each
-- pick respawns the current wave, so call this before setting up a scene.
-- giveItem is the same: former mutations and trophies are one pool now.
function H.give(g, id)
    g.mode = "draft"
    g.levelsBanked, g.bossPickDue = 1, false
    g.draft = { kind = "item", offers = { id } }
    g.wave = g.wave - 1                      -- the pick starts the next wave; stay on this one
    g:draftPick(1)
    H.calmTide(g)
    return g
end
H.giveItem = H.give

-- Upgrade a card the run has, one tier (as the shop's UPGRADE does), without moving
-- on a wave (like H.give).
function H.upgrade(g, id)
    assert(Pool.upgrade(g, id), "could not upgrade " .. id)
    g.run.upgrades[#g.run.upgrades + 1] = id
    Game.applyUpgrades(g)
    return g
end

-- A piece of meat right on the creature.
function H.meatOnPlayer(g)
    local p = g.player
    return { kind = "meat", cx = p.x + p.w / 2, cy = p.y + p.h / 2, vx = 0, vy = 0, t = 0, phase = 0 }
end

function H.run(g, seconds, input)
    for _ = 1, math.max(1, math.floor(seconds / H.DT + 0.5)) do g:update(H.DT, input or {}) end
end

-- Stop the swarm acting (no dives, formation fire, sniper charges, mothership)
-- so a test controls every threat. Entry flights and reinforcements continue.
function H.calm(g)
    g.diveTimer, g.fireTimer, g.snipeTimer = math.huge, math.huge, math.huge
    g.mineTimer, g.hookTimer, g.riftTimer = math.huge, math.huge, math.huge   -- the content pass's attackers
    g.lobTimer, g.pulseTimer, g.beamTimer = math.huge, math.huge, math.huge   -- the new attackers (attackers.lua)
    g.ambushTimer, g.sweepTimer = math.huge, math.huge
    g.pilferTimer, g.broodTimer = math.huge, math.huge         -- the support fish (attackers.lua)
    g.coilTimer, g.chainJellyTimer, g.mendTimer = math.huge, math.huge, math.huge   -- the Coilers, Chain Jellies and Wrasses
    g.rayTimer = math.huge                                                         -- the Electric Rays
    g.beat = { wave = g.wave, timer = math.huge, group = 0 }                       -- the volleys (beat.lua, from wave 5)
    g.motherAt = nil
end

-- Calm the swarm, stop auto-fire, and wait until every slotted enemy has
-- arrived in formation. Returns the list of enemies in formation.
function H.settle(g, maxSeconds)
    H.calm(g)
    g.fireCooldown = math.huge
    local t = 0
    while t < (maxSeconds or 15) do
        H.run(g, 0.25)
        t = t + 0.25
        local waiting = false
        for _, a in ipairs(g.aliens) do
            if a.slot and a.state ~= "formation" then waiting = true end
        end
        if not waiting then break end
    end
    local list = {}
    for _, a in ipairs(g.aliens) do
        if a.state == "formation" then list[#list + 1] = a end
    end
    return list
end

function H.hasEvent(g, kind)
    for _, e in ipairs(g.events) do
        if e.kind == kind then return e end
    end
    return nil
end

function H.count(g, owner)
    local n = 0
    for _, b in ipairs(g.bullets) do
        if b.owner == owner then n = n + 1 end
    end
    return n
end

-- Drop an enemy shot right on the ship.
function H.shootPlayer(g)
    local p = g.player
    g.bullets[#g.bullets + 1] = { x = p.x, y = p.y, w = 9, h = 9, owner = "alien", vx = 0, vy = 0 }
end

-- Put a stationary player shot on an enemy's hitbox.
function H.shootAt(g, a)
    g.bullets[#g.bullets + 1] = { x = a.x + a.w / 2 - 2, y = a.y + a.h / 2 - 2, w = 4, h = 4,
        owner = "player", vx = 0, vy = 0, damage = 1 }
end

-- A stationary player shot on an enemy that kills it outright (its whole
-- health), for tests about what a kill does, not how many hits it takes.
function H.shootDead(g, a)
    g.bullets[#g.bullets + 1] = { x = a.x + a.w / 2 - 2, y = a.y + a.h / 2 - 2, w = 4, h = 4,
        owner = "player", vx = 0, vy = 0, damage = a.hp / (a.taken or 1) + 1 }
end

-- fn(...) with boss.lua's switches set as given ({ GULPER = false } for the
-- old eel, { DREAD = false } for the old squid), then put back as they were,
-- even if it fails. All the tests share one Lua state, so a switch left
-- changed would change every later test's boss.
function H.switched(set, fn, ...)
    local Boss = require("boss")
    local was = {}
    for k, v in pairs(set) do was[k] = Boss[k]; Boss[k] = v end
    local res = { pcall(fn, ...) }
    for k, v in pairs(was) do Boss[k] = v end
    if not res[1] then error(res[2], 0) end
    return unpack(res, 2, table.maxn(res))
end

-- A whole test file under H.switched(set): each of its tests runs with the
-- switches set (the old eel's and old squid's own tests, 2026-12-06: they
-- stay while their code stays, behind the switches' off).
function H.switchedSuite(set, suite)
    local out = {}
    for name, fn in pairs(suite) do
        out[name] = function(...) return H.switched(set, fn, ...) end
    end
    return out
end

function H.contains(list, item)
    for _, x in ipairs(list) do if x == item then return true end end
    return false
end

return H
