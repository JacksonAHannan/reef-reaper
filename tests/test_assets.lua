-- The game loads assets/sprites/manifest.lua as Lua and draws these sprites.
-- If any check here fails, main.lua falls back to plain shapes or errors.

local function repoRoot()
    local src = love.filesystem.getSource():gsub("[/\\]+$", "")
    return src:match("^(.*)[/\\][^/\\]+$") or "."
end

local function loadManifest()
    local chunk, err = loadfile(repoRoot() .. "/assets/sprites/manifest.lua")
    if not chunk then error(err, 0) end
    return chunk()
end

-- Every sprite animation main.lua draws.
local REQUIRED = {
    interceptor      = { "idle", "flame", "bank_left", "dash_left" },
    drone            = { "idle", "flight" },
    diver            = { "idle", "windup", "flight" },
    plated           = { "idle_intact", "idle_cracked", "idle_broken" },
    sniper           = { "idle", "charge", "recoil" },
    mothership       = { "fly" },
    warp_in          = { "warp" },
    sniper_bolt      = { "fly" },
    sniper_telegraph = { "pulse" },
    scrap            = { "spin" },
    scrap_sparkle    = { "sparkle" },
    shot_basic       = { "fly" },
    enemy_pellet     = { "fly" },
    muzzle_flash     = { "flash" },
    hit_spark        = { "spark" },
    explosion_small  = { "burst" },
    explosion_medium = { "burst" },
    hurt_burst       = { "burst" },
    deflector        = { "pulse", "break" },
    hud_icons        = { "icons" },
    -- Phase 3: glob looks, draft cards, upgrade icons.
    shot_heavy       = { "fly" },
    shot_pierce      = { "fly" },
    shot_spread      = { "fly" },
    card_frames      = { "common", "rare", "epic", "trophy", "evolution" },
    icons_upgrades   = { "icons" },
    icons_items      = { "icons" },
    -- The UI kit (art/STYLE.md, "UI standard").
    ui_panel         = { "panel" },
    ui_button        = { "normal", "focus", "disabled" },
    ui_focus         = { "point" },
    ui_bar           = { "frame", "fill_meat", "fill_jaw" },
    ui_pips          = { "empty", "filled", "next" },
    logo             = { "drip" },
    font_pixel       = { "strip" },
    font_pixel_small = { "strip" },
    font_pixel_large = { "strip" },
}

-- The characters a pixel font can draw (a missing glyph silently draws
-- nothing).
local function glyphSet(m, name)
    local set = {}
    for ch in m[name].glyphs:gmatch(".") do set[ch] = true end
    return set
end

