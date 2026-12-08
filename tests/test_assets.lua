-- The game loads assets/sprites/manifest.lua as Lua and draws these sprites.
-- If any check here fails, main.lua falls back to plain shapes or errors.
local Source = love.filesystem.load("source.lua")()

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
    tell_volley      = { "pulse" },               -- (the beat's tells, art job 45)
    tell_column      = { "wall" },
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
    -- The creature's readability sprites (art job 38; fx_world.lua).
    creature_core    = { "core" },
    chitin_pips      = { "full", "empty", "crack", "empty_low" },
    creature_bars    = { "frame", "health", "chitin", "chitin_spare" },
    -- Phase 3: glob looks, draft cards, upgrade icons.
    shot_heavy       = { "fly" },
    shot_pierce      = { "fly" },
    shot_spread      = { "fly" },
    card_frames      = { "common", "rare", "epic", "trophy", "evolution" },
    icons_items      = { "icons" },
    -- The UI kit (art/STYLE.md, "UI standard").
    ui_panel         = { "panel" },
    ui_button        = { "normal", "focus", "disabled" },
    ui_focus         = { "point" },
    ui_bar           = { "frame", "fill_meat", "fill_jaw", "fill_health", "fill_chitin" },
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
        local files = { "conf.lua", "game.lua", "sprites.lua", "controls.lua",
            "settings.lua", "swim.lua", "sound.lua", "util.lua", "background.lua", "effects.lua" }
        for _, file in ipairs(Source.files()) do files[#files + 1] = file end   -- (main.lua and its screens)
        for _, file in ipairs(files) do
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

    -- The clouds are heaped from lobes (main.lua fx.drawClouds): ring lobes
    -- are turned in quarter turns about a centre pixel, each body has its
    -- lights frame for frame, and the ring's two lobes share one loop so the
    -- staggered rim light runs round the cloud.
    ["the cloud lobes fit the heaping code"] = function(t)
        local m = loadManifest()
        local lights = { cloud_venom = { "_glow", "_dim" }, cloud_ink = { "_glow" } }
        for name, suffixes in pairs(lights) do
            local e = m[name]
            t.ok(e, "missing entity " .. name)
            if e then
                t.ok(e.frameW == e.frameH and e.frameW % 2 == 1, name .. " frames must be odd squares")
                t.ok(e.pivot and e.pivot[1] == (e.frameW - 1) / 2 and e.pivot[2] == (e.frameH - 1) / 2,
                    name .. " pivot must be the centre pixel")
                for _, lobe in ipairs({ "edge", "diag", "core" }) do
                    local body = e.anims[lobe]
                    t.ok(body and body.loop, name .. "." .. lobe .. " must loop")
                    for _, s in ipairs(suffixes) do
                        local light = e.anims[lobe .. s]
                        t.ok(light, name .. " is missing " .. lobe .. s)
                        if body and light then
                            t.eq(light.frames, body.frames, name .. "." .. lobe .. s .. " frames")
                            t.eq(table.concat(light.durations, ","), table.concat(body.durations, ","),
                                name .. "." .. lobe .. s .. " durations")
                        end
                    end
                end
                local sum = function(a) local s = 0 for _, d in ipairs(a.durations) do s = s + d end return s end
                if e.anims.edge and e.anims.diag then
                    t.eq(sum(e.anims.edge), sum(e.anims.diag), name .. " edge and diag loops")
                end
            end
        end
    end,

    -- The pools are drawn at their own size, never stretched (main.lua
    -- fx.drawBlood), so each sprite must match its pool's radius to within an
    -- art pixel, and every light the code adds must have its body's frames.
    ["the pool sprites fit their pools"] = function(t)
        local m = loadManifest()
        local Traits, Arsenal = require("traits"), require("arsenal")
        local radius = { pool_blood = Traits.BLOOD_RADIUS, pool_acid = Traits.ACID_POOL_RADIUS }
        local function same(e, body, light, name)
            local b, l = e.anims[body], e.anims[light]
            t.ok(b and l, name .. " needs " .. body .. " and " .. light)
            if b and l then
                t.eq(l.frames, b.frames, name .. "." .. light .. " frames")
                t.eq(table.concat(l.durations or {}, ","), table.concat(b.durations or {}, ","), name .. "." .. light .. " durations")
            end
        end
        for name, r in pairs(radius) do
            local e = m[name]
            t.ok(e, "missing entity " .. name)
            if e then
                t.ok(e.frameW == e.frameH and e.pivot and e.pivot[1] == (e.frameW - 1) / 2, name .. " is centred")
                t.ok(math.abs(e.frameW * 3 - 2 * r) <= 3, name .. " is " .. e.frameW * 3 .. " px across for a radius of " .. r)
                t.ok(e.anims.pool and e.anims.pool.loop, name .. ".pool must loop")
                same(e, "pool", "pool_glow", name)
            end
        end
        local bits = m.pool_bits
        t.ok(bits, "missing entity pool_bits")
        if bits then
            for _, anim in ipairs({ "mote", "bubble", "steam", "splinter", "chip", "speck" }) do
                t.ok(bits.anims[anim], "pool_bits is missing " .. anim)
            end
            for _, anim in ipairs({ "bubble", "splinter", "speck" }) do same(bits, anim, anim .. "_glow", "pool_bits") end
        end
    end,

    ["every card has its icon, and a card that grows on the body has its sprite"] = function(t)
        local Pool = require("pool")
        local m = loadManifest()
        local icons = {}
        for _, n in ipairs(m.icons_items.anims.icons.names) do icons[n] = true end
        -- One sheet names every card (the hand-drawn redo, 2026-11-29).
        for _, id in ipairs(Pool.ORDER) do
            local d = Pool.def(id)                         -- (a card may borrow an old card's: cards.lua art)
            local key = (d and d.art) or id
            t.ok(icons[key], "icons_items has no '" .. key .. "' (" .. id .. ")")
            -- The sprite a card grows on the creature (main.lua fx.BODY_CARDS).
            local mut = m["mut_" .. id]
            if mut then
                t.ok(mut.anims.stage1, "mut_" .. id .. " has no stage1")
                t.ok(mut.pivot and mut.sockets and #mut.sockets > 0, "mut_" .. id .. " needs a pivot and sockets")
            end
        end
        t.ok(m.card_frames.nineSlice, "card_frames needs nine-slice margins")
        t.ok(m.interceptor.sockets and m.interceptor.sockets.idle, "the Spitfin needs sockets")
    end,

    -- Meat draws the chunks named for the fish that dropped it, else the old
    -- meat art (the user's playtest notes, 2026-11-29: "Some enemies are
    -- still using the old meat asset").
    ["every fish type has its own meat chunks"] = function(t)
        local m = loadManifest()
        local chunks = m.meat_chunks and m.meat_chunks.anims or {}
        local Game = require("game")
        for kind in pairs(Game.ENEMY_TYPES) do
            -- (A fish whose art is still to be drawn drops the old meat.)
            t.ok(chunks[kind] or Game.ART_STANDIN[kind], "meat_chunks has no '" .. kind .. "'")
        end
    end,

    -- The new fish's stand-in art (game.lua Game.ART_STANDIN) is only for
    -- fish not yet drawn: once one's art lands, its entry must go.
    ["a stand-in is only for a fish whose art is not drawn yet"] = function(t)
        local m = loadManifest()
        local Game = require("game")
        for kind, stand in pairs(Game.ART_STANDIN) do
            t.ok(Game.ENEMY_TYPES[kind], kind .. " is a fish")
            t.ok(not m[kind], kind .. " has its art now: drop its stand-in")
            t.ok(m[stand], kind .. "'s stand-in '" .. stand .. "' has art")
        end
    end,

    ["the pixel fonts cover every name and text the game shows"] = function(t)
        -- Names and labels are upper-cased into the caps fonts; card text,
        -- blurbs and footnotes use the mixed-case small font.
        local m = loadManifest()
        local caps, large, small = glyphSet(m, "font_pixel"), glyphSet(m, "font_pixel_large"), glyphSet(m, "font_pixel_small")
        local Cards, Creatures = require("cards"), require("creatures")
        local names, texts = {}, {}
        local Pool = require("pool")
        for id in pairs(Cards.DEFS) do
            names[#names + 1] = Pool.name(id)
            for k = 1, 3 do
                texts[#texts + 1] = Pool.text(id, nil, k)
                for _, c in ipairs(Creatures.ORDER) do texts[#texts + 1] = Pool.text(id, c, k) end
            end
        end
        for _, id in ipairs(Creatures.ORDER) do
            names[#names + 1] = Creatures.name(id)
            texts[#texts + 1] = Creatures.blurb(id)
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
            "mothership", "bossdeath",
            -- the first batch (2026-12-01) and the jellyfish's looped crackle
            "tell_beam", "tell_pulse", "tell_mine", "tell_hook", "tell_ambush", "tell_brood",
            "jelly_charge", "overcharge", "zap", "parry", "closedodge", "crackle",
            -- the eel's and the squid's (the second batch)
            "eel_creak", "eel_coil", "eel_gulp", "squid_tick", "squid_whine", "squid_suck",
            -- the third batch
            "heartbeat", "entry_whoosh", "enemy_dive", "acid_sizzle", "ink_whoosh", "spore_puff",
            -- the new fish's and the themed hazards' (2026-12-05)
            "tell_ray", "ray_line", "tell_chain", "chain_live", "tell_coil", "coil_ring", "coil_break",
            "latch_on", "latch_off", "shell_glance", "shell_reflect", "shell_crack", "mend",
            "tell_vent", "vent_erupt", "convoy_horn" }) do
            t.ok(recipes[name], "audio/sfx.lua has no recipe for " .. name)
            local f = io.open(root .. "/assets/sfx/" .. name .. ".wav", "rb")
            t.ok(f, "missing assets/sfx/" .. name .. ".wav (run: lovec.exe audio\\tool sfx)")
            if f then
                local head = f:read(12); f:close()
                t.ok(head and head:sub(1, 4) == "RIFF" and head:sub(9, 12) == "WAVE", name .. ".wav is not a WAV file")
            end
        end
    end,

    -- (A name the sound module does not load plays nothing, silently.)
    ["every effect the game asks for by name is one the sound module loads"] = function(t)
        local root = repoRoot()
        local function read(path)
            local f = assert(io.open(root .. "/" .. path, "rb"))
            local text = f:read("*a"); f:close()
            return text
        end
        local sound = read("sound.lua")
        local names = sound:match("local SFX_NAMES = (%b{})")
        local loopsList = sound:match("local LOOP_NAMES = (%b{})")
        t.ok(names and loopsList, "sound.lua lists its effects")
        local known = {}
        for n in (names .. loopsList):gmatch('"([%w_]+)"') do known[n] = true end
        for _, file in ipairs(Source.files()) do                 -- (main.lua and its screens)
            local text = read(file)
            for n in text:gmatch('Sound%.play%(%s*"([%w_]+)"') do t.ok(known[n], file .. " plays " .. n .. ", which sound.lua does not load") end
            for n in text:gmatch('Sound%.loop%(%s*"([%w_]+)"') do t.ok(known[n], file .. " loops " .. n .. ", which sound.lua does not load") end
        end
    end,

    ["every recipe source file exists"] = function(t)
        local root = repoRoot()
        for name, r in pairs(assert(loadfile(root .. "/audio/sfx.lua"))()) do
            for _, layer in ipairs(r.layers) do
                if layer.synth then
                    local k = layer.synth.kind
                    local known = { bell = true, growl = true, sweep = true, zap = true, thump = true, noise = true,
                        bubble = true }
                    t.ok(known[k], name .. ": unknown synth kind " .. tostring(k))
                else
                    local f = io.open(root .. "/audio/src/" .. layer.src, "rb")
                    t.ok(f, name .. ": missing audio/src/" .. layer.src)
                    if f then f:close() end
                end
            end
        end
    end,

    -- Every combat song (Settings.MUSIC): its Strudel source, a loop of
    -- exactly 32 cycles at that source's tempo (16-bit stereo, 44.1 kHz), and
    -- a light-sync map as long as the loop (audio/tool pulse).
    ["every combat song has its source, a 32-cycle loop and a pulse map"] = function(t)
        local Settings = require("settings")
        local root = repoRoot()
        for _, m in ipairs(Settings.MUSIC) do
            local src = io.open(root .. "/audio/music/" .. m.id .. ".strudel.js", "rb")
            t.ok(src, m.id .. ": missing its .strudel.js")
            local code = src and src:read("*a") or ""
            if src then src:close() end
            local bpm = tonumber(code:match("setcps%(%s*(%d+)%s*/%s*60%s*/%s*4%s*%)"))
            t.ok(bpm, m.id .. ": setcps(<bpm> / 60 / 4) in its source")
            -- Every voice is Strudel's own synthesis: a sample bank's licence is
            -- unclear (audio/AUDIO.md, "Sources and licenses").
            t.ok(not code:find("%.bank%(") and not code:find("samples%("), m.id .. ": no sample banks")
            local f = io.open(root .. "/assets/music/" .. m.id .. ".wav", "rb")
            t.ok(f, m.id .. ": missing its .wav")
            if f and bpm then
                local head = f:read(44)
                f:close()
                local function u(i, n)
                    local v = 0
                    for k = n, 1, -1 do v = v * 256 + head:byte(i + k - 1) end
                    return v
                end
                t.eq(u(23, 2), 2, m.id .. ": stereo")
                t.eq(u(25, 4), 44100, m.id .. ": 44.1 kHz")
                t.eq(u(35, 2), 16, m.id .. ": 16-bit")
                local frames = u(41, 4) / 4
                t.near(frames, 32 * 4 * 60 / bpm * 44100, 64, m.id .. ": 32 cycles at its tempo")
                local map = assert(loadfile(root .. "/assets/music/" .. m.id .. ".pulse.lua"))()
                for _, ch in ipairs({ "beat", "glow", "spark" }) do
                    t.near(#map[ch], frames / 44100 * map.rate, 1, m.id .. ": " .. ch .. " spans the loop")
                    t.ok(not map[ch]:find("[^0-9a-z]"), m.id .. ": " .. ch .. " is base-36 digits")
                end
            elseif f then
                f:close()
            end
        end
    end,

    -- Boss layers (sound.lua, audio/AUDIO.md): each Ogg layer over a combat
    -- song is exactly as long as that song's loop (it streams in step with
    -- it), stereo at 44.1 kHz, and keeps its LMMS project beside the songs'
    -- sources. The length is the last Ogg page's granule position.
    ["every combat song has a layer for every boss, its loop's length, with its LMMS source"] = function(t)
        local Settings = require("settings")
        local Boss = require("boss")
        local root = repoRoot()
        for _, m in ipairs(Settings.MUSIC) do
            local wav = io.open(root .. "/assets/music/" .. m.id .. ".wav", "rb")
            local head = wav and wav:read(44)
            if wav then wav:close() end
            local songFrames = head and (head:byte(41) + head:byte(42) * 256 + head:byte(43) * 65536
                + head:byte(44) * 16777216) / 4
            for _, kind in ipairs(Boss.ORDER) do
                local id = m.id .. "_" .. kind
                local f = io.open(root .. "/assets/music/boss/" .. id .. ".ogg", "rb")
                t.ok(f, id .. ": missing its layer assets/music/boss/" .. id .. ".ogg")
                if f then
                    local data = f:read("*a")
                    f:close()
                    t.eq(data:sub(1, 4), "OggS", id .. ": an Ogg file")
                    -- The Vorbis id header: "\1vorbis", a version (4 bytes), channels, the rate.
                    local v = data:find("\1vorbis", 1, true)
                    t.ok(v, id .. ": Ogg Vorbis")
                    t.eq(data:byte(v + 11), 2, id .. ": stereo")
                    local rate = data:byte(v + 12) + data:byte(v + 13) * 256 + data:byte(v + 14) * 65536
                    t.eq(rate, 44100, id .. ": 44.1 kHz")
                    local last, at = nil, 1
                    while true do
                        local i = data:find("OggS", at, true)
                        if not i then break end
                        last, at = i, i + 4
                    end
                    local frames = 0
                    for k = 7, 0, -1 do frames = frames * 256 + data:byte(last + 6 + k) end
                    t.eq(frames, songFrames, id .. ": as long as " .. m.id .. "'s loop")
                    local src = io.open(root .. "/audio/music/boss/" .. id .. ".mmp", "rb")
                    t.ok(src, id .. ": missing its LMMS project audio/music/boss/" .. id .. ".mmp")
                    if src then src:close() end
                end
            end
        end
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
