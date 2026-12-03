-- The Moray's Jaw after the review (the owner's picks, 2026-12-02;
-- research/moray-review.md, local): its strike swallows only its devoured
-- fish's shots, its stored shells ride the strike, a rescue tires it, its
-- speed is its flight and its return, and a Jaw already out when a rescue
-- comes strikes first.
local Game = require("game")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function moray()
    local g = H.started(1, "moray")
    H.calm(g)
    g.fireCooldown = math.huge
    g.stats.jawRegen = 0                 -- (the timed regrowth aside)
    return g
end
local function centre(g) local p = g.player; return p.x + p.w / 2, p.y + p.h / 2 end
local function shot(g, x, y, who)
    local b = { x = x - 4, y = y - 4, w = 9, h = 9, owner = "alien", vx = 0, vy = 0, shooter = who }
    g.bullets[#g.bullets + 1] = b
    return b
end
local function untilBack(g, seconds)
    local t = 0
    while g.jaw and t < (seconds or 2) do g:update(DT, {}); t = t + DT end
    return t
end

return {
    ["a strike swallows the shots of the fish it devoured, not every shot in its bite"] = function(t)
        local g = moray()
        local formed = H.settle(g)
        local cx, cy = centre(g)
        -- The nearest fish its target, the one furthest from it the other.
        table.sort(formed, function(a, b) return (a.cx - cx) ^ 2 + (a.cy - cy) ^ 2 < (b.cx - cx) ^ 2 + (b.cy - cy) ^ 2 end)
        local target, other = formed[1], formed[#formed]
        for i = #g.aliens, 1, -1 do
            if g.aliens[i] ~= target and g.aliens[i] ~= other then table.remove(g.aliens, i) end
        end
        g.bullets = {}
        local far = shot(g, 60, cy - 40, target)                         -- the target's, far from the strike
        local near = shot(g, target.cx + 20, target.cy + 10, other)      -- another fish's, in the bite
        local dx, dy = target.cx - cx, target.cy - cy
        local d = math.sqrt(dx * dx + dy * dy)
        g:update(DT, { bomb = true, aimX = dx / d, aimY = dy / d })
        untilBack(g)
        t.ok(target.dead or not H.contains(g.aliens, target), "the target devoured")
        t.ok(not H.contains(g.bullets, far), "its shot swallowed with it, wherever it was")
        t.ok(H.contains(g.bullets, near), "another fish's shot in the bite stays")
    end,

    ["its stored shells ride the strike, on from where it struck"] = function(t)
        local g = moray()
        g.aliens, g.bullets = {}, {}
        g.shellCharges, g.bombCharges = 2, 1
        g:update(DT, { bomb = true, aimX = 0, aimY = -1 })
        t.eq(g.shellCharges, 2, "held while it flies")
        for _ = 1, 200 do
            if not g.jaw or g.jaw.phase ~= "out" then break end
            g:update(DT, {})
        end
        t.eq(g.shellCharges, 0, "both fired at the strike")
        local shells = 0
        local strikeY = g.player.y - Game.JAW_RANGE
        for _, b in ipairs(g.bullets) do
            if b.shell and b.owner == "player" then
                shells = shells + 1
                t.ok(b.y + b.h / 2 < strikeY + 120, "from the strike, not the maw")
                t.ok(b.vy < 0, "on along the Jaw's line")
            end
        end
        t.eq(shells, 2)
    end,

    ["a rescue tires the Jaw for a while; a Jaw already out strikes first"] = function(t)
        local g = moray()
        g.aliens, g.bullets = {}, {}
        g.shields, g.bombCharges, g.bombCharge = 0, 2, 0
        g:update(DT, { bomb = true, aimX = 0, aimY = -1 })
        g:update(DT, {}); g:update(DT, {})
        t.ok(g.jaw and g.jaw.phase == "out", "a Jaw out")
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "rescue")
        local bites = 0
        g:update(DT, { bomb = true })
        for _, e in ipairs(g.events) do if e.kind == "jawbite" then bites = bites + 1 end end
        t.eq(g.mode, "playing", "saved")
        t.eq(bites, 1, "the Jaw that was out struck where it was")
        t.eq(g.bombCharges, 0)
        untilBack(g)
        -- Tired: no regrowth, no kill refill.
        g.stats.jawRegen = 1.0
        H.run(g, Game.JAW_TIRED - 0.6, {})
        t.eq(g.bombCharges, 0, "tired: nothing regrew")
        t.near(g.bombCharge, 0, 1e-9)
        H.run(g, 1.6, {})
        t.ok(g.bombCharges >= 1 or g.bombCharge > 0.5, "then it regrows")
    end,

    ["the fish in its strike's ring take a bite (Sharper Jaw grows it)"] = function(t)
        local function bitten(sharper)
            local g = moray()
            g.statBuffs = { sharper = sharper }
            g.stats = Game.deriveStats(Game.upgradeMods(g), g)
            local formed = H.settle(g)
            local cx, cy = centre(g)
            table.sort(formed, function(a, b) return (a.cx - cx) ^ 2 + (a.cy - cy) ^ 2 < (b.cx - cx) ^ 2 + (b.cy - cy) ^ 2 end)
            local target = formed[1]
            -- One fish in the ring, out of the bite: beside the target.
            local r = g.stats.jawRadius
            local ring
            for i = 2, #formed do
                local o = formed[i]
                local d = math.sqrt((o.cx - target.cx) ^ 2 + (o.cy - target.cy) ^ 2)
                if d > r + 4 and d < r * 1.5 - 4 then ring = o; break end
            end
            if not ring then return nil end
            ring.hp, ring.maxHp = 100, 100
            local dx, dy = target.cx - cx, target.cy - cy
            local d = math.sqrt(dx * dx + dy * dy)
            g:update(DT, { bomb = true, aimX = dx / d, aimY = dy / d })
            untilBack(g)
            return 100 - ring.hp, g
        end
        local base, g = bitten(0)
        t.ok(base, "a fish in the ring")
        t.near(base, g.stats.damage * Game.JAW_RING_DAMAGE, 0.01, "a bite of 1.25x its damage")
        local sharp = bitten(3)
        t.near(sharp / base, 1.3, 0.01, "three Sharper Jaws: 30% more")
    end,

    ["a full Jaw keeps its next charge growing, ready the moment one is spent"] = function(t)
        local g = moray()
        g.aliens = {}
        g.stats.jawRegen = 1.0
        g.bombCharges, g.bombCharge = g.stats.bombMax, 0
        H.run(g, 0.5, {})
        t.near(g.bombCharge, 0.5, 0.02, "at full, it still grows")
        H.run(g, 1.0, {})
        t.near(g.bombCharge, 1, 1e-9, "and waits, full")
        g:update(DT, { bomb = true, aimX = 0, aimY = -1 })
        t.eq(g.bombCharges, g.stats.bombMax, "one spent, the waiting one ready at once")
        t.ok(g.bombCharge < 0.05, "and the next starts again")
    end,

    ["Swifter Jaw: it flies and snaps back faster"] = function(t)
        local function trip(mul)
            local g = moray()
            g.aliens = {}
            g.stats.jawSpeed = Game.JAW_SPEED * mul
            g.bombCharges = 1
            g:update(DT, { bomb = true, aimX = 0, aimY = -1 })
            return untilBack(g)
        end
        local base, quick = trip(1), trip(2)
        t.near(base, Game.JAW_RANGE / Game.JAW_SPEED + Game.JAW_RETRACT, 0.03, "out and back")
        t.near(quick, base / 2, 0.03, "twice the speed: half the trip, its return too")
    end,
}