local function missing(set, text)
    local out = {}
    for ch in text:gmatch(".") do
        if ch ~= "\n" and not set[ch] then out[#out + 1] = ch end
    end
    return table.concat(out)
end

return {
    ["the game's own scripts compile"] = function(t)
        -- Compiling (not running) catches syntax errors and Lua's limit of 200
        -- locals per chunk, which a headless run of the simulation never sees.
        for _, file in ipairs({ "main.lua", "conf.lua", "game.lua", "sprites.lua", "controls.lua",
            "settings.lua", "swim.lua", "sound.lua", "util.lua", "background.lua", "effects.lua" }) do
            local chunk, err = loadfile(repoRoot() .. "/" .. file)
            t.ok(chunk, file .. ": " .. tostring(err))
        end
    end,

    ["the manifest loads as Lua"] = function(t)
        local m = loadManifest()
        t.ok(type(m) == "table", "manifest must return a table")
    end,

    ["every sprite the game draws is present"] = function(t)
        local m = loadManifest()
        for name, anims in pairs(REQUIRED) do
            t.ok(m[name], "missing entity " .. name)
            for _, anim in ipairs(anims) do
                local a = m[name].anims[anim]
                t.ok(a, name .. " is missing animation " .. anim)
                t.ok(a.frames >= 1, name .. "." .. anim .. " has no frames")
                if a.durations then
                    t.eq(#a.durations, a.frames, name .. "." .. anim .. " durations")
                end
            end
        end
    end,

    ["every draftable upgrade has an icon and a mutation to grow"] = function(t)
        local Upgrades = require("upgrades")
        local m = loadManifest()
        local icons = {}
        for _, n in ipairs(m.icons_upgrades.anims.icons.names) do icons[n] = true end
        -- The art each card draws: its own, or the one it borrows until then.
        for _, id in ipairs(Upgrades.ORDER) do
            local icon, art = Upgrades.icon(id), Upgrades.art(id)
            t.ok(icons[icon], "icons_upgrades has no '" .. icon .. "' (for " .. id .. ")")
            local mut = m["mut_" .. art]
            t.ok(mut, "missing mutation sprite mut_" .. art .. " (for " .. id .. ")")
            t.ok(mut and mut.anims.stage1, "mut_" .. art .. " has no stage1")
            t.ok(mut and mut.pivot and mut.sockets and #mut.sockets > 0, "mut_" .. art .. " needs a pivot and sockets")
        end
        t.ok(m.card_frames.nineSlice, "card_frames needs nine-slice margins")
        t.ok(m.interceptor.sockets and m.interceptor.sockets.idle, "the Spitfin needs sockets")
    end,

    ["the pixel fonts cover every name and text the game shows"] = function(t)
        -- Names and labels are upper-cased into the caps fonts; card text,
        -- blurbs and footnotes use the mixed-case small font.
        local m = loadManifest()
        local caps, large, small = glyphSet(m, "font_pixel"), glyphSet(m, "font_pixel_large"), glyphSet(m, "font_pixel_small")
        local Upgrades, Items, Creatures = require("upgrades"), require("items"), require("creatures")
        local names, texts = {}, {}
        for id, def in pairs(Upgrades.DEFS) do
            names[#names + 1] = def.name
            for _, line in ipairs(def.text) do texts[#texts + 1] = line end
            for _, alt in pairs(def.alt or {}) do
                for _, line in ipairs(alt) do texts[#texts + 1] = line end
            end
            if def.evolution then
                names[#names + 1] = def.evolution.name
                texts[#texts + 1] = def.evolution.text
            end
        end
        for _, def in pairs(Items.DEFS) do
            names[#names + 1] = def.name
            texts[#texts + 1] = def.text
        end
        for _, def in pairs(Creatures.DEFS) do
            names[#names + 1] = def.name
            texts[#texts + 1] = def.blurb
        end
        for _, n in ipairs(names) do
            t.eq(missing(caps, n:upper()), "", "font_pixel lacks glyphs for " .. n)
            t.eq(missing(large, n:upper()), "", "font_pixel_large lacks glyphs for " .. n)
            t.eq(missing(small, n:upper()), "", "font_pixel_small lacks glyphs for " .. n)
        end
        for _, line in ipairs(texts) do
            t.eq(missing(small, line), "", "font_pixel_small lacks glyphs for: " .. line)
        end
    end,

    ["the HUD icons it names exist"] = function(t)
        local names = {}
        for _, n in ipairs(loadManifest().hud_icons.anims.icons.names) do names[n] = true end
        for _, n in ipairs({ "dash_ready", "deflector_charge", "scrap", "combo" }) do
            t.ok(names[n], "hud_icons has no '" .. n .. "'")
        end
    end,

    ["every sound effect the game plays has a recipe and a built WAV"] = function(t)
        local root = repoRoot()
        local recipes = assert(loadfile(root .. "/audio/sfx.lua"))()
        -- Mirrors SFX_NAMES in main.lua, plus the looped mothership rumble.
        for _, name in ipairs({ "shoot", "enemyshoot", "kill", "hit", "shieldbreak", "dash",
            "bomb", "bombready", "rescue", "wave", "gameover",
            "dive", "warp", "snipercharge", "snipershot", "pickup", "shieldup", "levelup", "pounce", "feast",
            "mothership" }) do
            t.ok(recipes[name], "audio/sfx.lua has no recipe for " .. name)
            local f = io.open(root .. "/assets/sfx/" .. name .. ".wav", "rb")
            t.ok(f, "missing assets/sfx/" .. name .. ".wav (run: lovec.exe audio\\tool sfx)")
            if f then
                local head = f:read(12); f:close()
                t.ok(head and head:sub(1, 4) == "RIFF" and head:sub(9, 12) == "WAVE", name .. ".wav is not a WAV file")
            end
        end
    end,

    ["every recipe source file exists"] = function(t)
        local root = repoRoot()
        for name, r in pairs(assert(loadfile(root .. "/audio/sfx.lua"))()) do
            for _, layer in ipairs(r.layers) do
                if layer.synth then
                    local k = layer.synth.kind
                    t.ok(k == "bell" or k == "growl", name .. ": unknown synth kind " .. tostring(k))
                else
                    local f = io.open(root .. "/audio/src/" .. layer.src, "rb")
                    t.ok(f, name .. ": missing audio/src/" .. layer.src)
                    if f then f:close() end
                end
            end
        end
    end,

    ["the music loops exist (the title's and the fight theme)"] = function(t)
        for _, name in ipairs({ "shallows", "frenzy" }) do
            local f = io.open(repoRoot() .. "/assets/music/" .. name .. ".wav", "rb")
            t.ok(f, "missing assets/music/" .. name .. ".wav")
            if f then f:close() end
        end
    end,

    -- The fight theme is rendered from its song file (audio/tool chip):
    -- a seamless stereo loop of exactly its bars at its tempo.
    ["the fight theme is a whole number of bars, stereo, 44.1 kHz"] = function(t)
        local f = io.open(repoRoot() .. "/assets/music/frenzy.wav", "rb")
        t.ok(f, "missing frenzy.wav")
        if not f then return end
        local head = f:read(44)
        f:close()
        local function u(i, n)
            local v = 0
            for k = n, 1, -1 do v = v * 256 + head:byte(i + k - 1) end
            return v
        end
        t.eq(u(23, 2), 2, "stereo")
        t.eq(u(25, 4), 44100, "44.1 kHz")
        t.eq(u(35, 2), 16, "16-bit")
        local frames = u(41, 4) / 4
        local song = assert(loadfile(repoRoot() .. "/audio/music/frenzy.chip.lua"))()
        local expect = #song.bars * 16 * 60 / song.bpm / 4 * 44100
        t.near(frames, expect, 1, "frames = bars at the tempo")
    end,

    ["every sheet image exists"] = function(t)
        local root = repoRoot()
        for name, e in pairs(loadManifest()) do
            local f = io.open(root .. "/assets/sprites/" .. e.image, "rb")
            t.ok(f, name .. ": missing " .. tostring(e.image))
            if f then f:close() end
        end
    end,
}
