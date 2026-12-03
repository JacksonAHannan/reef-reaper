-- Reef Reaper -- the water behind everything (presentation only).
--
-- The water is drawn on the 320x240 art grid and scaled 3x, so it shares the
-- sprites' pixel size. Each depth has banded water in palette colours with
-- slowly rippling edges, light rays in the shallows, and marine snow that
-- drifts down and, in the abyss, glows. Waves 1-4 are the Shallows, 5-8
-- Twilight, 9+ the Abyss; the water blends between depths over a few seconds.
-- The lowest band (the player's zone) stays dark at every depth.
--
-- It is redrawn into its art-resolution canvas at HZ of game time: its
-- fastest motion (snow, at most 8 art px/s) changes a pixel no more often
-- than that, so it looks the same and costs a third at 60 fps. The canvas has
-- MARGIN art px of water beyond each edge, so parallax can shift it without
-- showing an edge.

local Util = require("util")
local hex, lcg = Util.hex, Util.lcg

local Background = {}
Background.__index = Background
Background.MARGIN = 8
Background.HZ = 20

-- Bands run top to bottom: { colour, lower edge in art px }; the last band
-- fills everything below.
local DEPTHS = {
    { bands = { { hex("#1E6A71"), 40 }, { hex("#183A55"), 100 }, { hex("#101629") } },
      rays = 0.08, snow = 0.30, glow = 0 },        -- Shallows
    { bands = { { hex("#183A55"), 30 }, { hex("#2C2466"), 92 }, { hex("#101629") } },
      rays = 0.035, snow = 0.55, glow = 0.35 },    -- Twilight
    { bands = { { hex("#101629"), 70 }, { hex("#0E1324"), 150 }, { hex("#060910") } },
      rays = 0, snow = 0.75, glow = 1 },           -- Abyss
}
local RAY = hex("#CFF5A6")
local SNOW = hex("#66719A")
local GLOW = { hex("#80E0A2"), hex("#9D7FF2") }

local function buildFlakes(w, h)
    local rnd = lcg(20261128)
    local list = {}
    for i = 1, 110 do
        list[i] = {
            x = rnd() * w, y = rnd() * h,
            speed = 2 + rnd() * 6, sway = 0.5 + rnd() * 2, phase = rnd() * 6.2831853,
            a = 0.4 + rnd() * 0.6, glow = rnd() < 0.3, hue = (rnd() < 0.6) and 1 or 2,
        }
    end
    return list
end

-- A background for an art grid of w x h pixels drawn at scale.
function Background.new(w, h, scale)
    local self = setmetatable({ w = w, h = h, scale = scale, age = math.huge, depth = 1,
        flakes = buildFlakes(w, h) }, Background)
    local M = Background.MARGIN
    self.canvas = love.graphics.newCanvas(w + 2 * M, h + 2 * M)
    self.canvas:setFilter("nearest", "nearest")
    return self
end

-- Per frame: game time for the redraw throttle, and the snow's drift (dtFx
-- runs slow during the rescue window).
function Background:update(dt, dtFx)
    self.age = self.age + dt
    local t = love.timer.getTime()
    local w, h = self.w, self.h
    for _, f in ipairs(self.flakes) do
        f.y = f.y + f.speed * dtFx
        f.x = f.x + math.sin(t * 0.5 + f.phase) * f.sway * dtFx
        if f.y >= h then f.y = f.y - h end
        if f.x < 0 then f.x = f.x + w elseif f.x >= w then f.x = f.x - w end
    end
end

-- Glide the water toward a depth (1-3) over a few seconds.
function Background:glide(dt, depth)
    self.depth = self.depth + math.max(-dt * 0.35, math.min(dt * 0.35, depth - self.depth))
end

-- Be at a depth at once (a new run), redrawn on the next frame.
function Background:snap(depth)
    self.depth = depth
    self.age = math.huge
end

local function drawDepth(self, d, alpha, t)
    local D = DEPTHS[d]
    local bands = D.bands
    local last = bands[#bands][1]
    local M, w, h = Background.MARGIN, self.w, self.h
    love.graphics.setColor(last[1], last[2], last[3], alpha)
    love.graphics.rectangle("fill", -M, -M, w + 2 * M, h + 2 * M)
    for i = #bands - 1, 1, -1 do
        local c, edge = bands[i][1], bands[i][2]
        love.graphics.setColor(c[1], c[2], c[3], alpha)
        for x = -M, w + M - 1, 2 do                -- 2-px columns keep the ripple chunky
            local y = edge + math.floor(1.6 * math.sin(x * 0.045 + t * 0.5 + i * 1.7) + 0.5)
            love.graphics.rectangle("fill", x, -M, 2, y + M)
        end
    end
    if D.rays > 0 then
        for r = 1, 3 do
            local x0 = 50 + r * 85 + 14 * math.sin(t * 0.13 + r * 2.1)
            local rw = 10 + 5 * r
            love.graphics.setColor(RAY[1], RAY[2], RAY[3], D.rays * alpha * (0.75 + 0.25 * math.sin(t * 0.4 + r)))
            love.graphics.polygon("fill", x0, 0, x0 + rw, 0, x0 + rw - 60, 150, x0 - 60 - rw * 0.5, 150)
        end
    end
    for _, f in ipairs(self.flakes) do
        local x, y = math.floor(f.x), math.floor(f.y)
        if f.glow then
            if D.glow > 0 then
                local c = GLOW[f.hue]
                local twinkle = 0.45 + 0.55 * math.max(0, math.sin(t * 1.3 + f.phase * 3))
                love.graphics.setColor(c[1], c[2], c[3], D.glow * twinkle * f.a * alpha)
                love.graphics.rectangle("fill", x, y, 1, 1)
            end
        else
            love.graphics.setColor(SNOW[1], SNOW[2], SNOW[3], D.snow * f.a * alpha)
            love.graphics.rectangle("fill", x, y, 1, 1)
        end
    end
end

-- Redraw the water into its canvas, at most HZ times a second of game time.
-- Call before the view transform is applied.
function Background:render()
    if self.age < 1 / Background.HZ then return end
    self.age = 0
    local previous = love.graphics.getCanvas()   -- restore it, not just the screen
    love.graphics.setCanvas(self.canvas)
    love.graphics.clear(0, 0, 0, 1)
    local t = love.timer.getTime()
    local lo = math.floor(self.depth)
    local frac = self.depth - lo
    love.graphics.push()
    love.graphics.translate(Background.MARGIN, Background.MARGIN)
    drawDepth(self, lo, 1, t)
    if frac > 0.001 and DEPTHS[lo + 1] then drawDepth(self, lo + 1, frac, t) end
    love.graphics.pop()
    love.graphics.setCanvas(previous)
end

-- Draw the water, shifted by a parallax offset (screen px) within its margin.
function Background:draw(parX, parY)
    local m = Background.MARGIN * self.scale
    local px = math.max(-m, math.min(m, parX * 0.035))
    local py = math.max(-m, math.min(m, parY * 0.035))
    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(self.canvas, math.floor(px - m + 0.5), math.floor(py - m + 0.5), 0, self.scale, self.scale)
end

return Background
