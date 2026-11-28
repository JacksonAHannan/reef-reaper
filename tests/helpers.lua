-- Shared helpers for the simulation tests (loaded with love.filesystem.load).
local Game = require("game")

local H = {}
H.DT = 1 / 120

function H.started(seed)
    local g = Game.new({ seed = seed or 1 })
    g:keypressed("return")
    return g
end

-- A fresh run that begins at wave n (by finishing wave n-1's clear delay).
function H.startAtWave(n, seed)
    local g = H.started(seed)
    g.mode, g.waveTimer, g.wave, g.bullets = "waveclear", 0, n - 1, {}
    g:update(H.DT, {})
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
