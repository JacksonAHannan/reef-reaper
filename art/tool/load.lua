-- Loading and validation of the palette, the shared key, the source index and
-- every sprite source. Validation collects all problems instead of stopping at
-- the first one, so a single build run reports everything that is wrong.

local Load = {}

local function hexToRgb(hex)
    local h = hex:match("^#?(%x%x%x%x%x%x)$")
    if not h then return nil end
    return { tonumber(h:sub(1, 2), 16), tonumber(h:sub(3, 4), 16), tonumber(h:sub(5, 6), 16) }
end
Load.hexToRgb = hexToRgb

local function linear(c)
    c = c / 255
    if c <= 0.03928 then return c / 12.92 end
    return ((c + 0.055) / 1.055) ^ 2.4
end

function Load.luminance(rgb)
    return 0.2126 * linear(rgb[1]) + 0.7152 * linear(rgb[2]) + 0.0722 * linear(rgb[3])
end

function Load.contrast(a, b)
    local la, lb = Load.luminance(a), Load.luminance(b)
    if la < lb then la, lb = lb, la end
    return (la + 0.05) / (lb + 0.05)
end

-- Run a data file in a sandbox: sources are data, not programs.
local function loadData(path, errors)
    local chunk, err = loadfile(path)
    if not chunk then
        errors[#errors + 1] = "cannot load " .. path .. ": " .. tostring(err)
        return nil
    end
    setfenv(chunk, { string = string, table = table, math = math, ipairs = ipairs, pairs = pairs })
    local ok, value = pcall(chunk)
    if not ok then
        errors[#errors + 1] = "error running " .. path .. ": " .. tostring(value)
        return nil
    end
    if type(value) ~= "table" then
        errors[#errors + 1] = path .. " must return a table"
        return nil
    end
    return value
end
Load.loadData = loadData

function Load.palette(root, errors)
    local P = loadData(root .. "/art/palette.lua", errors)
    if not P then return nil end
    local pal = { order = {}, rgb = {}, hex = {}, byRgb = {}, ramps = P.ramps,
        edgeMin = P.edgeMinContrast or 2.3, interior = {} }
    local bg
    for _, name in ipairs(P.order or {}) do
        local hex = P.hex and P.hex[name]
        local rgb = hex and hexToRgb(hex)
        if not rgb then
            errors[#errors + 1] = "palette: color '" .. tostring(name) .. "' has no valid hex"
        elseif pal.rgb[name] then
            errors[#errors + 1] = "palette: duplicate color name '" .. name .. "'"
        else
            local k = rgb[1] * 65536 + rgb[2] * 256 + rgb[3]
            if pal.byRgb[k] then
                errors[#errors + 1] = "palette: '" .. name .. "' duplicates the value of '" .. pal.byRgb[k] .. "'"
            end
            pal.byRgb[k] = name
            pal.rgb[name] = rgb
            pal.hex[name] = hex:upper():gsub("^#?", "#")
            pal.order[#pal.order + 1] = name
        end
    end
    for name in pairs(P.hex or {}) do
        if not pal.rgb[name] then
            errors[#errors + 1] = "palette: '" .. name .. "' is in hex but not in order"
        end
    end
    bg = pal.rgb.bg
    if not bg then
        errors[#errors + 1] = "palette: missing 'bg'"
        return pal
    end
    pal.contrastVsBg = {}
    for _, name in ipairs(pal.order) do
        local cr = Load.contrast(pal.rgb[name], bg)
        pal.contrastVsBg[name] = cr
        if cr < pal.edgeMin then pal.interior[name] = true end
    end
    return pal
end

-- Merge the shared key with a source's overrides and resolve to RGB.
function Load.resolveKey(baseKey, override, pal, where, errors)
    local key = {}
    for ch, name in pairs(baseKey) do key[ch] = name end
    for ch, name in pairs(override or {}) do key[ch] = name end
    local lookup = {}
    for ch, name in pairs(key) do
        if type(ch) ~= "string" or #ch ~= 1 or ch == "." then
            errors[#errors + 1] = where .. ": key entry '" .. tostring(ch) .. "' must be one character other than '.'"
        elseif not pal.rgb[name] then
            errors[#errors + 1] = where .. ": key '" .. ch .. "' maps to '" .. tostring(name) .. "', which is not in the palette"
        else
            lookup[ch] = pal.rgb[name]
        end
    end
    return key, lookup
end

local function isInt(v) return type(v) == "number" and v == math.floor(v) end

-- Socket names shared by every player creature (see STYLE.md "Mutations").
-- Mutations attach by these names, so every ship must define all of them.
Load.SOCKETS = { "maw", "crest", "core", "spine_l", "spine_r", "gill_l", "gill_r", "fin_l", "fin_r", "tail" }
local SOCKET_SET = {}
for _, n in ipairs(Load.SOCKETS) do SOCKET_SET[n] = true end

-- Cross-checks of creature sockets and mutation sprites (meta contract).
function Load.checkMeta(ent, errors)
    local where = "src/" .. ent.name .. ".lua"
    local function fail(msg) errors[#errors + 1] = where .. ": " .. msg end
    local meta = ent.src.meta or {}
    local animByName = {}
    for _, a in ipairs(ent.anims) do animByName[a.name] = a end
    -- A body overlay (a card's mut_<id>, or a graft's graft_<creature>_<path>:
    -- grafts.lua) lists the socket names it attaches to, not a creature's.
    local overlay = ent.name:match("^mut_") or ent.name:match("^graft_")
    if meta.sockets and not overlay then
        for animName, perFrame in pairs(meta.sockets) do
            local anim = animByName[animName]
            if not anim then
                fail("meta.sockets." .. animName .. " names no animation")
            elseif type(perFrame) ~= "table" or #perFrame ~= #anim.frames then
                fail("meta.sockets." .. animName .. " must list one socket table per frame (" .. #anim.frames .. ")")
            else
                for fi, t in ipairs(perFrame) do
                    for _, n in ipairs(Load.SOCKETS) do
                        if not t[n] then fail(string.format("meta.sockets.%s frame %d lacks socket '%s'", animName, fi, n)) end
                    end
                    for n, p in pairs(t) do
                        if not SOCKET_SET[n] then
                            fail(string.format("meta.sockets.%s frame %d: unknown socket '%s'", animName, fi, tostring(n)))
                        elseif type(p) ~= "table" or not isInt(p[1]) or not isInt(p[2])
                            or p[1] < 0 or p[2] < 0 or p[1] >= ent.frameW or p[2] >= ent.frameH then
                            fail(string.format("meta.sockets.%s frame %d: socket '%s' must be {x, y} inside %dx%d",
                                animName, fi, n, ent.frameW, ent.frameH))
                        end
                    end
                end
            end
        end
    end
    if overlay then
        if ent.name:match("^mut_") and type(meta.upgrade) ~= "string" then
            fail("mutation needs meta.upgrade (the upgrade id)")
        end
        if ent.name:match("^graft_") and type(meta.graft) ~= "string" then
            fail("graft overlay needs meta.graft (\"creature:path\")")
        end
        if meta.layer ~= "under" and meta.layer ~= "over" then fail("mutation meta.layer must be \"under\" or \"over\"") end
        if type(meta.sockets) ~= "table" or #meta.sockets == 0 then
            fail("mutation meta.sockets must list the socket names it attaches to")
        else
            for _, n in ipairs(meta.sockets) do
                if not SOCKET_SET[n] then fail("mutation names unknown socket '" .. tostring(n) .. "'") end
            end
        end
        if not ent.src.pivot then fail("mutation needs a pivot (its attachment point)") end
        if not animByName.stage1 then fail("mutation needs a stage1 animation") end
        -- (Each stage may carry a glow layer, <stage>_glow, frame for frame:
        -- main.lua fx.drawRigMutations, sprites.lua drawMutation.)
        for name, a in pairs(animByName) do
            local base = name:gsub("_glow$", "")
            if base ~= "stage1" and base ~= "stage2" and base ~= "stage3" then
                fail("mutation animations are stage1, stage2, stage3 and their _glow layers (found '" .. name .. "')")
            elseif base ~= name then
                local b = animByName[base]
                if not b then
                    fail("'" .. name .. "' has no '" .. base .. "' to glow over")
                elseif #a.frames ~= #b.frames then
                    fail(string.format("'%s' must have %s's %d frames (found %d)", name, base, #b.frames, #a.frames))
                else
                    for i = 1, #b.frames do
                        local d1, d2 = b.durations and b.durations[i], a.durations and a.durations[i]
                        if d1 ~= d2 then
                            fail(string.format("'%s' frame %d must last as %s's (%s ms)", name, i, base, tostring(d1)))
                            break
                        end
                    end
                end
            end
        end
    end
end

-- Validate one source. Returns an entity record or nil.
function Load.entity(name, src, baseKey, pal, errors, warnings)
    local where = "src/" .. name .. ".lua"
    local nErr = #errors
    local function fail(msg) errors[#errors + 1] = where .. ": " .. msg end

    local fw, fh = src.frameW, src.frameH
    if not (isInt(fw) and fw > 0 and isInt(fh) and fh > 0) then
        fail("frameW and frameH must be positive integers")
        return nil
    end
    local key, lookup = Load.resolveKey(baseKey, src.key, pal, where, errors)
    if type(src.anims) ~= "table" or #src.anims == 0 then
        fail("anims must be a non-empty array")
        return nil
    end

    local seen, maxFrames = {}, 0
    for ai, anim in ipairs(src.anims) do
        local aw = where .. " anim #" .. ai .. " (" .. tostring(anim.name) .. ")"
        local function afail(msg) errors[#errors + 1] = aw .. ": " .. msg end
        if type(anim.name) ~= "string" or anim.name == "" then afail("needs a name") end
        if seen[anim.name] then afail("duplicate anim name") end
        seen[anim.name] = true
        local frames = anim.frames
        if type(frames) ~= "table" or #frames == 0 then
            afail("frames must be a non-empty array")
        else
            maxFrames = math.max(maxFrames, #frames)
            for fi, rows in ipairs(frames) do
                local fwhere = "frame " .. fi
                if type(rows) ~= "table" then
                    afail(fwhere .. " is not an array of rows")
                else
                    if #rows ~= fh then
                        afail(fwhere .. " has " .. #rows .. " rows, expected frameH=" .. fh)
                    end
                    for ri, row in ipairs(rows) do
                        if type(row) ~= "string" then
                            afail(fwhere .. " row " .. ri .. " is not a string")
                        else
                            if #row ~= fw then
                                afail(fwhere .. " row " .. ri .. " has width " .. #row .. ", expected frameW=" .. fw .. ": \"" .. row .. "\"")
                            end
                            for ci = 1, #row do
                                local ch = row:sub(ci, ci)
                                if ch ~= "." and not lookup[ch] then
                                    afail(fwhere .. " row " .. ri .. " col " .. ci .. ": char '" .. ch .. "' is not in the key")
                                end
                            end
                        end
                    end
                end
            end
            local n = #frames
            if anim.durations ~= nil then
                if type(anim.durations) ~= "table" or #anim.durations ~= n then
                    afail("durations must list one value per frame (" .. n .. ")")
                else
                    for di, d in ipairs(anim.durations) do
                        if not (isInt(d) and d > 0) then afail("duration " .. di .. " must be a positive integer (ms)") end
                    end
                end
            elseif n > 1 and not anim.headings and not anim.names then
                afail("an animation with several frames needs durations")
            end
            if anim.headings and #anim.headings ~= n then afail("headings must list one value per frame") end
            if anim.names and #anim.names ~= n then afail("names must list one value per frame") end
        end
    end

    local function inFrame(x, y) return isInt(x) and isInt(y) and x >= 0 and y >= 0 and x < fw and y < fh end
    if src.pivot and not (type(src.pivot) == "table" and inFrame(src.pivot[1], src.pivot[2])) then
        fail("pivot must be {x, y} inside the frame")
    end
    local hb = src.hitbox
    if hb and not (type(hb) == "table" and inFrame(hb.x, hb.y) and isInt(hb.w) and isInt(hb.h)
        and hb.w > 0 and hb.h > 0 and hb.x + hb.w <= fw and hb.y + hb.h <= fh) then
        fail("hitbox must be {x, y, w, h} inside the frame")
    end

    if #errors > nErr then return nil end

    -- Edge readability lint: a pixel touching transparency or the frame border
    -- must not use an interior-only (low contrast vs BG) color.
    for _, anim in ipairs(src.anims) do
        if not anim.darkEdges then
            for fi, rows in ipairs(anim.frames) do
                local bad = {}
                for y = 1, fh do
                    for x = 1, fw do
                        local ch = rows[y]:sub(x, x)
                        if ch ~= "." and pal.interior[key[ch]] then
                            local function clear(xx, yy)
                                if xx < 1 or yy < 1 or xx > fw or yy > fh then return true end
                                return rows[yy]:sub(xx, xx) == "."
                            end
                            if clear(x - 1, y) or clear(x + 1, y) or clear(x, y - 1) or clear(x, y + 1) then
                                bad[#bad + 1] = string.format("(%d,%d)%s", x - 1, y - 1, key[ch])
                            end
                        end
                    end
                end
                if #bad > 0 then
                    errors[#errors + 1] = string.format("%s anim '%s' frame %d: low-contrast color on the silhouette edge at %s (set darkEdges = \"reason\" to allow)",
                        where, anim.name, fi, table.concat(bad, " ", 1, math.min(#bad, 6)) .. (#bad > 6 and " ..." or ""))
                end
            end
        end
        -- Noise lint (warning): opaque pixels with no opaque 8-neighbour.
        for fi, rows in ipairs(anim.frames) do
            local orphans = 0
            for y = 1, fh do
                for x = 1, fw do
                    if rows[y]:sub(x, x) ~= "." then
                        local alone = true
                        for dy = -1, 1 do
                            for dx = -1, 1 do
                                if (dx ~= 0 or dy ~= 0) and y + dy >= 1 and y + dy <= fh and x + dx >= 1 and x + dx <= fw
                                    and rows[y + dy]:sub(x + dx, x + dx) ~= "." then
                                    alone = false
                                end
                            end
                        end
                        if alone then orphans = orphans + 1 end
                    end
                end
            end
            if orphans > 0 and not anim.particles then
                warnings[#warnings + 1] = string.format("%s anim '%s' frame %d: %d isolated pixel(s)", where, anim.name, fi, orphans)
            end
        end
    end

    return {
        name = name, src = src, frameW = fw, frameH = fh, key = key, lookup = lookup,
        anims = src.anims, maxFrames = maxFrames,
    }
end

return Load
