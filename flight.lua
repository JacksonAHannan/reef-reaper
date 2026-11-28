-- Ocean Roguelike -- enemy flight: steering toward waypoints and entry paths.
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
-- flight then homes onto its formation slot. All loops stay above y = 390,
-- clear of the player's zone.
local W = 960
local function mirror(side, x) return side == 1 and x or W - x end

Flight.ENTRY = {
    -- Sweep in from the upper side, dip, loop back up into the formation.
    sweep = function(side)
        local m = function(x) return mirror(side, x) end
        return m(-30), 150, {
            { m(220), 220 }, { m(380), 330 }, { m(300), 385 }, { m(170), 330 }, { m(250), 230 },
        }
    end,
    -- Drop in from the top, curl outward and climb to the formation.
    drop = function(side)
        local m = function(x) return mirror(side, x) end
        return m(380), -30, {
            { m(330), 210 }, { m(200), 340 }, { m(110), 260 }, { m(190), 160 },
        }
    end,
}
Flight.ENTRY_NAMES = { "sweep", "drop" }

return Flight
