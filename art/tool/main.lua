-- Orbit Defender art build tool (headless LOVE 11.5).
--
--   lovec.exe art\tool [root] [--check] [--no-previews]
--   lovec.exe art\tool --from-pxo=<entity> [--flatten]
--
-- Reads art/palette.lua, art/src/_key.lua, art/src/index.lua and one source
-- per entity; validates everything; then writes assets/sprites/<entity>.png,
-- assets/sprites/manifest.lua, the palette files and the review previews.
-- Any validation error prints every problem and exits with code 1 before a
-- single file is written. Exit code 2 means the tool itself crashed.

local Img = require("img")
local Load = require("load")
local Manifest = require("manifest")
local Preview = require("preview")

local function parseArgs(arg)
    local opts = { previews = true }
    for _, a in ipairs(arg or {}) do
        if a == "--no-previews" then opts.previews = false
        elseif a == "--check" then opts.check = true
        elseif a == "--pxo" then opts.pxo = true
        elseif a == "--pxo-force" then opts.pxo, opts.pxoForce = true, true
        elseif a:match("^%-%-pxo%-only=") then
            -- regenerate (overwrite) only these entities' .pxo files
            opts.pxo, opts.pxoOnly = true, {}
            for n in a:match("=(.+)$"):gmatch("[^,]+") do opts.pxoOnly[n] = true end
        elseif a:match("^%-%-from%-pxo=") then opts.fromPxo = a:match("=(.+)$")
        elseif a == "--flatten" then opts.flatten = true      -- with --from-pxo: one block per tag
        elseif a:sub(1, 2) ~= "--" then opts.root = a
        else error("unknown option " .. a) end
    end
    return opts
end

