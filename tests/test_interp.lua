-- interp.lua (W85): each frame drawn between the last two ticks. A thing is
-- drawn between where the capture saw it and where it is; a spawn or a jump
-- is drawn where it is; restore puts every value back exactly, so the
-- simulation runs the same with the drawing between ticks as without it.
local Interp = require("interp")
local Game = require("game")
local RunSave = require("runsave")
local H = love.filesystem.load("helpers.lua")()

-- A bare state with what the tracks read.
local function scene()
    return {
        player = { x = 100, y = 200, w = 20, h = 20 },
        aliens = { { cx = 50, cy = 60, x = 40, y = 50, w = 20, h = 20 } },
        bullets = { { x = 0.1, y = 0.7 } },
    }
end

-- Steps the scene as a tick would: everything moves by (dx, dy).
local function tick(s, dx, dy)
    local p = s.player
    p.x, p.y = p.x + dx, p.y + dy
    for _, a in ipairs(s.aliens) do a.cx, a.cy, a.x, a.y = a.cx + dx, a.cy + dy, a.x + dx, a.y + dy end
    for _, b in ipairs(s.bullets) do b.x, b.y = b.x + dx, b.y + dy end
end

-- Main.lua's loop as the tests drive it: n ticks of input, the capture
-- before the last; then, when blend, a frame drawn between (apply, a look
-- at every value, restore) at alpha a.
local function frames(g, inputs, blend, alphas)
    local s = Interp.new()
    local seen = 0
    for f = 1, #inputs do
        if blend then Interp.capture(s, g) end
        Game.update(g, H.DT, inputs[f])
        for i = #g.events, 1, -1 do g.events[i] = nil end
        if blend then
            Interp.apply(s, g, alphas[(f - 1) % #alphas + 1])
            seen = seen + (g.player.x or 0)          -- (something read while blended)
            Interp.restore(s)
        end
    end
    return seen
end

-- A scripted hunt: swimming in a figure, a dash now and then.
local function script(n)
    local out = {}
    for f = 1, n do
        local a = f * 0.05
        out[f] = { moveX = math.cos(a), moveY = math.sin(a * 0.7), dash = (f % 90 == 0), bomb = false }
    end
    return out
end

return {
    ["a thing is drawn between the capture and now, then put back exactly"] = function(t)
        local st, s = scene(), Interp.new()
        Interp.capture(s, st)
        tick(st, 10, -20)
        t.ok(Interp.apply(s, st, 0.25), "something moved")
        t.near(st.player.x, 102.5); t.near(st.player.y, 195)
        Interp.restore(s)
        t.eq(st.player.x, 110); t.eq(st.player.y, 180)
    end,

    ["alpha 0 is the capture, alpha 1 exactly where it is"] = function(t)
        local st, s = scene(), Interp.new()
        Interp.capture(s, st)
        tick(st, 0.2, 0.2)                            -- (0.1 + 0.2: a sum that rounds)
        local bx, by = st.bullets[1].x, st.bullets[1].y
        Interp.apply(s, st, 0)
        t.eq(st.bullets[1].x, 0.1); t.eq(st.bullets[1].y, 0.7)
        Interp.restore(s)
        Interp.apply(s, st, 1)
        t.eq(st.bullets[1].x, bx, "not the capture plus the move: the value itself")
        t.eq(st.bullets[1].y, by)
        Interp.restore(s)
        t.eq(st.bullets[1].x, bx); t.eq(st.bullets[1].y, by)
    end,

    ["a fish's box moves with its centre"] = function(t)
        local st, s = scene(), Interp.new()
        Interp.capture(s, st)
        tick(st, 8, 4)
        Interp.apply(s, st, 0.5)
        local a = st.aliens[1]
        t.near(a.cx, 54); t.near(a.cy, 62)
        t.near(a.x, 44); t.near(a.y, 52)
        Interp.restore(s)
        t.eq(a.cx, 58); t.eq(a.x, 48); t.eq(a.cy, 64); t.eq(a.y, 54)
    end,

    ["a spawn since the capture is drawn where it is"] = function(t)
        local st, s = scene(), Interp.new()
        Interp.capture(s, st)
        tick(st, 5, 5)
        local new = { x = 300, y = 300 }
        st.bullets[2] = new
        Interp.apply(s, st, 0.5)
        t.eq(new.x, 300); t.eq(new.y, 300)
        t.near(st.bullets[1].x, 0.1 + 2.5, 1e-9, "the old one still blends")
        Interp.restore(s)
        t.eq(new.x, 300)
    end,

    ["a jump of more than SNAP in a tick is drawn where it lands"] = function(t)
        local st, s = scene(), Interp.new()
        Interp.capture(s, st)
        st.player.x = st.player.x + Interp.SNAP + 1       -- a teleport
        st.aliens[1].cy = st.aliens[1].cy - Interp.SNAP - 1
        st.bullets[1].x = st.bullets[1].x + Interp.SNAP - 1   -- (fast, not a jump)
        Interp.apply(s, st, 0.5)
        t.eq(st.player.x, 100 + Interp.SNAP + 1)
        t.eq(st.aliens[1].cy, 60 - Interp.SNAP - 1)
        t.near(st.bullets[1].x, 0.1 + (Interp.SNAP - 1) / 2)
        Interp.restore(s)
    end,

    ["after a reset (a mode change) nothing blends until the next capture"] = function(t)
        local st, s = scene(), Interp.new()
        Interp.capture(s, st)
        tick(st, 10, 10)
        Interp.reset(s)
        t.eq(Interp.apply(s, st, 0.5), false)
        t.eq(st.player.x, 110)
        Interp.capture(s, st)
        tick(st, 10, 10)
        Interp.apply(s, st, 0.5)
        t.near(st.player.x, 115)
        Interp.restore(s)
    end,

    ["a boss's chain blends point by point, and snaps whole if any point jumps"] = function(t)
        local body = { n = 3, x = { 0, 10, 20 }, y = { 0, 0, 0 } }
        local st, s = { boss = { cx = 0, cy = 0, body = body } }, Interp.new()
        Interp.capture(s, st)
        for i = 1, 3 do body.x[i], body.y[i] = body.x[i] + 4, body.y[i] + 2 end
        st.boss.cx = 4
        Interp.apply(s, st, 0.5)
        t.near(body.x[1], 2); t.near(body.x[3], 22); t.near(body.y[2], 1); t.near(st.boss.cx, 2)
        Interp.restore(s)
        t.eq(body.x[1], 4); t.eq(body.x[3], 24); t.eq(body.y[2], 2); t.eq(st.boss.cx, 4)
        Interp.capture(s, st)
        body.x[1], body.x[2] = body.x[1] + 1, body.x[2] + Interp.SNAP + 5
        Interp.apply(s, st, 0.5)
        t.eq(body.x[1], 5, "the whole chain drawn where it is")
        Interp.restore(s)
    end,

    ["a field that is not a number (a polyp still budding) is left alone"] = function(t)
        local st, s = { cardfx2 = { gills = { polyps = { list = { { x = nil, y = 3 }, { x = 1, y = 1 } } } } } }, Interp.new()
        Interp.capture(s, st)
        local L = st.cardfx2.gills.polyps.list
        L[1].x = 7; L[2].x = 3
        Interp.apply(s, st, 0.5)
        t.eq(L[1].x, 7, "new since the capture")
        t.near(L[2].x, 2)
        Interp.restore(s)
    end,

    ["the run plays the same with frames drawn between its ticks"] = function(t)
        local inputs = script(900)
        local a, b = H.startAtWave(5, 7), H.startAtWave(5, 7)
        frames(a, inputs, false)
        frames(b, inputs, true, { 0.37, 0, 0.99, 0.5, 1 })
        t.eq(a.mode, b.mode); t.eq(#a.aliens, #b.aliens); t.eq(#a.bullets, #b.bullets)
        local sa, sb = RunSave.snapshot(a, "wave", "test"), RunSave.snapshot(b, "wave", "test")
        t.ok(sa, "a snapshot"); t.eq(sa, sb, "the whole run, field by field")
    end,

    ["a boss fight plays the same too, its chains blended"] = function(t)
        for _, kind in ipairs({ "jelly", "eel", "squid" }) do
            local inputs = script(700)
            local function fight()
                local g = H.startAtWave(5, 3)
                g.devGod = true                          -- (alive through the fight: something moves)
                g.aliens, g.bullets = {}, {}
                Game.startBoss(g, kind)
                return g
            end
            local a, b = fight(), fight()
            frames(a, inputs, false)
            -- (and the blending reached its chains)
            local s, moved = Interp.new(), false
            frames(b, inputs, true, { 0.4, 0.8 })
            Interp.capture(s, b)
            Game.update(b, H.DT, inputs[1]); Game.update(a, H.DT, inputs[1])
            Interp.apply(s, b, 0.5)
            moved = s.rcn > 0 or s.r > 0
            Interp.restore(s)
            t.eq(b.mode, "playing", kind)
            t.ok(moved, kind .. ": something of the boss fight blended")
            t.eq(RunSave.snapshot(a, "boss", "test"), RunSave.snapshot(b, "boss", "test"), kind)
        end
    end,

    ["a frame's capture, blend and restore make no garbage once warm"] = function(t)
        local st = scene()
        for i = 2, 200 do st.bullets[i] = { x = i, y = i } end
        local s = Interp.new()
        -- (warm: the arrays grown and LuaJIT's traces compiled, which count as garbage)
        for _ = 1, 600 do Interp.capture(s, st); tick(st, 1, 1); Interp.apply(s, st, 0.5); Interp.restore(s) end
        -- (the least of three rounds: a round may still compile a trace,
        -- garbage that is LuaJIT's, not this module's)
        local grown = math.huge
        for _ = 1, 3 do
            collectgarbage("collect"); collectgarbage("stop")
            local k0 = collectgarbage("count")
            for _ = 1, 200 do Interp.capture(s, st); tick(st, 1, 1); Interp.apply(s, st, 0.5); Interp.restore(s) end
            grown = math.min(grown, collectgarbage("count") - k0)
            collectgarbage("restart")
        end
        t.eq(grown, 0, "KB over 200 frames")
    end,

    ["the run's save never holds what was captured"] = function(t)
        local g = H.startAtWave(5, 2)
        local s = Interp.new()
        local inputs = script(60)
        for f = 1, #inputs do Interp.capture(s, g); Game.update(g, H.DT, inputs[f]) end
        local text = assert(RunSave.snapshot(g, "wave", "test"))
        Interp.apply(s, g, 0.5); Interp.restore(s)
        t.eq(RunSave.snapshot(g, "wave", "test"), text, "apply and restore leave it as it was")
    end,

    ["SMOOTH MOTION: on by default and for an older file; it round-trips"] = function(t)
        local Settings = require("settings")
        t.eq(Settings.defaults().smoothMotion, true)
        t.eq(Settings.parse("hudScale = 1\n").smoothMotion, true, "an older file")
        t.eq(Settings.parse(Settings.serialize({ hudScale = 1, smoothMotion = false })).smoothMotion, false)
        t.eq(Settings.parse(Settings.serialize({ hudScale = 1 })).smoothMotion, true)
        t.ok(require("lang").has("setting.smooth_motion.label"), "its words")
    end,
}
