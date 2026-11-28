-- Shared helpers for the simulation tests (loaded with love.filesystem.load).
local Game = require("game")

local H = {}
H.DT = 1 / 120

function H.started(seed)
    local g = Game.new({ seed = seed or 1 })
    g:keypressed("return")
    return g
end

-- A fresh run that begins at wave n: skips an empty draft after wave n-1,
-- then gives back the skip's scrap so the run starts with none.
function H.startAtWave(n, seed)
    local g = H.started(seed)
    g.mode, g.wave, g.bullets = "draft", n - 1, {}
    g.draft = { offers = {}, rerolls = 0 }
    g:draftSkip()
    g.scrap = 0
    return g
end

-- Put a run into the draft after its current wave, with the given cards
-- (or freshly drawn ones).
function H.toDraft(g, offers)
    g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
    g:update(H.DT, {})                       -- the wave ends: waveclear
    g.waveTimer = 0
    g:update(H.DT, {})                       -- the clear ends: draft
    if offers then g.draft.offers = offers end
    return g
end

-- Give a run n stacks of an upgrade through draftPick. Each pick restarts the
-- current wave (draftPick always begins the next one), so call this before
-- setting up a scene.
function H.give(g, id, n)
    for _ = 1, n do
        g.mode = "draft"
        g.draft = { offers = { id }, rerolls = 0 }
        g.wave = g.wave - 1                  -- draftPick starts the next wave; stay on this one
        g:draftPick(1)
    end
    return g
end

function H.run(g, seconds, input)
    for _ = 1, math.max(1, math.floor(seconds / H.DT + 0.5)) do g:update(H.DT, input or {}) end
end

-- Stop the swarm acting (no dives, formation fire, sniper charges, mothership)
-- so a test controls every threat. Entry flights and reinforcements continue.
function H.calm(g)
    g.diveTimer, g.fireTimer, g.snipeTimer = math.huge, math.huge, math.huge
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

function H.contains(list, item)
    for _, x in ipairs(list) do if x == item then return true end end
    return false
end

return H