local function normalize(path)
    path = path:gsub("\\", "/"):gsub("/+$", "")
    -- collapse "x/.." segments so messages show clean paths
    local parts = {}
    for seg in path:gmatch("[^/]+") do
        if seg == ".." and #parts > 0 and parts[#parts] ~= ".." then parts[#parts] = nil
        elseif seg ~= "." then parts[#parts + 1] = seg end
    end
    return table.concat(parts, "/")
end

local function ensureDir(path)
    local win = path:gsub("/", "\\")
    os.execute('if not exist "' .. win .. '" mkdir "' .. win .. '"')
end

local function writeText(path, text)
    local f = assert(io.open(path, "wb"), "cannot write " .. path)
    f:write(text)
    f:close()
end

local function writePalette(root, pal)
    local dir = root .. "/art/palette"
    ensureDir(dir)
    local gpl = { "GIMP Palette", "Name: Orbit Defender", "Columns: 8", "#" }
    local hex = {}
    for _, name in ipairs(pal.order) do
        local c = pal.rgb[name]
        gpl[#gpl + 1] = string.format("%3d %3d %3d\t%s", c[1], c[2], c[3], name)
        hex[#hex + 1] = pal.hex[name]:sub(2):lower()
    end
    writeText(dir .. "/orbit-defender.gpl", table.concat(gpl, "\n") .. "\n")
    writeText(dir .. "/orbit-defender.hex", table.concat(hex, "\n") .. "\n")

    -- 1x strip (one pixel per color, palette order) for tools that import PNG.
    local strip = Img.new(#pal.order, 1)
    for i, name in ipairs(pal.order) do Img.rect(strip, i - 1, 0, 1, 1, pal.rgb[name]) end
    Img.writePNG(strip, dir .. "/orbit-defender-1x.png")

    -- Labeled swatch: one row per ramp, contrast vs BG under each chip.
    local chip, gap, labelH, left = 56, 6, 30, 70
    local maxLen = 0
    for _, r in ipairs(pal.ramps) do maxLen = math.max(maxLen, #r.colors) end
    local W = left + maxLen * (chip + gap) + 10
    local H = 40 + #pal.ramps * (chip + labelH + 12)
    local sw = Img.new(W, H, pal.rgb.panel)
    Img.text(sw, 10, 10, #pal.order .. " COLORS. NUMBER = CONTRAST VS BG, * = INTERIOR ONLY (< " .. pal.edgeMin .. ")", pal.rgb.haze, 1)
    for ri, ramp in ipairs(pal.ramps) do
        local y = 40 + (ri - 1) * (chip + labelH + 12)
        Img.text(sw, 10, y + chip / 2 - 5, ramp.name, pal.rgb.haze, 2)
        for ci, name in ipairs(ramp.colors) do
            local x = left + (ci - 1) * (chip + gap)
            Img.rect(sw, x - 1, y - 1, chip + 2, chip + 2, pal.rgb.rule)
            Img.rect(sw, x, y, chip, chip, pal.rgb[name])
            -- a BG square inside each chip shows the color against the play-field
            Img.rect(sw, x + chip - 18, y + chip - 18, 14, 14, pal.rgb.bg)
            Img.rect(sw, x + chip - 14, y + chip - 14, 6, 6, pal.rgb[name])
            Img.text(sw, x, y + chip + 4, name:gsub("_", " "), pal.rgb.ivory, 1)
            local mark = pal.interior[name] and "*" or ""
            Img.text(sw, x, y + chip + 12, pal.hex[name], pal.rgb.steel, 1)
            Img.text(sw, x, y + chip + 20, string.format("%.1f%s", pal.contrastVsBg[name], mark), pal.rgb.steel, 1)
        end
    end
    Img.writePNG(sw, dir .. "/orbit-defender-swatch.png")
end

-- Build one sheet; return ImageData and the number of off-palette problems
-- found when the written PNG is decoded again.
local function buildSheet(ent, pal, path)
    local W, H = ent.frameW * ent.maxFrames, ent.frameH * #ent.anims
    local sheet = Img.new(W, H)
    for ai, anim in ipairs(ent.anims) do
        for fi, rows in ipairs(anim.frames) do
            Img.blit(sheet, rows, ent.lookup, (fi - 1) * ent.frameW, (ai - 1) * ent.frameH)
        end
    end
    local back = Img.writePNG(sheet, path)
    local bad = 0
    local bw, bh = back:getDimensions()
    if bw ~= W or bh ~= H then return sheet, 1 end
    for y = 0, H - 1 do
        for x = 0, W - 1 do
            local r, g, b, a = back:getPixel(x, y)
            local ai = math.floor(a * 255 + 0.5)
            if ai ~= 0 then
                local k = math.floor(r * 255 + 0.5) * 65536 + math.floor(g * 255 + 0.5) * 256 + math.floor(b * 255 + 0.5)
                if ai ~= 255 or not pal.byRgb[k] then bad = bad + 1 end
            end
        end
    end
    return sheet, bad
end

local RESERVED = { image = true, frameW = true, frameH = true, pivot = true, hitbox = true, anims = true }
local ANIM_FIELDS = { "durations", "loop", "headings", "names" }

local function manifestEntry(ent)
    local src = ent.src
    local data = { image = ent.name .. ".png", frameW = ent.frameW, frameH = ent.frameH,
        pivot = src.pivot, hitbox = src.hitbox, anims = {} }
    for ai, anim in ipairs(ent.anims) do
        local a = { row = ai - 1, frames = #anim.frames }
        for _, f in ipairs(ANIM_FIELDS) do
            if anim[f] ~= nil then a[f] = anim[f] end
        end
        for k, v in pairs(anim.meta or {}) do a[k] = v end
        data.anims[anim.name] = a
    end
    for k, v in pairs(src.meta or {}) do data[k] = v end
    return data
end

local function run(arg)
    local opts = parseArgs(arg)
    local root = normalize(opts.root or (love.filesystem.getSourceBaseDirectory() .. "/.."))
    local errors, warnings = {}, {}

    local pal = Load.palette(root, errors)
    local baseKey = Load.loadData(root .. "/art/src/_key.lua", errors)

    -- Return trip: art/pxo/<name>.pxo -> art/pxo/<name>.from-pxo.lua (a source
    -- draft to merge into art/src by hand; sources are never overwritten).
    if opts.fromPxo then
        if #errors > 0 then
            for _, e in ipairs(errors) do print("ERROR: " .. e) end
            return 1
        end
        -- Frames the sheet has retired stay in the master and out of the import.
        local skip
        local srcPath = root .. "/art/src/" .. opts.fromPxo .. ".lua"
        local f = io.open(srcPath, "rb")
        if f then
            f:close()
            local src = Load.loadData(srcPath, errors)
            skip = src and src.masterRetired
        end
        local okRead, result = pcall(require("pxoread").toSource,
            root .. "/art/pxo/" .. opts.fromPxo .. ".pxo", pal, baseKey, { flatten = opts.flatten, skip = skip })
        if not okRead then
            print("ERROR: " .. tostring(result))
            return 1
        end
        local out = root .. "/art/pxo/" .. opts.fromPxo .. ".from-pxo.lua"
        writeText(out, result)
        print("wrote " .. out)
        return 0
    end
    local index = Load.loadData(root .. "/art/src/index.lua", errors)
    local entities = {}
    if pal and baseKey and index and #errors == 0 then
        Load.resolveKey(baseKey, nil, pal, "src/_key.lua", errors)
        local seen = {}
        for _, entry in ipairs(index) do
            local name = entry.name
            if type(name) ~= "string" or not name:match("^[%l%d_]+$") then
                errors[#errors + 1] = "index: bad entity name " .. tostring(name)
            elseif seen[name] then
                errors[#errors + 1] = "index: duplicate entity " .. name
            else
                seen[name] = true
                local src = Load.loadData(root .. "/art/src/" .. name .. ".lua", errors)
                if src then
                    for k in pairs(src.meta or {}) do
                        if RESERVED[k] then errors[#errors + 1] = "src/" .. name .. ".lua: meta may not set '" .. k .. "'" end
                    end
                    local ent = Load.entity(name, src, baseKey, pal, errors, warnings)
                    if ent then Load.checkMeta(ent, errors) end
                    if ent then
                        ent.tier, ent.group, ent.lineup = entry.tier or 1, entry.group or "misc", entry.lineup ~= false
                        entities[#entities + 1] = ent
                    end
                end
            end
        end
    end

    -- Render the manifest up front so --check also proves it loads as Lua.
    local entries = {}
    for _, ent in ipairs(entities) do
        entries[#entries + 1] = { name = ent.name, data = manifestEntry(ent) }
    end
    local manifestText = Manifest.render(entries,
        "-- Orbit Defender sprite manifest. GENERATED by art/tool from art/src: do not edit.\n" ..
        "-- Sheets: one row per animation (row is 0-based), fixed frame size, 1x art pixels.\n" ..
        "-- Durations are per frame in milliseconds. Headings: frame i points in that\n" ..
        "-- direction; rotate by 90-degree steps (clockwise, screen space) for the other\n" ..
        "-- 12 of 16 directions: S -> W -> N -> E. Pivot and hitbox are in frame pixels.")
    local manifestOk, manifestErr = Manifest.validate(manifestText)
    if not manifestOk then
        errors[#errors + 1] = "generated manifest.lua does not load: " .. tostring(manifestErr)
    end

    for _, w in ipairs(warnings) do print("warning: " .. w) end
    if #errors > 0 then
        for _, e in ipairs(errors) do print("ERROR: " .. e) end
        print(string.format("BUILD FAILED: %d error(s), %d warning(s). Nothing was written.", #errors, #warnings))
        return 1
    end
    if opts.check then
        print(string.format("check passed: %d entities, %d warning(s)", #entities, #warnings))
        return 0
    end

    ensureDir(root .. "/assets/sprites")
    writePalette(root, pal)

    local sheets, offPalette = {}, 0
    for _, ent in ipairs(entities) do
        local sheet, bad = buildSheet(ent, pal, root .. "/assets/sprites/" .. ent.name .. ".png")
        if bad > 0 then
            print("ERROR: " .. ent.name .. ".png read back with " .. bad .. " off-palette or partial-alpha pixel(s)")
            offPalette = offPalette + bad
        end
        sheets[ent.name] = sheet
    end
    writeText(root .. "/assets/sprites/manifest.lua", manifestText)
    if offPalette > 0 then
        print("BUILD FAILED: written sheets contain off-palette pixels")
        return 1
    end

    if opts.previews then
        ensureDir(root .. "/art/previews")
        Preview.all(root, pal, entities)
    end

    -- Pixelorama projects: only written on request, and an existing .pxo is
    -- never overwritten without --pxo-force (it may hold the user's edits).
    if opts.pxo then
        local Pxo = require("pxo")
        ensureDir(root .. "/art/pxo")
        local wrote, kept = 0, 0
        if opts.pxoOnly then
            local known = {}
            for _, ent in ipairs(entities) do known[ent.name] = true end
            for n in pairs(opts.pxoOnly) do
                if not known[n] then
                    print("ERROR: --pxo-only names unknown entity '" .. n .. "'")
                    return 1
                end
            end
        end
        for _, ent in ipairs(entities) do
            local path = root .. "/art/pxo/" .. ent.name .. ".pxo"
            local existing = io.open(path, "rb")
            if existing then existing:close() end
            local selected = not opts.pxoOnly or opts.pxoOnly[ent.name]
            if not selected or (existing and not opts.pxoForce and not opts.pxoOnly) then
                kept = kept + 1
            else
                writeText(path, Pxo.fromEntity(ent, pal))
                wrote = wrote + 1
            end
        end
        print(string.format("pxo: wrote %d, kept %d existing (use --pxo-force to overwrite)", wrote, kept))
    end
    print(string.format("build ok: %d entities, %d sheets, %d warning(s)%s", #entities, #entities, #warnings,
        opts.previews and ", previews in art/previews" or ""))
    return 0
end

function love.load(arg)
    local ok, code = xpcall(function() return run(arg) end, debug.traceback)
    if not ok then
        print("BUILD CRASHED: " .. tostring(code))
        love.event.quit(2)
        return
    end
    love.event.quit(code or 0)
end
