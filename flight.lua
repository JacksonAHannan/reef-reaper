-- Reef Reaper -- enemy flight: steering toward waypoints and entry paths.
-- Pure Lua 5.1 / LuaJIT: no LOVE calls.
--
-- Flyers move at a constant speed and turn at a limited rate, so any list of
-- waypoints becomes a smooth swooping arc. Positions are entity centres.

local Flight = {}

local PI, TWO_PI = math.pi, math.pi * 2

-- Turn (vx, vy) toward (tx, ty) by at most turnRate*dt radians, keep `speed`,
-- and advance the centre (e.cx, e.cy).
function Flight.steer(e, tx, ty, speed, turnRate, dt)
    local want = math.atan2(ty - e.cy, tx - e.cx)
    local cur = (e.vx == 0 and e.vy == 0) and want or math.atan2(e.vy, e.vx)
    local diff = (want - cur + PI) % TWO_PI - PI
    local maxTurn = turnRate * dt
    if diff > maxTurn then diff = maxTurn elseif diff < -maxTurn then diff = -maxTurn end
    local a = cur + diff
    e.vx, e.vy = math.cos(a) * speed, math.sin(a) * speed
    e.cx, e.cy = e.cx + e.vx * dt, e.cy + e.vy * dt
end

-- True once a waypoint is close, or close and already behind us (a turn-rate
-- limited flyer can otherwise circle a waypoint forever).
function Flight.reached(e, tx, ty, speed, turnRate)
    local dx, dy = tx - e.cx, ty - e.cy
    local d2 = dx * dx + dy * dy
    if d2 < 26 * 26 then return true end
    local radius = speed / turnRate
    return d2 < (radius * 1.3) ^ 2 and (dx * e.vx + dy * e.vy) < 0
end

-- Entry paths, written for a flight entering from the left (side = 1);
-- side = -1 mirrors them. Each returns a start point and waypoints; the
-- flight then homes onto its formation slot. The top's loops stay above
-- y = 250, well clear of the creature's waters (they used to dip to 385,
-- straight through the spit: the user, 2026-11-30, "you can usually just
-- passively kill enemies"); a flank's flight swims straight in from its
-- wall at its column's height (y, screen units).
-- The world's width (game.lua Game.WIDTH; 1280 since the 16:9 rebuild, set
-- there: requiring game.lua here would loop).
Flight.W = 1280
Flight.H = 720
local function mirror(side, x) return side == 1 and x or Flight.W - x end

Flight.ENTRY = {
    -- Sweep in from the upper side, dip, loop back up into the formation.
    sweep = function(side)
        local m = function(x) return mirror(side, x) end
        return m(-30), 120, {
            { m(190), 100 }, { m(340), 170 }, { m(260), 245 }, { m(160), 185 }, { m(240), 125 },
        }
    end,
    -- Drop in from the top, curl outward and climb to the formation.
    drop = function(side)
        local m = function(x) return mirror(side, x) end
        return m(380), -30, {
            { m(330), 150 }, { m(220), 240 }, { m(130), 180 }, { m(200), 110 },
        }
    end,
    -- A flank's flight: in from its wall at its column's height.
    flank = function(side, y)
        local m = function(x) return mirror(side, x) end
        return m(-30), y or 360, { { m(30), y or 360 } }
    end,
    -- From Below (waves.lua THEMES.rise): up from under the seabed in a
    -- column at x (the flight's middle), straight through the creature's
    -- water, then on up to the formation.
    rise = function(side, y, x)
        x = x or Flight.W / 2
        return x, Flight.H + 40, { { x, 560 }, { x, 400 } }
    end,
}
Flight.ENTRY_NAMES = { "sweep", "drop" }     -- the top's paths

return Flight
