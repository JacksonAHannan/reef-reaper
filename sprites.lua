-- Reef Reaper -- sprite sheets described by assets/sprites/manifest.lua.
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

    local set = setmetatable({ entities = {}, tierImages = {} }, Sprites)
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
        -- Ships carry sockets = { [anim] = { [frame] = { [socket] = {x, y} } } };
        -- mutation sprites carry sockets = { socket names }, a layer
        -- ("under"/"over" the body) and the upgrade they show.
        set.entities[name] = { image = img, w = m.frameW, h = m.frameH,
            ax = ax, ay = ay, anims = anims, pivot = m.pivot,
            sockets = m.sockets, layer = m.layer, upgrade = m.upgrade,
            nineSlice = m.nineSlice, file = DIR .. m.image,
            glyphs = m.glyphs, extraSpacing = m.extraSpacing,
            faces = m.faces, tentacles = m.tentacles,
            meta = m }                              -- (the entry: its extras, such as the Dread Squid's apertures)
        -- An animation X with an emissive companion X_glow (same frames) knows
        -- it, so drawing code can find the glow without building strings.
        for animName, a in pairs(anims) do
            if anims[animName .. "_glow"] then a.glow = animName .. "_glow" end
        end
        local glowRows = {}
        for _, r in ipairs(Sprites.haloRows(anims)) do glowRows[#glowRows + 1] = m.anims[r] end
        if #glowRows > 0 then
            set.entities[name].halo = Sprites.bakeHalo(DIR .. m.image, m.frameW, m.frameH, glowRows)
        end
    end
    local tiers = set.entities.card_tiers
    if tiers then
        local ok, sheets = pcall(function() return Sprites.tierSheets(love.image.newImageData(tiers.file)) end)
        for family, data in pairs(ok and sheets or {}) do
            local img = love.graphics.newImage(data)
            img:setFilter("nearest", "nearest")
            set.tierImages[family] = img
        end
    end
    return set
end

-- A card's tier on its frame (the owner, 2026-12-05; art/STYLE.md "Tier
-- ornaments"): card_tiers is drawn once in four reference greys, and each
-- family's copy swaps them for its frame gem's glint, lit, body and shadow
-- (STYLE.md "Card frames by family": the frames' own colours, whatever the
-- FAMILY COLOURS setting). Void and ivory stay as drawn.
Sprites.TIER_REF = { "#A3ABC6", "#66719A", "#3B4569", "#252F4A" }
Sprites.TIER_RAMPS = {
    venom = { "#E9CCFA", "#9D7FF2", "#5A3FB0", "#2C2466" },
    acid  = { "#CFF5A6", "#80E0A2", "#36A68A", "#1E6A71" },
    light = { "#FDF0A6", "#F1C66A", "#D47F42", "#94453B" },
    spore = { "#FDF0A6", "#9BFF3C", "#5FC22A", "#2E6A1E" },
    ink   = { "#A8E6FF", "#4FD8FF", "#1FA0E6", "#0F5A99" },
    blood = { "#FFC7A1", "#FF847C", "#C63F5B", "#79264F" },
    shell = { "#EDF0DF", "#D9D2BC", "#A3ABC6", "#66719A" },
}

local function rgbKey(r, g, b)
    return math.floor(r * 255 + 0.5) * 65536 + math.floor(g * 255 + 0.5) * 256 + math.floor(b * 255 + 0.5)
end

-- Each family's copy of the grey sheet src (ImageData), by family. A pixel
-- swaps once, so a ramp that reuses a reference grey (Shell's) holds.
function Sprites.tierSheets(src)
    local out = {}
    for family, ramp in pairs(Sprites.TIER_RAMPS) do
        local swap = {}
        for k, ref in ipairs(Sprites.TIER_REF) do swap[tonumber(ref:sub(2), 16)] = tonumber(ramp[k]:sub(2), 16) end
        local data = src:clone()
        data:mapPixel(function(_, _, r, g, b, a)
            local to = a > 0 and swap[rgbKey(r, g, b)]
            if not to then return r, g, b, a end
            return math.floor(to / 65536) / 255, math.floor(to / 256) % 256 / 255, to % 256 / 255, a
        end)
        out[family] = data
    end
    return out
end

-- Where the ornament goes on a card w by h: its scale, and its top-left from
-- the card's, its frame's centre (12, 3) at (w / 2, h - 9). At the art's
-- scale it lies on the card frame's own pixel grid; smaller on a narrow card
-- (a shop of seven), whose corners the full size would overrun. nil on a
-- short card (the tray's, and the cards on the body, fanned or not), where
-- the name sits on the foot.
Sprites.TIER_MIN_H, Sprites.TIER_WIDE = 120, 120
function Sprites.tierPlace(w, h)
    if h < Sprites.TIER_MIN_H then return nil end
    local s = (w >= Sprites.TIER_WIDE) and Sprites.SCALE or 2
    return s, math.floor(w / 2) - 12 * s, h - 9 - 3 * s
end

-- A card face's foot, h tall, in a font lh tall (the owner, 2026-12-05: the
-- variant's label above the ornament, so both show). Offsets from the card's
-- top: where the footnote ends, and, on a variant's card, the centre of its
-- label (lh + 8 tall), which ends clear of the ornament; the footnote ends
-- above the label.
function Sprites.cardFoot(h, lh, variant)
    if not variant then return h - 20 end
    local pill = lh + 8
    local centre = h - 19 - math.ceil(pill / 2)
    return math.floor(centre - pill / 2) - 1, centre
end

-- Where an art card's text starts: 10 under its name (which ends at below),
-- or 2 under it when the text (tall px) would not otherwise end by floor.
function Sprites.cardTextTop(below, tall, floor)
    if below + 10 + tall > floor then return below + 2 end
    return below + 10
end

-- The ornament for a card of this family (nil: the greys as drawn) and tier,
-- on the card at (x, y), w by h: over its frame, under its text.
function Sprites:drawTier(family, tier, x, y, w, h, alpha)
    local e = self.entities.card_tiers
    local quad = e and e.anims.tier.quads[tier]
    local s, dx, dy = Sprites.tierPlace(w, h)
    if not (quad and s) then return end
    love.graphics.setColor(1, 1, 1, alpha or 1)
    love.graphics.draw(family and self.tierImages[family:lower()] or e.image, quad, x + dx, y + dy, 0, s, s)
end

-- A pixel font (an ImageFont strip entity with glyphs) at scale times its
-- art size, or nil. The strip is upscaled with nearest sampling before the
-- font is made, so the font measures and wraps in screen pixels like any
-- other LOVE font.
function Sprites:font(name, scale)
    local e = self.entities[name]
    if not (e and e.glyphs) then return nil end
    scale = scale or Sprites.SCALE
    local ok, font = pcall(function()
        local src = love.image.newImageData(e.file)
        local w, h = src:getDimensions()
        local big = love.image.newImageData(w * scale, h * scale)
        big:mapPixel(function(x, y)
            return src:getPixel(math.floor(x / scale), math.floor(y / scale))
        end)
        local f = love.graphics.newImageFont(big, e.glyphs, (e.extraSpacing or 0) * scale)
        f:setFilter("nearest", "nearest")
        return f
    end)
    return ok and font or nil
end

-- The rows an entity's halo is baked for, in a fixed order: each
-- animation's glow (X_glow) and its rank-6 family patterns (X_<family>,
-- which the rig draws in the glow's place: main.lua fx.glowPattern).
function Sprites.haloRows(anims)
    local fams = require("families").ORDER
    local rows = {}
    for animName in pairs(anims) do
        if anims[animName .. "_glow"] then rows[#rows + 1] = animName .. "_glow" end
        for _, f in ipairs(fams) do
            if anims[animName .. "_" .. f:lower()] then rows[#rows + 1] = animName .. "_" .. f:lower() end
        end
    end
    table.sort(rows)
    return rows
end

-- A halo sheet for an entity's glow animations: each glow frame blurred
-- (a 5x5 box, within its own frame so neighbours never bleed) into a soft
-- light spreading two art pixels around every lit pixel. Baked once at load,
-- so a halo costs one draw that hugs its lights wherever they are.
function Sprites.bakeHalo(file, fw, fh, rows)
    local ok, src = pcall(love.image.newImageData, file)
    if not ok then return nil end
    local iw, ih = src:getDimensions()
    local out = love.image.newImageData(iw, ih)
    for _, a in ipairs(rows) do
        for f = 0, a.frames - 1 do
            local x0, y0 = f * fw, a.row * fh
            for y = y0, y0 + fh - 1 do
                for x = x0, x0 + fw - 1 do
                    local sr, sg, sb, sa = 0, 0, 0, 0
                    for dy = -2, 2 do
                        local yy = y + dy
                        if yy >= y0 and yy < y0 + fh then
                            for dx = -2, 2 do
                                local xx = x + dx
                                if xx >= x0 and xx < x0 + fw then
                                    local r, g, b, al = src:getPixel(xx, yy)
                                    sr, sg, sb, sa = sr + r * al, sg + g * al, sb + b * al, sa + al
                                end
                            end
                        end
                    end
                    if sa > 0 then
                        out:setPixel(x, y, sr / sa, sg / sa, sb / sa, math.min(1, sa / 25 * 2.2))
                    end
                end
            end
        end
    end
    local img = love.graphics.newImage(out)
    img:setFilter("nearest", "nearest")
    return img
end

-- An entity's baked halo for one glow frame, drawn like Sprites:draw (anchor
-- at cx, cy; turned by rot). Returns false when the entity has no halo.
function Sprites:drawHalo(name, animName, frame, cx, cy, flip, alpha, rot)
    local e = self.entities[name]
    if not e.halo then return false end
    local quad = e.anims[animName].quads[frame] or e.anims[animName].quads[1]
    local s = Sprites.SCALE
    local x = math.floor(cx - e.ax * s + 0.5) + e.ax * s
    local y = math.floor(cy - e.ay * s + 0.5) + e.ay * s
    local c = self.tint                       -- (setDrawColor is defined further down)
    if c then
        love.graphics.setColor(c[1], c[2], c[3], alpha or 1)
    else
        love.graphics.setColor(1, 1, 1, alpha or 1)
    end
    love.graphics.draw(e.halo, quad, x, y, rot or 0, flip and -s or s, s, e.ax, e.ay)
    return true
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

-- Screen position of the top-left corner of a frame that Sprites:draw puts
-- with its anchor at (cx, cy).
function Sprites:topLeft(name, cx, cy, flip)
    local e = self.entities[name]
    local s = Sprites.SCALE
    local ax = flip and (e.w - e.ax) or e.ax
    return math.floor(cx - ax * s + 0.5), math.floor(cy - e.ay * s + 0.5)
end

-- Colour multiplied into every draw while set ({r, g, b}), e.g. for glowing
-- afterimages; nil draws the art as is.
Sprites.tint = nil

local function setDrawColor(self, alpha)
    local c = self.tint
    if c then
        love.graphics.setColor(c[1], c[2], c[3], alpha or 1)
    else
        love.graphics.setColor(1, 1, 1, alpha or 1)
    end
end

-- Draw one frame with its top-left corner at (left, top).
function Sprites:drawTopLeft(name, animName, frame, left, top, flip, alpha)
    local e = self.entities[name]
    local a = e.anims[animName]
    local quad = a.quads[frame] or a.quads[1]
    local s = Sprites.SCALE
    setDrawColor(self, alpha)
    if flip then
        love.graphics.draw(e.image, quad, left + e.w * s, top, 0, -s, s)
    else
        love.graphics.draw(e.image, quad, left, top, 0, s, s)
    end
end

-- Draw one frame with its top-left corner at (left, top) at scale screen
-- pixels to a sheet pixel, not the game's Sprites.SCALE: for art that is
-- shown small (the achievement badges, 64 px, one pixel to a pixel at scale 1).
function Sprites:drawTopLeftAt(name, animName, frame, left, top, scale, alpha)
    local e = self.entities[name]
    local a = e.anims[animName]
    setDrawColor(self, alpha)
    love.graphics.draw(e.image, a.quads[frame] or a.quads[1], left, top, 0, scale, scale)
end

-- Draw one frame scaled by k around its anchor (for glow halos, and the
-- rigged bosses' pieces). flipX mirrors it across its anchor's column,
-- flipY across its row (before rot: a piece pointing along +x turned to
-- point left keeps its top up when flipped in y).
function Sprites:drawScaled(name, animName, frame, cx, cy, rot, k, alpha, flipX, flipY)
    local e = self.entities[name]
    local a = e.anims[animName]
    local s = Sprites.SCALE * k
    setDrawColor(self, alpha)
    love.graphics.draw(e.image, a.quads[frame] or a.quads[1], cx, cy, rot or 0,
        flipX and -s or s, flipY and -s or s, e.ax, e.ay)
end

-- Draw one frame with its anchor at (cx, cy). flip mirrors horizontally;
-- rot turns the frame clockwise (radians) around its anchor. Sets the colour
-- to white at the given alpha.
-- (The commonest draw of all, a few thousand a late frame: Sprites:topLeft
-- and Sprites:drawTopLeft written out here, one look-up of the entity, the
-- same numbers; W79.)
function Sprites:draw(name, animName, frame, cx, cy, flip, alpha, rot)
    local e = self.entities[name]
    local s = Sprites.SCALE
    local quads = e.anims[animName].quads
    local quad = quads[frame] or quads[1]
    setDrawColor(self, alpha)
    if rot and rot ~= 0 then
        -- Snap so the unrotated top-left lands on a whole pixel; quarter turns
        -- of a square frame then stay on the pixel grid.
        local x = math.floor(cx - e.ax * s + 0.5) + e.ax * s
        local y = math.floor(cy - e.ay * s + 0.5) + e.ay * s
        love.graphics.draw(e.image, quad, x, y, rot, s, s, e.ax, e.ay)
        return
    end
    local top = math.floor(cy - e.ay * s + 0.5)
    if flip then
        love.graphics.draw(e.image, quad, math.floor(cx - (e.w - e.ax) * s + 0.5) + e.w * s, top, 0, -s, s)
    else
        love.graphics.draw(e.image, quad, math.floor(cx - e.ax * s + 0.5), top, 0, s, s)
    end
end

-- A ship socket's art pixel in one frame of an animation, or nil.
function Sprites:socket(name, animName, frame, key)
    local byAnim = self.entities[name].sockets
    local frames = type(byAnim) == "table" and byAnim[animName]
    local f = type(frames) == "table" and (frames[frame] or frames[1])
    local p = f and f[key]
    if p then return p[1], p[2] end
    return nil
end

-- Where a mutation's top-left corner goes so that its pivot pixel covers
-- the host's socket pixel (sx, sy). The host is drawn at (hostLeft, hostTop),
-- hostW art pixels wide, mirrored when hostFlip. mirror draws a left-side
-- mutation on the matching right-side socket: mirrored, so its pivot column
-- becomes mutW - 1 - px. Returns left, top and whether to mirror the art.
-- Pure arithmetic, so it is tested headless.
function Sprites.attach(hostLeft, hostTop, hostW, hostFlip, sx, sy, mutW, px, py, mirror)
    local s = Sprites.SCALE
    local col = hostFlip and (hostW - 1 - sx) or sx
    local flip = (mirror and not hostFlip) or (hostFlip and not mirror) or false
    local pcol = flip and (mutW - 1 - px) or px
    return hostLeft + (col - pcol) * s, hostTop + (sy - py) * s, flip
end

-- Draw a mutation sprite on a ship frame drawn with its anchor at (cx, cy).
-- A mutation listed on a left socket (name ending "_l") is also drawn,
-- mirrored, on the matching "_r" socket.
function Sprites:drawMutation(host, hostAnim, hostFrame, cx, cy, hostFlip, mut, mutAnim, mutFrame, alpha)
    local h, m = self.entities[host], self.entities[mut]
    if not (h and m and m.pivot) then return end
    local left, top = self:topLeft(host, cx, cy, hostFlip)
    for _, key in ipairs(m.sockets or {}) do
        local pair = key:match("^(.*)_l$")
        local targets = { { key, false } }
        if pair then targets[2] = { pair .. "_r", true } end
        for _, target in ipairs(targets) do
            local sx, sy = self:socket(host, hostAnim, hostFrame, target[1])
            if sx then
                local x, y, flip = Sprites.attach(left, top, h.w, hostFlip, sx, sy,
                    m.w, m.pivot[1], m.pivot[2], target[2])
                self:drawTopLeft(mut, mutAnim, mutFrame, x, y, flip, alpha)
                -- Its glow layer (<anim>_glow), added; self.glowLevel: the
                -- music's pulse (main.lua sets it), else full.
                local glow = mutAnim .. "_glow"
                if m.anims[glow] then
                    love.graphics.setBlendMode("add")
                    self:drawTopLeft(mut, glow, mutFrame, x, y, flip, (alpha or 1) * (self.glowLevel or 1))
                    love.graphics.setBlendMode("alpha")
                end
            end
        end
    end
end

-- Draw a nine-slice frame (an entity with nineSlice margins) stretched over
-- the rectangle (x, y, w, h) in screen pixels. Corners keep their size;
-- edges and the centre stretch, which suits art whose edges are uniform
-- along their length and whose centre is flat.
-- One slice of a nine-slice along an axis (1 = near edge, 2 = middle, 3 =
-- far edge): source offset and size in art px, destination offset and size
-- in screen px. Plain returns, so drawing a frame allocates nothing.
local function sliceSpan(k, near, far, artSize, start, size, s)
    if k == 1 then
        return 0, near, start, near * s
    elseif k == 2 then
        return near, artSize - near - far, start + near * s, size - (near + far) * s
    end
    return artSize - far, far, start + size - far * s, far * s
end

-- frame (optional, 1 when nil): which frame of the animation to stretch.
function Sprites:drawNineSlice(name, animName, x, y, w, h, alpha, frame)
    local e = self.entities[name]
    local ns = e.nineSlice
    local s = Sprites.SCALE
    local L, R, T, B = ns.left, ns.right, ns.top, ns.bottom
    e.sliceQuads = e.sliceQuads or {}
    local quads = e.anims[animName].quads
    frame = (frame and quads[frame]) and frame or 1
    local key = (frame == 1) and animName or (animName .. "#" .. frame)
    local cache = e.sliceQuads[key]
    if not cache then
        local fx, fy = quads[frame]:getViewport()
        local iw, ih = e.image:getDimensions()
        cache = {}
        for j = 1, 3 do
            local sy, sh = sliceSpan(j, T, B, e.h, 0, 0, s)
            for i = 1, 3 do
                local sx, sw = sliceSpan(i, L, R, e.w, 0, 0, s)
                cache[#cache + 1] = love.graphics.newQuad(fx + sx, fy + sy, sw, sh, iw, ih)
            end
        end
        e.sliceQuads[key] = cache
    end
    setDrawColor(self, alpha)                -- honours Sprites.tint, like every draw
    local k = 0
    for j = 1, 3 do
        local _, sh, dy, dh = sliceSpan(j, T, B, e.h, y, h, s)
        for i = 1, 3 do
            k = k + 1
            local _, sw, dx, dw = sliceSpan(i, L, R, e.w, x, w, s)
            if dw > 0 and dh > 0 and sw > 0 and sh > 0 then
                love.graphics.draw(e.image, cache[k], dx, dy, 0, dw / sw, dh / sh)
            end
        end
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
