-- Review previews (art/previews, git-ignored). Not game assets: these may use
-- blending for onion skins and star alpha.
--
--   <entity>.png          8x sheet, one labeled row per animation, plus an
--                         info cell with pivot (cross) and hitbox (box)
--   <entity>__<anim>.png  8x frame strip with ms labels, onion skin row
--                         (previous frame ghosted under the current one),
--                         3x row at game scale, and a duration timeline
--   <entity>__wheel.png   all 16 directions built from the 4 heading frames
--   lineup.png            every Tier 1 frame at the real 3x scale on BG
--   lineup_tier2.png      the same for Tier 2
--   scene.png             mock 960x720 gameplay frame built from art/tool/scene.lua

local Img = require("img")

local Preview = {}

local S8 = 8

local function sum(t)
    local s = 0
    for _, v in ipairs(t) do s = s + v end
    return s
end

-- Copy the top `h` rows of a tall scratch image into a tightly sized one.
local function crop(data, w, h)
    local out = love.image.newImageData(w, h)
    out:paste(data, 0, 0, 0, 0, w, h)
    return out
end

local function nineSlice(rows, sl, w, h)
    local fw, fh = #rows[1], #rows
    local l, r, t, b = sl.left, sl.right, sl.top, sl.bottom
    local cw, ch = fw - l - r, fh - t - b
    local out = {}
    for y = 0, h - 1 do
        local sy
        if y < t then sy = y
        elseif y >= h - b then sy = fh - (h - y)
        else sy = t + (y - t) % ch end
        local line = {}
        for x = 0, w - 1 do
            local sx
            if x < l then sx = x
            elseif x >= w - r then sx = fw - (w - x)
            else sx = l + (x - l) % cw end
            line[#line + 1] = rows[sy + 1]:sub(sx + 1, sx + 1)
        end
        out[#out + 1] = table.concat(line)
    end
    return out
end
Preview.nineSlice = nineSlice

local function entitySheet(root, pal, ent)
    local fw, fh = ent.frameW * S8, ent.frameH * S8
    local labelW = 150
    local cellW = math.max(fw, 74) + 10
    local rowH = fh + 34
    local W = labelW + (ent.maxFrames + 1) * cellW + 10
    local H = 40 + #ent.anims * rowH
    local data = Img.new(W, H, pal.rgb.panel)
    local src = ent.src
    local head = string.format("%s  %dX%d", ent.name, ent.frameW, ent.frameH)
    if src.pivot then head = head .. string.format("  PIVOT %d,%d", src.pivot[1], src.pivot[2]) end
    if src.hitbox then
        local hb = src.hitbox
        head = head .. string.format("  HITBOX %d,%d %dX%d", hb.x, hb.y, hb.w, hb.h)
    end
    Img.text(data, 10, 10, head, pal.rgb.ivory, 2)
    for ai, anim in ipairs(ent.anims) do
        local y = 40 + (ai - 1) * rowH
        Img.text(data, 10, y + 4, anim.name, pal.rgb.mint, 2)
        local tag = anim.loop and "LOOP" or (anim.headings and "HEADINGS" or (anim.names and "SET" or "ONCE"))
        Img.text(data, 10, y + 18, tag, pal.rgb.steel, 2)
        if anim.durations then
            Img.text(data, 10, y + 32, sum(anim.durations) .. "MS", pal.rgb.steel, 2)
        end
        for fi, rows in ipairs(anim.frames) do
            local x = labelW + (fi - 1) * cellW
            Img.rect(data, x - 1, y - 1, fw + 2, fh + 2, pal.rgb.rule)
            Img.rect(data, x, y, fw, fh, pal.rgb.bg)
            Img.blit(data, rows, ent.lookup, x, y, { scale = S8 })
            local lab = "#" .. fi
            if anim.durations then lab = lab .. " " .. anim.durations[fi] end
            if anim.headings then lab = lab .. " " .. anim.headings[fi] end
            if anim.names then lab = anim.names[fi]:sub(1, math.floor(cellW / 8)) end
            Img.text(data, x, y + fh + 6, lab, pal.rgb.haze, 2)
        end
        if ai == 1 and (src.pivot or src.hitbox) then
            local x = labelW + ent.maxFrames * cellW
            Img.rect(data, x - 1, y - 1, fw + 2, fh + 2, pal.rgb.rule)
            Img.rect(data, x, y, fw, fh, pal.rgb.bg)
            Img.blit(data, anim.frames[1], ent.lookup, x, y, { scale = S8 })
            if src.hitbox then
                local hb = src.hitbox
                Img.frameBox(data, x + hb.x * S8, y + hb.y * S8, hb.w * S8, hb.h * S8, pal.rgb.amber_light)
            end
            if src.pivot then
                local px, py = x + src.pivot[1] * S8 + S8 / 2, y + src.pivot[2] * S8 + S8 / 2
                Img.rect(data, px - 6, py, 13, 1, pal.rgb.violet_light)
                Img.rect(data, px, py - 6, 1, 13, pal.rgb.violet_light)
            end
            Img.text(data, x, y + fh + 6, "INFO", pal.rgb.haze, 2)
        end
    end
    Img.writePNG(data, root .. "/art/previews/" .. ent.name .. ".png")
end

local function animStrip(root, pal, ent, anim)
    local n = #anim.frames
    local fw, fh = ent.frameW * S8, ent.frameH * S8
    local cellW = math.max(fw, 90) + 12
    local W = math.max(20 + n * cellW, 360)
    local g3w, g3h = ent.frameW * 3, ent.frameH * 3
    local H = 34 + (fh + 26) * 2 + g3h + 30 + 50
    local data = Img.new(W, H, pal.rgb.panel)
    local title = ent.name .. " / " .. anim.name
    if anim.durations then title = title .. "  " .. sum(anim.durations) .. "MS" .. (anim.loop and " LOOP" or "") end
    Img.text(data, 10, 10, title, pal.rgb.ivory, 2)
    local y1 = 34
    local y2 = y1 + fh + 26
    for fi, rows in ipairs(anim.frames) do
        local x = 10 + (fi - 1) * cellW
        Img.rect(data, x, y1, fw, fh, pal.rgb.bg)
        Img.blit(data, rows, ent.lookup, x, y1, { scale = S8 })
        local lab = "#" .. fi
        if anim.durations then lab = lab .. " " .. anim.durations[fi] .. "MS" end
        if anim.headings then lab = lab .. " " .. anim.headings[fi] end
        Img.text(data, x, y1 + fh + 6, lab, pal.rgb.haze, 2)
        -- onion skin: previous frame (wrapping for loops) ghosted in violet
        Img.rect(data, x, y2, fw, fh, pal.rgb.bg)
        local prev = fi - 1
        if prev < 1 and anim.loop then prev = n end
        if prev >= 1 and prev ~= fi then
            Img.blit(data, anim.frames[prev], ent.lookup, x, y2, { scale = S8, tint = pal.rgb.violet, ghost = 0.45 })
        end
        Img.blit(data, rows, ent.lookup, x, y2, { scale = S8, ghost = 0.8 })
    end
    Img.text(data, 10, y2 + fh + 6, "ONION: PREVIOUS FRAME IN VIOLET", pal.rgb.steel, 2)
    local y3 = y2 + fh + 26
    for fi, rows in ipairs(anim.frames) do
        local x = 10 + (fi - 1) * (g3w + 8)
        Img.rect(data, x, y3, g3w, g3h, pal.rgb.bg)
        Img.blit(data, rows, ent.lookup, x, y3, { scale = 3 })
    end
    local y4 = y3 + g3h + 10
    Img.text(data, 10, y4, "3X GAME SCALE", pal.rgb.steel, 2)
    if anim.durations then
        local y5 = y4 + 20
        local total = sum(anim.durations)
        local bw = W - 20
        local x = 10
        for fi, d in ipairs(anim.durations) do
            local w = math.max(2, math.floor(d / total * bw + 0.5))
            Img.rect(data, x, y5, w - 1, 16, (fi % 2 == 1) and pal.rgb.steel or pal.rgb.slate)
            Img.text(data, x + 2, y5 + 5, tostring(fi), pal.rgb.ivory, 1)
            x = x + w
        end
    end
    Img.writePNG(data, root .. "/art/previews/" .. ent.name .. "__" .. anim.name .. ".png")
end

local function headingWheel(root, pal, ent, anim)
    local s = 4
    local size = math.max(ent.frameW, ent.frameH) * s
    local R = size * 2.2
    local W = math.floor(2 * R + size + 40)
    local data = Img.new(W, W + 30, pal.rgb.bg)
    Img.text(data, 10, 10, ent.name .. " / " .. anim.name .. ": 16 DIRECTIONS FROM 4 FRAMES", pal.rgb.haze, 2)
    local cx, cy = W / 2, W / 2 + 30
    for d = 0, 15 do
        local frame = anim.frames[d % 4 + 1]
        local rows = Img.rotateGrid(frame, math.floor(d / 4))
        local th = d * math.pi / 8
        local vx, vy = -math.sin(th), math.cos(th)
        local x = math.floor(cx + vx * R - #rows[1] * s / 2)
        local y = math.floor(cy + vy * R - #rows * s / 2)
        Img.blit(data, rows, ent.lookup, x, y, { scale = s })
    end
    Img.text(data, math.floor(cx - 12), math.floor(cy - 3), "S=DOWN", pal.rgb.steel, 1)
    Img.writePNG(data, root .. "/art/previews/" .. ent.name .. "__wheel.png")
end

-- Lineup: every frame of every entity of one tier at 3x, flowing left to right.
local function lineup(root, pal, entities, tier, file)
    local W, s = 960, 3
    local data = Img.new(W, 6000, pal.rgb.bg)
    Img.text(data, 12, 10, "LINEUP TIER " .. tier .. " AT 3X ON BG #101629", pal.rgb.haze, 2)
    local x, y, lineH = 12, 34, 0
    local group
    local any = false
    for _, ent in ipairs(entities) do
        if ent.tier == tier and ent.lineup then
            any = true
            if ent.group ~= group then
                group = ent.group
                x, y, lineH = 12, y + lineH + 14, 0
                Img.text(data, 12, y, "-- " .. group .. " --", pal.rgb.mint, 2)
                y = y + 16
            end
            local cells = {}
            local assembled = require("assemble").frames(ent)
            if assembled then
                for _, f in ipairs(assembled) do cells[#cells + 1] = require("assemble").flatten(f.cels) end
            else
                for _, anim in ipairs(ent.anims) do
                    for _, rows in ipairs(anim.frames) do cells[#cells + 1] = rows end
                end
            end
            local nine = ent.src.meta and ent.src.meta.nineSlice
            if nine then
                for _, anim in ipairs(ent.anims) do
                    cells[#cells + 1] = nineSlice(anim.frames[1], nine, 40, 54)
                end
            end
            -- block width: label line then frames with 4px gaps
            local bw = 0
            for _, rows in ipairs(cells) do bw = bw + #rows[1] * s + 4 end
            local bh = 0
            for _, rows in ipairs(cells) do bh = math.max(bh, #rows * s) end
            local labelW = Img.textWidth(ent.name, 1)
            bw = math.max(bw, labelW)
            if x + bw > W - 12 and x > 12 then
                x, y, lineH = 12, y + lineH + 10, 0
            end
            Img.text(data, x, y, ent.name, pal.rgb.steel, 1)
            local fx = x
            local rowY = y + 8
            for _, rows in ipairs(cells) do
                if fx + #rows[1] * s > W - 4 then
                    fx = 12
                    rowY = rowY + bh + 6
                    lineH = lineH + bh + 6
                end
                Img.blit(data, rows, ent.lookup, fx, rowY, { scale = s })
                fx = fx + #rows[1] * s + 4
            end
            lineH = math.max(lineH, rowY - y + bh)
            x = math.max(fx, x + labelW) + 18
        end
    end
    if not any then return end
    Img.writePNG(crop(data, W, math.min(6000, y + lineH + 16)), root .. "/art/previews/" .. file)
end

-- Starfield copied from main.lua's buildStars (same LCG and seed) so the
-- scene shows sprites over the real background treatment.
local function stars(data, pal)
    local seed = 20260910
    local function rnd()
        seed = (seed * 1664525 + 1013904223) % 2147483648
        return seed / 2147483648
    end
    for _ = 1, 110 do
        local x = math.floor(rnd() * 960)
        local y = math.floor(rnd() * 720)
        local sz = (rnd() < 0.82) and 1 or 2
        local a = 0.16 + rnd() * 0.42
        rnd(); rnd()
        Img.rect(data, x, y, sz, sz, pal.rgb.ivory, a)
    end
end

local function scene(root, pal, entities)
    local okScene, layout = pcall(require, "scene")
    if not okScene or type(layout) ~= "table" then return end
    local byName = {}
    for _, e in ipairs(entities) do byName[e.name] = e end
    local data = Img.new(960, 720, pal.rgb.bg)
    stars(data, pal)
    for _, item in ipairs(layout.items) do
        if item.rect then
            local c = pal.rgb[item.color]
            Img.rect(data, item.rect[1] * 3, item.rect[2] * 3, item.rect[3] * 3, item.rect[4] * 3, c)
        else
            local ent = byName[item[1]]
            local anim
            if ent then
                for _, a in ipairs(ent.anims) do if a.name == item[2] then anim = a end end
            end
            if anim then
                local rows = anim.frames[item[3] or 1]
                if item.nine then rows = nineSlice(rows, ent.src.meta.nineSlice, item.nine[1], item.nine[2]) end
                if item.flip then rows = Img.flipGrid(rows) end
                if item.rot then rows = Img.rotateGrid(rows, item.rot) end
                local px, py
                if item.topleft then
                    px, py = item[4], item[5]
                else
                    local piv = ent.src.pivot or { math.floor(#rows[1] / 2), math.floor(#rows / 2) }
                    if item.rot or item.flip or item.nine then piv = { math.floor(#rows[1] / 2), math.floor(#rows / 2) } end
                    px, py = item[4] - piv[1], item[5] - piv[2]
                end
                Img.blit(data, rows, ent.lookup, px * 3, py * 3, { scale = 3 })
            else
                print("scene: missing " .. tostring(item[1]) .. "/" .. tostring(item[2]))
            end
        end
    end
    Img.writePNG(data, root .. "/art/previews/scene.png")
end

-- Named frame sets (icons): wrapped grid at 8x on PANEL (where icons sit),
-- plus a 3x row on BG, so the whole set can be judged side by side.
local function iconSet(root, pal, ent, anim)
    local cols, s = 7, S8
    local fw, fh = ent.frameW * s, ent.frameH * s
    local cellW, cellH = fw + 16, fh + 26
    local n = #anim.frames
    local rows = math.ceil(n / cols)
    local W = 20 + cols * cellW
    local H = 34 + rows * cellH + ent.frameH * 3 + 30
    local data = Img.new(W, H, pal.rgb.void)
    Img.text(data, 10, 10, ent.name .. " / " .. anim.name .. "  ON PANEL AT 8X, BG AT 3X", pal.rgb.haze, 2)
    for i, frame in ipairs(anim.frames) do
        local cx = 10 + ((i - 1) % cols) * cellW
        local cy = 34 + math.floor((i - 1) / cols) * cellH
        Img.rect(data, cx, cy, fw, fh, pal.rgb.panel)
        Img.blit(data, frame, ent.lookup, cx, cy, { scale = s })
        Img.text(data, cx, cy + fh + 6, anim.names[i], pal.rgb.haze, 2)
    end
    local y3 = 34 + rows * cellH
    Img.rect(data, 0, y3, W, ent.frameH * 3 + 30, pal.rgb.bg)
    for i, frame in ipairs(anim.frames) do
        Img.blit(data, frame, ent.lookup, 10 + (i - 1) * (ent.frameW * 3 + 8), y3 + 12, { scale = 3 })
    end
    Img.writePNG(data, root .. "/art/previews/" .. ent.name .. "__" .. anim.name .. ".png")
end

-- ImageFont strips: split glyphs on the separator columns (the colour of the
-- top-left pixel, as newImageFont does) and set sample text at 3x on BG.
local function fontSample(root, pal, ent)
    local rows = ent.anims[1].frames[1]
    local sepCh = rows[1]:sub(1, 1)
    local glyphs, order = {}, ent.src.meta.glyphs
    local x, gi = 2, 1
    local w = #rows[1]
    while x <= w and gi <= #order do
        local x2 = x
        while x2 <= w and rows[1]:sub(x2, x2) ~= sepCh do x2 = x2 + 1 end
        local g = {}
        for r = 1, #rows do g[r] = rows[r]:sub(x, x2 - 1) end
        glyphs[order:sub(gi, gi)] = g
        gi, x = gi + 1, x2 + 1
    end
    local lines = { "ORBIT DEFENDER", "WAVE 12   SCORE 004250", "HOLD THE LINE! +3 SCRAP (X2)",
        "ABCDEFGHIJKLMNOPQRSTUVWXYZ", "0123456789 .,:;!?'\"-+/()%#*<>=_" }
    local s, spacing = 3, (ent.src.meta.extraSpacing or 1)
    local data = Img.new(960, 34 + #lines * 30, pal.rgb.bg)
    Img.text(data, 10, 8, "FONT_PIXEL AT 3X (IMAGEFONT STRIP, " .. (gi - 1) .. " GLYPHS)", pal.rgb.haze, 2)
    for li, text in ipairs(lines) do
        local cx = 10
        for i = 1, #text do
            local g = glyphs[text:sub(i, i)]
            if g then
                Img.blit(data, g, ent.lookup, cx, 34 + (li - 1) * 30, { scale = s })
                cx = cx + (#g[1] + spacing) * s
            end
        end
    end
    Img.writePNG(data, root .. "/art/previews/" .. ent.name .. "__sample.png")
end

-- Multi-part entities: every assembled frame at the real 3x scale on BG,
-- labelled with its animation, four per row.
local function assembledSheet(root, pal, ent)
    local A = require("assemble")
    local frames = A.frames(ent)
    if not frames then return end
    local s, cols = 3, 4
    local cw, ch = ent.frameW * s + 12, ent.frameH * s + 22
    local rows = math.ceil(#frames / cols)
    local data = Img.new(cols * cw + 12, 30 + rows * ch, pal.rgb.bg)
    Img.text(data, 10, 8, ent.name .. " ASSEMBLED AT 3X (OWNING PART PLAYS, OTHERS AT REST)", pal.rgb.haze, 2)
    for i, f in ipairs(frames) do
        local x = 10 + ((i - 1) % cols) * cw
        local y = 30 + math.floor((i - 1) / cols) * ch
        Img.blit(data, A.flatten(f.cels), ent.lookup, x, y, { scale = s })
        Img.text(data, x, y + ent.frameH * s + 4, f.anim .. " " .. f.index, pal.rgb.steel, 2)
    end
    Img.writePNG(data, root .. "/art/previews/" .. ent.name .. "__assembled.png")
end

-- Mutation preview: the creature with mutations attached at its sockets, as
-- the engine will draw them (under-layer, body, over-layer; "_l" sprites
-- mirrored onto "_r"). Real 3x scale on BG.
local function composeMutations(ship, anim, fi, muts, byName)
    local cw, ch, ox, oy = ship.frameW + 16, ship.frameH + 16, 8, 10
    local grid = {}
    for y = 1, ch do grid[y] = {} for x = 1, cw do grid[y][x] = "." end end
    local function stamp(rows, x0, y0)
        for y, r in ipairs(rows) do
            for x = 1, #r do
                local c = r:sub(x, x)
                local gx, gy = x0 + x, y0 + y
                if c ~= "." and gx >= 1 and gy >= 1 and gx <= cw and gy <= ch then grid[gy][gx] = c end
            end
        end
    end
    local sockets = ship.src.meta.sockets[anim.name][fi]
    local function drawLayer(layer)
        for _, m in ipairs(muts) do
            local ent = byName["mut_" .. m.id]
            if ent and ent.src.meta.layer == layer then
                local a
                for _, an in ipairs(ent.anims) do if an.name == m.stage then a = an end end
                a = a or ent.anims[1]
                local rows = a.frames[1]
                local s = ent.src.meta.sockets[1]
                local piv = ent.src.pivot
                local p = sockets[s]
                stamp(rows, ox + p[1] - piv[1], oy + p[2] - piv[2])
                if s:match("_l$") then
                    local q = sockets[s:gsub("_l$", "_r")]
                    stamp(Img.flipGrid(rows), ox + q[1] - (#rows[1] - 1 - piv[1]), oy + q[2] - piv[2])
                end
            end
        end
    end
    drawLayer("under")
    stamp(anim.frames[fi], ox, oy)
    drawLayer("over")
    local out = {}
    for y = 1, ch do out[y] = table.concat(grid[y]) end
    return out
end

local function mutationPreview(root, pal, entities)
    local byName = {}
    for _, e in ipairs(entities) do byName[e.name] = e end
    local ship = byName.interceptor
    if not (ship and ship.src.meta and ship.src.meta.sockets) then return end
    local idle
    for _, a in ipairs(ship.anims) do if a.name == "idle" then idle = a end end
    local ids = {}
    for _, e in ipairs(entities) do
        if e.name:match("^mut_") then ids[#ids + 1] = e.name:sub(5) end
    end
    local cells = {}
    for _, id in ipairs(ids) do
        cells[#cells + 1] = { label = id, muts = { { id = id, stage = "stage1" } } }
    end
    for _, id in ipairs(ids) do
        local ent = byName["mut_" .. id]
        local has = {}
        for _, a in ipairs(ent.anims) do has[a.name] = true end
        for _, st in ipairs({ "stage2", "stage3" }) do
            if has[st] then cells[#cells + 1] = { label = id .. " " .. st:gsub("stage", "S"), muts = { { id = id, stage = st } } } end
        end
    end
    local all1, allMax = {}, {}
    for _, id in ipairs(ids) do
        all1[#all1 + 1] = { id = id, stage = "stage1" }
        local ent = byName["mut_" .. id]
        local top = "stage1"
        for _, a in ipairs(ent.anims) do if a.name > top then top = a.name end end
        allMax[#allMax + 1] = { id = id, stage = top }
    end
    cells[#cells + 1] = { label = "ALL STAGE 1", muts = all1 }
    cells[#cells + 1] = { label = "ALL, MAX STAGE", muts = allMax }
    cells[#cells + 1] = { label = "NO MUTATIONS", muts = {} }
    local s, cols = 3, 6
    local cw, ch = (ship.frameW + 16) * s + 10, (ship.frameH + 16) * s + 18
    local rows = math.ceil(#cells / cols)
    local data = Img.new(cols * cw + 10, 30 + rows * ch, pal.rgb.bg)
    Img.text(data, 10, 8, "MUTATIONS ON THE INTERCEPTOR AT 3X ON BG (UNDER, BODY, OVER; _L MIRRORED TO _R)", pal.rgb.haze, 2)
    for i, c in ipairs(cells) do
        local x = 10 + ((i - 1) % cols) * cw
        local y = 30 + math.floor((i - 1) / cols) * ch
        Img.blit(data, composeMutations(ship, idle, 1, c.muts, byName), ship.lookup, x, y, { scale = s })
        Img.text(data, x, y + (ship.frameH + 16) * s + 2, c.label, pal.rgb.steel, 2)
    end
    Img.writePNG(data, root .. "/art/previews/mutations.png")
end
Preview.composeMutations = composeMutations

-- Full-screen art (backdrops): every frame at 1x, side by side. The 8x
-- sheets and strips would be tens of megapixels for a 320x240 frame.
local function bigSheet(root, pal, ent)
    local gap = 4
    for _, anim in ipairs(ent.anims) do
        local n = #anim.frames
        local data = Img.new(n * (ent.frameW + gap) + gap, ent.frameH + 2 * gap, pal.rgb.panel)
        for fi, rows in ipairs(anim.frames) do
            Img.blit(data, rows, ent.lookup, gap + (fi - 1) * (ent.frameW + gap), gap)
        end
        Img.writePNG(data, root .. "/art/previews/" .. ent.name .. "__" .. anim.name .. ".png")
    end
end

function Preview.all(root, pal, entities)
    mutationPreview(root, pal, entities)
    for _, ent in ipairs(entities) do
        if ent.frameW * ent.frameH > 128 * 128 then
            bigSheet(root, pal, ent)
            goto continue
        end
        if ent.src.meta and ent.src.meta.layers then assembledSheet(root, pal, ent) end
        if ent.src.meta and ent.src.meta.glyphs then fontSample(root, pal, ent) end
        entitySheet(root, pal, ent)
        for _, anim in ipairs(ent.anims) do
            if anim.names then iconSet(root, pal, ent, anim) end
            if #anim.frames > 1 and not anim.names then animStrip(root, pal, ent, anim) end
            if anim.headings and #anim.frames == 4 then headingWheel(root, pal, ent, anim) end
        end
        ::continue::
    end
    lineup(root, pal, entities, 1, "lineup.png")
    lineup(root, pal, entities, 2, "lineup_tier2.png")
    scene(root, pal, entities)
end

return Preview
