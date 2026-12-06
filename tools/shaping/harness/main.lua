-- Reef Reaper -- the shaping harness (tools/shaping/harness; run.ps1 puts the
-- game beside it, its main.lua as gamemain.lua). It never touches the real
-- profile (conf.lua's own identity) and its window is off the screen.
--
-- W19_MODE:
--   shop     the shop, one PNG a language (W19_LANGS, "off" is English as
--            the game draws it), with placeholder test strings (samples.lua)
--   bench    what drawing that shop costs, English and shaped, cached and not
--   mixed    a mixed bidi line drawn without and with the shaper and bidi
--   dump     every test string's glyphs and places, to compare two builds
--   bidi     SheenBidi through our FFI against Unicode's BidiCharacterTest
--            (W19_BIDI: the file)
--   ref      strings drawn to lay beside another engine's layout (W19_TSV)
-- W19_OUT: the folder for results (an ASCII path).

local mode = os.getenv("W19_MODE") or "shop"
local OUT = assert(os.getenv("W19_OUT"), "W19_OUT")
local realTime = love.timer.getTime

-- A clock and seeds of the harness's own, so two builds draw the same frame.
local clock = 1000
love.timer.getTime = function() return clock end
love.timer.getDelta = function() return 1 / 60 end
local realOsTime = os.time
os.time = function(t) if t then return realOsTime(t) end return 1800000000 end
os.clock = function() return 0 end                          -- (the run seed: game.lua defaultSeed)

local logFile = assert(io.open(OUT .. "/" .. mode .. (os.getenv("W19_TAG") or "") .. ".log", "w"))
local function say(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
    local line = table.concat(parts, " ")
    print(line)
    logFile:write(line, "\n")
    logFile:flush()
end

function love.errorhandler(msg)
    say("ERROR:", msg, debug.traceback())
    return function() return 1 end
end

local samples = love.filesystem.load("samples.lua")()
local src = assert(love.filesystem.read("gamemain.lua"), "run.ps1 puts the game's main.lua here as gamemain.lua")
assert(loadstring(src, "=gamemain.lua"))()
local app = require("app")
local H = { game = function() return app.game end, ui = app.ui, SH = app.SH }
local gameLoad, gameUpdate, gameDraw = love.load, love.update, love.draw

local function frames(n, over)
    for _ = 1, n do
        clock = clock + 1 / 60
        gameUpdate(1 / 60)
        love.graphics.origin()
        love.graphics.clear(0, 0, 0, 1)
        gameDraw()
        if over then over() end
        love.graphics.present()
    end
end

local function writeFile(name, data)
    local f = assert(io.open(OUT .. "/" .. name, "wb"))
    f:write(data)
    f:close()
end

local function textModule() return require("text") end

local function language(code)
    local Text = textModule()
    if code == "off" then code = nil end
    local ok, err = Text.setLanguage(code)
    assert(ok, err)
    return Text
end

---------------------------------------------------------------------------
-- Test strings in place of the game's, while S is set.
local S

local function hash(id)
    local h = 0
    for i = 1, #id do h = (h * 31 + id:byte(i)) % 100003 end
    return h
end
local function pick(list, id) return list[hash(id) % #list + 1] end

local function translate()
    local Pool, Inspect, Body = require("pool"), require("inspect"), require("body")
    local def, text, card, outcome, paneFor = Pool.def, Pool.text, Inspect.card, Inspect.outcome, H.SH.paneFor
    local names, bodyNames = {}, {}
    for k, v in pairs(Body.NAME) do bodyNames[k] = v end
    local sideHead = H.SH.SIDE_HEAD
    Pool.def = function(id)
        local d = def(id)
        if not (S and d) then return d end
        local key = S.label .. id
        names[key] = names[key] or setmetatable({ name = pick(S.names, id) }, { __index = d })
        return names[key]
    end
    Pool.text = function(id, ...)
        if not S then return text(id, ...) end
        return pick(S.text, id)
    end
    Inspect.card = function(state, id, tier, variant)
        local info = card(state, id, tier, variant)
        if not (S and info) then return info end
        local slot = Body.slot(id)
        info.sub = S.sub:format(S.parts[slot] or "")
        for k = 2, #info.lines do
            local l = info.lines[k]
            local at = l.text:match("^AT (I+): ")
            if at then l.text = S.at:format(at) .. pick(S.text, id .. at)
            elseif l.text:find("^%u+ %d+ TO ") then l.text = S.rank
            else l.text = S.extra end
        end
        return info
    end
    Inspect.outcome = function(state, info, id, variant, price)
        local line, color = outcome(state, info, id, variant, price)
        if not S then return line, color end
        local more = tonumber(line:match("NEED (%d+)"))
        if more then return S.need:format(more), color end
        return S.say:format(S.parts[Body.slot(id) or "MAW"]), color
    end
    H.SH.paneFor = function(state, e)
        local info, line, buttons = paneFor(state, e)
        for _, l in ipairs(S and info and info.lines or {}) do
            local tier, price = l.text:match("^UPGRADED TO (I+) %((%d+)")
            if tier then l.text = S.upgraded:format(tier, tonumber(price)) end
        end
        if S and buttons then
            for _, b in ipairs(buttons) do
                local n = tonumber(b.label:match("%d+"))
                if b.label:find("^BUY") then b.label = S.buy:format(n)
                elseif b.label:find("^TAKE") then b.label = S.free
                elseif b.label:find("TRAY") then b.label = S.tray
                elseif b.label:find("^UPGRADE") then b.label = S.upgrade
                elseif b.label:find("^SELL") then b.label = S.sell:format(n or 0) end
            end
        end
        return info, line, buttons
    end
    return function(code)
        S = samples[code]
        for k, v in pairs(bodyNames) do Body.NAME[k] = (S and S.parts[k]) or v end
        H.SH.SIDE_HEAD = S and S.side or sideHead
    end
end

---------------------------------------------------------------------------
-- A run taken to its first shop, two cards grown, the offers chosen (VENOM
-- cards first, so the panel has ranks and swaps to say).
local function toShop()
    local Dev, Cards, Body = require("dev"), require("cards"), require("body")
    love.math.setRandomSeed(7)
    math.randomseed(7)
    local g = H.game()
    H.ui.devAllCreatures = true
    H.ui.syncUnlocks()
    H.ui.profile.tips = {}                                -- (no first-time tips over the shop)
    for id in pairs(require("tips").DEFS) do require("tips").mark(H.ui.profile, id) end
    g.mode = "title"
    g:setCreature("spitfin")
    g:keypressed("return")
    frames(5)
    for _ = 1, 2000 do
        g = H.game()
        if g.mode == "shop" then break end
        if g.mode == "playing" then
            g.devGod = true
            Dev.refill(g)
            Dev.clearWave(g)
            frames(20)
        elseif g.mode == "draft" then
            g:draftSkip()
            frames(3)
        else
            frames(5)
        end
    end
    assert(g.mode == "shop", "no shop: " .. tostring(g.mode))
    frames(90)
    local ids = {}
    for id, d in pairs(Cards.DEFS) do
        if Body.slot(id) and Body.isOpen(g, Body.slot(id)) then
            ids[#ids + 1] = { id = id, k = ((d.family == "VENOM") and "0" or "1") .. (d.rarity or "common") .. id }
        end
    end
    table.sort(ids, function(a, b) return a.k < b.k end)
    local s, bySlot, chosen = g.shop, {}, {}
    for _, c in ipairs(ids) do
        local slot = Body.slot(c.id)
        if (bySlot[slot] or 0) < 2 then
            bySlot[slot] = (bySlot[slot] or 0) + 1
            chosen[#chosen + 1] = c.id
        end
    end
    g.purse = 900
    local function offer(list)
        for i = 1, #s.offers do s.offers[i], s.tiers[i], s.variants[i] = list[i], 1, nil end
    end
    local n = #s.offers
    offer({ chosen[1], chosen[3], chosen[5], chosen[7], chosen[9], chosen[11] })
    frames(2)
    for i = 1, 2 do H.SH.place({ from = "offer", i = 1, key = "offer1" }, "slot:" .. Body.slot(s.offers[1])) frames(5) end
    local rest = { chosen[2], chosen[4], chosen[6], chosen[8], chosen[10], chosen[12] }
    offer(rest)
    s = g.shop
    H.SH.ui.focus = "offer1"
    frames(240)
    return g, n
end

local function snap(name, label)
    local done = false
    local over = label and function()
        love.graphics.origin()
        love.graphics.setColor(0, 0, 0, 0.8)
        love.graphics.rectangle("fill", 0, 0, 330, 16)
        love.graphics.setColor(1, 0.8, 0.3, 1)
        love.graphics.setFont(love.graphics.newFont(11))
        love.graphics.print(label, 4, 2)
        love.graphics.setColor(1, 1, 1, 1)
    end
    love.graphics.captureScreenshot(function(img)
        writeFile(name, img:encode("png"):getString())
        done = true
    end)
    frames(1, over)
    assert(done, "no screenshot")
    say("wrote", name)
end

local modes = {}

function modes.shop(setSamples)
    local w, h = love.graphics.getDimensions()
    say("window", w, h)
    local g = toShop()
    for code in (os.getenv("W19_LANGS") or "off,hi,ar"):gmatch("[%a]+") do
        local Text = code ~= "off" and language(code) or (package.loaded.text and language("off"))
        setSamples(code)
        H.SH.ui.focus = "offer1"
        local missing = Text and Text.stats.missing or 0
        frames(60)
        snap(("shop-%s-%dx%d.png"):format(code, w, h), S and S.label)
        if Text then say("glyphs missing:", Text.stats.missing - missing) end
        if S then
            -- A grown card in focus: its upgrade (with a price) and a sale.
            for _, e in ipairs(H.SH.layout(g)) do
                if e.kind == "body" and not e.badge then H.SH.ui.focus = e.key; break end
            end
            frames(60)
            snap(("shop-%s-%dx%d-grown.png"):format(code, w, h), S.label)
            H.SH.ui.focus = "offer4"
            frames(60)
            snap(("shop-%s-%dx%d-offer4.png"):format(code, w, h), S.label)
        end
    end
end

function modes.bench(setSamples)
    local g = toShop()
    local acc, calls, inside = 0, 0, false
    local Text = textModule()
    for _, name in ipairs({ "print", "printf", "getWidth", "getWrap", "getHeight" }) do
        local fn = Text[name]
        Text[name] = function(...)
            if inside then return fn(...) end
            inside = true
            local t = realTime()
            local a, b = fn(...)
            acc, calls, inside = acc + realTime() - t, calls + 1, false
            return a, b
        end
    end
    local function run(n, flush)
        local total, text, count, draws = 0, 0, 0, 0
        local worst = 0
        for _ = 1, n do
            clock = clock + 1 / 60
            gameUpdate(1 / 60)
            love.graphics.origin()
            love.graphics.clear(0, 0, 0, 1)
            if flush then Text.flush() end
            acc, calls = 0, 0
            local t = realTime()
            gameDraw()
            love.graphics.flushBatch()
            local dt = realTime() - t
            total, text, count = total + dt, text + acc, count + calls
            worst = math.max(worst, dt)
            draws = draws + love.graphics.getStats().drawcalls
            love.graphics.present()
        end
        return total / n * 1000, text / n * 1000, count / n, draws / n, worst * 1000
    end
    local function row(label, ...)
        say(("%-22s frame draw %.3f ms | in text calls %.3f ms | %.0f calls | %.0f draw calls | worst %.2f ms"):format(label, ...))
    end
    say("N = 600 frames a row; two rounds")
    for _, code in ipairs({ "off", "hi", "ar" }) do
        collectgarbage()
        local t = realTime()
        language(code)
        setSamples(code)
        local start = (realTime() - t) * 1000
        H.SH.ui.focus = "offer1"
        row(code .. " first frame (cold)", run(1))
        say(("%s setLanguage %.1f ms"):format(code, start))
    end
    for round = 1, 2 do
        for _, code in ipairs({ "off", "hi", "ar" }) do
            language(code)
            setSamples(code)
            H.SH.ui.focus = "offer1"
            run(60)
            local s = Text.stats
            local shapes, objects, flushes = s.shapes, s.objects, s.flushes
            row(("%d %s cached"):format(round, code), run(600))
            if code ~= "off" then
                say(("   hb_shape calls %d, Text objects built %d, caches emptied %d in those 600"):format(
                    s.shapes - shapes, s.objects - objects, s.flushes - flushes))
                shapes, objects = s.shapes, s.objects
                row(("%d %s uncached"):format(round, code), run(600, true))
                say(("   per frame: hb_shape calls %.1f, Text objects built %.1f"):format(
                    (s.shapes - shapes) / 600, (s.objects - objects) / 600))
                -- Moving the focus along the offers and the body, as a pad does.
                run(1, true)
                local keys, i = {}, 0
                for _, e in ipairs(H.SH.layout(g)) do keys[#keys + 1] = e.key end
                local first, again = {}, {}
                for _, pass in ipairs({ first, again }) do
                    for _, key in ipairs(keys) do
                        H.SH.ui.focus = key
                        pass[#pass + 1] = { run(1) }
                    end
                end
                for label, pass in pairs({ ["new focus"] = first, ["focus seen before"] = again }) do
                    local sum, worst, text = 0, 0, 0
                    for _, r in ipairs(pass) do sum, text, worst = sum + r[1], text + r[2], math.max(worst, r[1]) end
                    say(("   %s over %d places: frame %.3f ms (text %.3f), worst %.2f ms"):format(
                        label, #pass, sum / #pass, text / #pass, worst))
                end
            end
        end
    end
    -- One string alone: shaped from nothing, and from the cache.
    for _, code in ipairs({ "hi", "ar", "fa", "ur" }) do
        language(code)
        local str = samples[code].text[2]
        local utf8 = require("utf8")
        local n = 1000
        local t = realTime()
        for _ = 1, n do Text.flush(); Text.layout(str) end
        local cold = (realTime() - t) / n * 1e6
        t = realTime()
        for _ = 1, n do Text.flush(); Text.layout(str, 15) end
        local wrapped = (realTime() - t) / n * 1e6
        local _, lines = Text.getWrap({ getHeight = function() return 21 end }, str, 15 * 20)
        t = realTime()
        for _ = 1, n * 10 do Text.layout(str, 15) end
        local hot = (realTime() - t) / (n * 10) * 1e6
        say(("%s string of %d characters: shaped %.0f us; wrapped into %d lines %.0f us; cached %.2f us"):format(
            code, utf8.len(str), cold, #lines, wrapped, hot))
    end
    say("lua memory MB", math.floor(collectgarbage("count") / 1024))
end

function modes.mixed()
    local ffi = require("ffi")
    local utf8 = require("utf8")
    local Text = language("ar")
    local hb = Text.libs.hb
    local small = love.graphics.newFont(13)
    local game = { getHeight = function() return 21 end }
    local W, rowH = 1200, 0
    local canvas = love.graphics.newCanvas(W, 800, { dpiscale = 1 })
    local function bytes(name)
        local dir = assert(os.getenv("REEF_SHAPING_DIR"))
        local f = assert(io.open(dir .. "/fonts/" .. name .. ".ttf", "rb"))
        local d = f:read("*a"); f:close(); return d
    end
    local y = 8
    local function head(s)
        love.graphics.setFont(small)
        love.graphics.setColor(0.6, 0.75, 0.85, 1)
        love.graphics.print(s, 8, y)
        love.graphics.setColor(1, 1, 1, 1)
        y = y + 18
    end
    -- HarfBuzz alone: the whole string as one right-to-left run (no bidi).
    local function oneRun(str, name, size)
        local data = bytes(name)
        local blob = hb.hb_blob_create(data, #data, 0, nil, nil)
        local face = hb.hb_face_create(blob, 0)
        local font = hb.hb_font_create(face)
        local k = size / hb.hb_face_get_upem(face)
        local cps = Text.flatten(str)
        local arr = ffi.new("uint32_t[?]", #cps, cps)
        local buf = hb.hb_buffer_create()
        hb.hb_buffer_add_codepoints(buf, arr, #cps, 0, #cps)
        hb.hb_buffer_set_direction(buf, 5)
        hb.hb_buffer_set_script(buf, 0x41726162)
        hb.hb_shape(font, buf, nil, 0)
        local n = ffi.new("unsigned int[1]")
        local info, pos = hb.hb_buffer_get_glyph_infos(buf, n), hb.hb_buffer_get_glyph_positions(buf, n)
        local width = 0
        for i = 0, n[0] - 1 do width = width + pos[i].x_advance * k end
        local lf = love.graphics.newFont(love.filesystem.newFileData(Text.puaPatch(data), name .. ".ttf"), size, "light")
        love.graphics.setFont(lf)
        local x = W - 8 - width
        for i = 0, n[0] - 1 do
            love.graphics.print(utf8.char(0xF0000 + info[i].codepoint), math.floor(x + pos[i].x_offset * k + 0.5),
                math.floor(y + 20 - lf:getBaseline() - pos[i].y_offset * k + 0.5))
            x = x + pos[i].x_advance * k
        end
        y = y + 34
    end
    love.graphics.setCanvas(canvas)
    love.graphics.clear(0.05, 0.07, 0.11, 1)
    local S = samples.ar
    local line = S.mixed
    head("logical text (as typed, English gloss): damage +10% for 25 seconds (Spitfin)")
    head("1. BEFORE: love.graphics.print, LOVE 11.5 as it is (no shaper, no bidi)")
    local plain = love.graphics.newFont(love.filesystem.newFileData(bytes("NotoNaskhArabic"), "n.ttf"), 20, "light")
    love.graphics.setFont(plain)
    love.graphics.print(line, W - 8 - plain:getWidth(line), y)
    y = y + 34
    head("2. HarfBuzz alone, the whole line one right-to-left run (no bidi step)")
    oneRun(line, "NotoNaskhArabic", 20)
    head("3. AFTER: text.lua (SheenBidi + HarfBuzz), Unicode's rules alone")
    Text.isolateNumbers = false
    Text.flush()
    love.graphics.setFont(small)
    local function shapedLine(code, str, width)
        language(code)
        local h = Text.getHeight(game)
        local was = love.graphics.getFont                  -- (the style follows the game font's height)
        love.graphics.getFont = function() return game end
        local plainStr = str
        if type(str) == "table" then
            local p = {}
            for _, v in ipairs(str) do if type(v) == "string" then p[#p + 1] = v end end
            plainStr = table.concat(p)
        end
        local _, lines = Text.getWrap(game, plainStr, width)
        local x = W - 8 - width
        if not Text.LANGS[code].rtl then x = 8 end
        Text.printf(str, x, y, width, "left")
        love.graphics.getFont = was
        love.graphics.setColor(0.3, 0.5, 0.6, 0.6)
        love.graphics.rectangle("line", x - 0.5, y - 0.5, width + 1, #lines * h + 1)
        love.graphics.setColor(1, 1, 1, 1)
        y = y + #lines * h + 8
    end
    shapedLine("ar", line, 600)
    head("4. AFTER: text.lua, numbers with a sign or % isolated left to right (the default)")
    Text.isolateNumbers = true
    shapedLine("ar", line, 600)
    for _, code in ipairs({ "fa", "ur", "hi" }) do
        head("text.lua, " .. code .. ", default")
        shapedLine(code, samples[code].mixed, 600)
        if code == "fa" then
            head("text.lua, fa, Unicode's rules alone")
            Text.isolateNumbers = false
            Text.flush()
            shapedLine(code, samples[code].mixed, 600)
            Text.isolateNumbers = true
        end
    end
    local amber, ivory, mint = { 1, 0.75, 0.3, 1 }, { 0.93, 0.9, 0.82, 1 }, { 0.5, 1, 0.8, 1 }
    head("coloured runs, wrapped at 330: ar (a colour changes inside a joined word too)")
    shapedLine("ar", { ivory, "ضربات هجومك تسمّم الأس", mint, "ماك", ivory, ": ضرر ", amber, "+10%", ivory,
        " لمدة ", amber, "25", ivory, " ثانية ", mint, "(Spitfin)", ivory, " دائمًا." }, 330)
    head("coloured runs, wrapped at 330: hi")
    shapedLine("hi", { ivory, "आपके हमले की चोटें ", mint, "Spitfin", ivory, " का नुकसान ", amber, "+10%", ivory,
        " बढ़ाती हैं, ", amber, "25", ivory, " सेकंड तक।" }, 330)
    local probe = os.getenv("W19_PROBE")                     -- (more samples: a file of { lang, , , string })
    if probe then
        head("te and bn through the same module (probe strings)")
        for _, s in ipairs(dofile(probe)) do
            if s[1] == "te" or s[1] == "bn" then shapedLine(s[1], s[4], 600) end
        end
    end
    love.graphics.setCanvas()
    local img = canvas:newImageData(1, 1, 0, 0, W, math.min(800, y + 4))
    writeFile("mixed-bidi.png", img:encode("png"):getString())
    say("wrote mixed-bidi.png, height", y)
end

function modes.dump()
    local Text = textModule()
    local strings = {}
    for _, code in ipairs({ "hi", "ar", "fa", "ur" }) do
        local s = samples[code]
        for _, v in ipairs(s.names) do strings[#strings + 1] = { code, v } end
        for _, v in ipairs(s.text) do strings[#strings + 1] = { code, v } end
        for _, k in ipairs({ "rank", "extra", "mixed" }) do strings[#strings + 1] = { code, s[k] } end
    end
    local probe = os.getenv("W19_PROBE")
    if probe then
        for _, s in ipairs(dofile(probe)) do
            if Text.LANGS[s[1]] then strings[#strings + 1] = { s[1], s[4] } end
        end
    end
    local out, current, glyphs = {}, nil, 0
    for i, s in ipairs(strings) do
        if s[1] ~= current then language(s[1]); current = s[1] end
        local parts = {}
        for _, l in ipairs(Text.layout(s[2], 14)) do
            for _, g in ipairs(l.line.glyphs) do
                parts[#parts + 1] = ("%d@%.3f,%.3f"):format(g.gid, g.x, g.y)
                glyphs = glyphs + 1
            end
            parts[#parts + 1] = "|"
        end
        out[#out + 1] = i .. " " .. s[1] .. " " .. table.concat(parts, " ")
    end
    writeFile("glyphs" .. (os.getenv("W19_TAG") or "") .. ".txt", table.concat(out, "\n"))
    say("harfbuzz", Text.version(), "strings", #strings, "glyphs", glyphs, "missing", Text.stats.missing)
end

function modes.bidi()
    local ffi = require("ffi")
    local Text = language("ar")
    local sb = Text.libs.sb
    ffi.cdef "uint8_t SBParagraphGetBaseLevel(SBParagraphRef paragraph);"
    local total, bad = 0, 0
    for row in io.lines(assert(os.getenv("W19_BIDI"))) do
        if row ~= "" and row:sub(1, 1) ~= "#" then
            local f = {}
            for part in (row .. ";"):gmatch("([^;]*);") do f[#f + 1] = part end
            local cps = {}
            for h in f[1]:gmatch("%x+") do cps[#cps + 1] = tonumber(h, 16) end
            local n = #cps
            local buf = ffi.new("uint32_t[?]", n)
            for i = 1, n do buf[i - 1] = cps[i] end
            local seq = ffi.new("SBCodepointSequence", 2, buf, n)
            local alg = sb.SBAlgorithmCreate(seq)
            local base = ({ ["0"] = 0, ["1"] = 1, ["2"] = 0xFE })[f[2]]
            local par = sb.SBAlgorithmCreateParagraph(alg, 0, n, base)
            local line = sb.SBParagraphCreateLine(par, 0, n)
            local runs = sb.SBLineGetRunsPtr(line)
            local levels, removed, order, i = {}, {}, {}, 0
            for h in f[4]:gmatch("%S+") do
                if h == "x" then removed[i] = true end
                i = i + 1
            end
            for r = 0, tonumber(sb.SBLineGetRunCount(line)) - 1 do
                local lo, len, lv = tonumber(runs[r].offset), tonumber(runs[r].length), runs[r].level
                for k = 0, len - 1 do
                    local at = (lv % 2 == 1) and (lo + len - 1 - k) or (lo + k)
                    levels[at] = lv
                    if not removed[at] then order[#order + 1] = at end
                end
            end
            local got = {}
            for k = 0, n - 1 do got[#got + 1] = removed[k] and "x" or tostring(levels[k]) end
            local ok = tonumber(sb.SBParagraphGetBaseLevel(par)) == tonumber(f[3])
                and table.concat(got, " ") == f[4] and table.concat(order, " ") == f[5]
            total = total + 1
            if not ok then
                bad = bad + 1
                if bad <= 5 then say("differs:", row, "got", table.concat(got, " "), "/", table.concat(order, " ")) end
            end
            sb.SBLineRelease(line); sb.SBParagraphRelease(par); sb.SBAlgorithmRelease(alg)
        end
    end
    say(("BidiCharacterTest: %d cases, %d differ"):format(total, bad))
end

-- The lines of W19_TSV (language, string, width), as text.lua draws them
-- with Unicode's rules alone: to lay beside another engine's layout.
function modes.ref()
    local Text = textModule()
    Text.isolateNumbers = false
    local game = { getHeight = function() return 21 end }
    local label = love.graphics.newFont(12)
    local canvas = love.graphics.newCanvas(640, 520, { dpiscale = 1 })
    local getFont = love.graphics.getFont
    love.graphics.setCanvas(canvas)
    love.graphics.clear(0.05, 0.07, 0.11, 1)
    local y = 6
    for row in io.lines(assert(os.getenv("W19_TSV"))) do
        local code, str, width = row:match("^(%a+)\t([^\t]*)\t(%d+)")
        width = tonumber(width)
        language(code)
        love.graphics.setColor(0.6, 0.8, 1, 1)
        love.graphics.setFont(label)
        love.graphics.print(code .. " : text.lua, width " .. width, 8, y)
        love.graphics.setColor(1, 1, 1, 1)
        love.graphics.getFont = function() return game end
        Text.printf(str, 8, y + 18, width, "left")
        local _, lines = Text.getWrap(game, str, width)
        love.graphics.getFont = getFont
        y = y + 26 + #lines * Text.getHeight(game)
    end
    love.graphics.setCanvas()
    writeFile("text-lua.png", canvas:newImageData(1, 1, 0, 0, 640, math.min(520, y + 4)):encode("png"):getString())
    say("wrote text-lua.png")
end

function love.load()
    love.window.maximize = function() end
    local dlls = os.getenv("W19_DLLDIR")                     -- (a build whose DLLs need others beside them)
    if dlls then
        local ffi = require("ffi")
        ffi.cdef "int SetDllDirectoryA(const char *path);"
        ffi.C.SetDllDirectoryA(dlls)
    end
    local ok, err = xpcall(function()
        gameLoad()
        H.ui.splash = nil
        H.ui.flashNotice = nil                      -- (nor the first-run flashing-lights notice)
        require("milestones").ALL_OPEN = true
        local setSamples = (mode == "shop" or mode == "bench") and translate() or nil
        modes[mode](setSamples)
        if os.getenv("W19_MODULES") and package.loaded.text and package.loaded.text.libs then
            local ffi = require("ffi")
            ffi.cdef [[
            void *GetModuleHandleA(const char *name);
            unsigned long GetModuleFileNameW(void *module, uint16_t *name, unsigned long size);
            int WideCharToMultiByte(unsigned int cp, unsigned long flags, const uint16_t *w, int wn, char *s, int sn, const char *d, int *used);
            ]]
            say("fused", tostring(love.filesystem.isFused()))
            say("PATH", os.getenv("PATH"))
            for _, name in ipairs({ "harfbuzz.dll", "SheenBidi.dll" }) do
                local w, s = ffi.new("uint16_t[1024]"), ffi.new("char[4096]")
                local n = ffi.C.GetModuleFileNameW(ffi.C.GetModuleHandleA(name), w, 1024)
                local m = ffi.C.WideCharToMultiByte(65001, 0, w, n, s, 4096, nil, nil)
                say("loaded", name, "from", ffi.string(s, m))
            end
        end
    end, debug.traceback)
    if not ok then say("ERROR:", err) end
    say(ok and "DONE" or "FAILED")
    love.event.quit(ok and 0 or 1)
end
