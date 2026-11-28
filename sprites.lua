-- Ocean Roguelike -- sprite sheets described by assets/sprites/manifest.lua.
-- Presentation only (uses love.graphics).
--
-- Art is authored at 1x; everything draws at SCALE with nearest filtering so
-- art pixels stay square. Sprites are placed by an anchor: the centre of the
-- manifest hitbox when there is one (so art lines up with the simulation's
-- hitbox), otherwise the centre of the pivot pixel.

local Sprites = {}
Sprites.__index = Sprites
Sprites.SCALE = 3

local DIR = "assets/sprites/"

-- Returns a sprite set, or nil and a reason when the art cannot load; the
-- caller then falls back to drawn shapes.
function Sprites.load()
    local okManifest, manifest = pcall(function()
        return love.filesystem.load(DIR .. "manifest.lua")()
    end)
    if not okManifest or type(manifest) ~= "table" then
        return nil, "manifest: " .. tostring(manifest)
    end

    local set = setmetatable({ entities = {} }, Sprites)
    for name, m in pairs(manifest) do
        local okImage, img = pcall(love.graphics.newImage, DIR .. m.image)
        if not okImage then return nil, name .. ": " .. tostring(img) end
        img:setFilter("nearest", "nearest")
        local iw, ih = img:getDimensions()

        local anims = {}
        for animName, a in pairs(m.anims or {}) do
            local quads, durations, total = {}, {}, 0
            for i = 0, a.frames - 1 do
                quads[i + 1] = love.graphics.newQuad(i * m.frameW, a.row * m.frameH,
                    m.frameW, m.frameH, iw, ih)
            end
            for i, ms in ipairs(a.durations or {}) do
                durations[i] = ms / 1000
                total = total + ms / 1000
            end
            local index = {}
            for i, n in ipairs(a.names or {}) do index[n] = i end
            anims[animName] = {
                quads = quads, durations = durations, total = total,
                loop = a.loop and true or false, index = index,
            }
        end

        local ax, ay = m.frameW / 2, m.frameH / 2
        if m.hitbox then
            ax, ay = m.hitbox.x + m.hitbox.w / 2, m.hitbox.y + m.hitbox.h / 2
        elseif m.pivot then
            ax, ay = m.pivot[1] + 0.5, m.pivot[2] + 0.5
        end
        set.entities[name] = { image = img, w = m.frameW, h = m.frameH,
            ax = ax, ay = ay, anims = anims }
    end
    return set
end

function Sprites:has(name, animName)
    local e = self.entities[name]
    return e ~= nil and (animName == nil or e.anims[animName] ~= nil)
end

-- Total seconds of an animation (0 when it has no timing).
function Sprites:duration(name, animName)
    return self.entities[name].anims[animName].total
end

-- Frame index (1-based) shown t seconds into an animation, and whether a
-- non-looping animation has finished.
function Sprites:frameAt(name, animName, t)
    local a = self.entities[name].anims[animName]
    local n = #a.quads
    if n == 1 or a.total <= 0 then return 1, not a.loop end
    if a.loop then
        t = t % a.total
    elseif t >= a.total then
        return n, true
    end
    for i = 1, n do
        t = t - a.durations[i]
        if t < 0 then return i, false end
    end
    return n, not a.loop
end

-- Frame index for a named frame (for example a HUD icon).
function Sprites:named(name, animName, frameName)
    return self.entities[name].anims[animName].index[frameName]
end

-- Draw one frame with its anchor at (cx, cy). flip mirrors horizontally;
-- rot turns the frame clockwise (radians) around its anchor. Sets the colour
-- to white at the given alpha.
function Sprites:draw(name, animName, frame, cx, cy, flip, alpha, rot)
    local e = self.entities[name]
    local a = e.anims[animName]
    local quad = a.quads[frame] or a.quads[1]
    local s = Sprites.SCALE
    love.graphics.setColor(1, 1, 1, alpha or 1)
    if rot and rot ~= 0 then
        -- Snap so the unrotated top-left lands on a whole pixel; quarter turns
        -- of a square frame then stay on the pixel grid.
        local x = math.floor(cx - e.ax * s + 0.5) + e.ax * s
        local y = math.floor(cy - e.ay * s + 0.5) + e.ay * s
        love.graphics.draw(e.image, quad, x, y, rot, s, s, e.ax, e.ay)
        return
    end
    local ax = flip and (e.w - e.ax) or e.ax
    local left = math.floor(cx - ax * s + 0.5)
    local top = math.floor(cy - e.ay * s + 0.5)
    if flip then
        love.graphics.draw(e.image, quad, left + e.w * s, top, 0, -s, s)
    else
        love.graphics.draw(e.image, quad, left, top, 0, s, s)
    end
end

-- The art draws four headings (S, SSW, SW, WSW); the other twelve of sixteen
-- are those frames turned in quarter steps (S -> W -> N -> E). Returns the
-- frame index and rotation for a velocity.
function Sprites.heading(vx, vy)
    if vx == 0 and vy == 0 then return 1, 0 end
    local phi = math.atan2(-vx, vy)                    -- 0 = south, clockwise on screen
    local idx = math.floor(phi / (math.pi / 8) + 0.5) % 16
    return idx % 4 + 1, math.floor(idx / 4) * (math.pi / 2)
end

return Sprites
