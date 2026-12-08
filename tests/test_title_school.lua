-- The title's school (W83; the owner, 2026-12-08): every unlocked creature
-- swims the main menu and into its well on the creature screen, and the line
-- under the logo is gone. The movement is titleschool.lua's; the wiring is
-- lifted out of ui_title.lua's and ui_menus.lua's source and run here with
-- stand-ins for the drawing (which runs only in the game).
local S = love.filesystem.load("source.lua")()
local School = require("titleschool")
local Creatures = require("creatures")
local Save = require("save")
local Game = require("game")
local Lang = require("lang")

local DT = 1 / 60
local VIEW_W = Game.WIDTH
local manifest = assert(loadfile(S.root() .. "/assets/sprites/manifest.lua"))()

local function rng(seed)
    local g = love.math.newRandomGenerator(seed or 7)
    return function() return g:random() end
end

local function lf(name) return (S.read(name):gsub(string.char(13), "")) end

local function lift(src, from, to, env, name)
    local a = assert(src:find(from, 1, true), from)
    local b = assert(src:find(to, a, true), to)
    local f = assert(loadstring(src:sub(a, b - 1), "=" .. name))
    setfenv(f, setmetatable(env, { __index = _G }))
    f()
end

local function everyone()
    local p = Save.defaults()
    for _, id in ipairs(Creatures.ORDER) do p.creature[id] = { runs = 1, wins = 0, bestWave = 3 } end
    return p
end

-- How far a creature's art reaches from its middle (ui.swimReach).
local function reach(id)
    local c = Creatures.get(id)
    local e = manifest[c.art] or manifest[c.fallbackArt]
    local ay = e.hitbox and (e.hitbox.y + e.hitbox.h / 2) or e.frameH / 2
    return math.max(ay, e.frameH - ay) * 3
end

-- The main menu drawn on stand-ins: the strings it asked for, the logo's box
-- and the buttons' boxes at their largest, and the water it gave the school.
local function mainMenu()
    local logoArt = manifest.logo
    local seen = { keys = {}, buttons = {} }
    local ui = {
        MAIN_MENU = { { id = "play", lamp = "glow" }, { id = "options", lamp = "amber" },
            { id = "quit", lamp = "ember" }, { id = "collection", lamp = "mint" } },
        menuFocus = 1, LOGO_MENU = 1.45, profile = { runs = 3, cores = 1, wins = 0, best = { wave = 2 } },
        drawTitleReef = function() return true end,
        has = function() return true end,
        drawSchool = function() seen.schoolBeforeLogo = not seen.logo end,
        drawLogo = function() end,
        shadowPrintf = function() end,
        drawSaveNotice = function() end,
        bigButtonW = function(_, min) return min end,
    }
    function ui.layer(_, x, y, w, h, _, _, _, _, _, scale)
        local cx, cy, s = x + w / 2, y + h / 2, math.max(scale, ui.LOGO_MENU)
        seen.logo = { x0 = cx - w * s / 2, x1 = cx + w * s / 2, y0 = cy - h * s / 2, y1 = cy + h * s / 2, s = s }
    end
    function ui.placeButton(_, _, cx, cy, w, h, _, base)
        -- (Focused: 12% larger and lifted 5 px, bobbing 3, the lights 9 outside.)
        local hw, hh = w * base * 1.12 / 2 + 9, h * base * 1.12 / 2 + 9
        seen.buttons[#seen.buttons + 1] = { x0 = cx - hw, x1 = cx + hw, y0 = cy - 8 - hh, y1 = cy + 3 + hh }
    end
    local env = {
        ui = ui, VIEW_W = VIEW_W, Sprites = { SCALE = 3 },
        app = { settings = { reducedMotion = false }, sprites = { entities = { logo = { w = logoArt.frameW, h = logoArt.frameH } } } },
        love = { graphics = { setFont = function() end, setColor = function() end } },
        fonts = {}, now = function() return 0 end, drawDim = function() end, tint = function() end,
        Say = { height = function() return 40 end, printf = function() end },
        Lang = { t = function(key) seen.keys[key] = true; return key end },
    }
    lift(lf("ui_menus.lua"), "ui.MENU_TOP, ui.MENU_ROW_Y =", "-- The run saved mid-way", env, "mainMenu")
    ui.drawMainMenu({ creatureId = "spitfin" })
    seen.water = ui.titleWater
    -- The logo's own pixels: 3 of its rows are empty at the foot; it bobs 3 px
    -- and leans 0.03 rad, which drops one end.
    local l = seen.logo
    l.y1 = l.y1 - 3 * 3 * l.s + 3 + math.sin(0.03) * (l.x1 - l.x0) / 2 * 200 / logoArt.frameW
    return seen
end

local function ids(sc)
    local out = {}
    for _, m in ipairs(sc.list) do out[#out + 1] = m.id end
    return table.concat(out, " ")
end

local function slots()
    local out = {}
    for i = 1, #Creatures.ORDER do out[i] = { cx = 247 + (i - 1) * 157, cy = 227, hw = 70, hh = 58 } end
    return out
end

-- The title's own swimming code over a real game, on stand-in rigs.
local function title(profile, still)
    local rnd = rng(11)
    local game = Game.new({ seed = 1 })
    game:setUnlocked(Creatures.unlocked(profile))
    local app = { game = game, settings = { reducedMotion = still or false }, sprites = { entities = {} },
        playerArt = function(st) return st.creatureId end }
    local stepped = {}
    local fx = {
        rigFor = function(art) return { art = art, gain = 1 } end,
        stepRig = function(rig) stepped[rig.art] = (stepped[rig.art] or 0) + 1; rig.gain = 1 end,
    }
    local ui = { menu = "main", titleWater = { x0 = 170, x1 = VIEW_W - 170, y0 = 319, y1 = 542 }, rosterRects = slots() }
    local env = { ui = ui, app = app, fx = fx, School = School, Creatures = Creatures, Sprites = { SCALE = 3 },
        love = { math = { random = rnd } }, now = function() return 100 end, drawPlayer = function() end }
    local src = lf("ui_title.lua")
    lift(src, "ui.titleRigs = {}", "-- One of the school, at the size", env, "swim")
    lift(src, "ui.TITLE_OUT = 0.65", "-- During the handoff", env, "toRun")
    lift(src, "function ui.chooseCreature(id)", "-- The depth picker", env, "choose")
    ui.threatLevel = function() return 0 end
    local function frames(n) for _ = 1, n do ui.updateTitleSwim(DT) end end
    return ui, app, fx, frames, stepped
end

local function middle(g) return g.player.x + g.player.w / 2, g.player.y + g.player.h / 2 end

return {
    ["only unlocked creatures swim: a new profile its starters, every one once open"] = function(t)
        local sc = School.new(rng())
        School.sync(sc, Creatures.ORDER, Creatures.unlocked(Save.defaults()))
        t.eq(ids(sc), "spitfin harpoon_eel")
        School.sync(sc, Creatures.ORDER, Creatures.unlocked(everyone()))
        t.eq(ids(sc), table.concat(Creatures.ORDER, " "))
        School.sync(sc, Creatures.ORDER, { moray = true })                 -- (erased progress: they leave)
        t.eq(ids(sc), "moray")
        t.ok(not sc.by.spitfin)
        School.sync(sc, Creatures.ORDER, nil)                              -- (the dev cheat: all)
        t.eq(#sc.list, #Creatures.ORDER)
    end,

    ["on the main menu the school is drawn behind the logo, and its water clears the logo and buttons"] = function(t)
        local m = mainMenu()
        t.ok(m.schoolBeforeLogo, "drawn before the logo")
        local w = m.water
        t.ok(w.y0 >= m.logo.y1, "under the logo: " .. w.y0 .. " >= " .. m.logo.y1)
        t.eq(#m.buttons, 4)
        for _, b in ipairs(m.buttons) do t.ok(w.y1 <= b.y0, "over the buttons: " .. w.y1 .. " <= " .. b.y0) end
        for _, id in ipairs(Creatures.ORDER) do
            t.ok(w.y1 - w.y0 >= 2 * reach(id), id .. " fits the water whichever way it faces")
        end
    end,

    ["swimming for minutes, no part of any creature reaches the logo or the buttons"] = function(t)
        local m = mainMenu()
        local w = m.water
        for seed = 1, 4 do
            local sc = School.new(rng(seed))
            School.sync(sc, Creatures.ORDER, nil)
            for _, s in ipairs(sc.list) do s.r = reach(s.id) end
            local far = {}
            for frame = 1, 60 * 120 do
                -- (A slow frame now and then, as the game clamps them: 0.1 s.)
                School.update(sc, (frame % 97 == 0) and 0.1 or DT, "main", w, nil, "spitfin", false)
                for _, s in ipairs(sc.list) do
                    if s.x - s.r < w.x0 - 1e-6 or s.x + s.r > w.x1 + 1e-6
                        or s.y - s.r < w.y0 - 1e-6 or s.y + s.r > w.y1 + 1e-6 then
                        error(string.format("%s at %.1f, %.1f left the water (frame %d)", s.id, s.x, s.y, frame))
                    end
                    local f = far[s.id] or { x0 = s.x, x1 = s.x }
                    f.x0, f.x1 = math.min(f.x0, s.x), math.max(f.x1, s.x)
                    far[s.id] = f
                end
            end
            for id, f in pairs(far) do t.ok(f.x1 - f.x0 > 300, id .. " roams: " .. (f.x1 - f.x0)) end
        end
    end,

    ["each creature keeps its own pace"] = function(t)
        local m = mainMenu()
        local sc = School.new(rng(3))
        School.sync(sc, Creatures.ORDER, nil)
        for _, s in ipairs(sc.list) do s.r = reach(s.id) end
        local went = {}
        for _ = 1, 60 * 60 do
            School.update(sc, DT, "main", m.water, nil, "spitfin", false)
            for _, s in ipairs(sc.list) do went[s.id] = (went[s.id] or 0) + math.sqrt(s.vx * s.vx + s.vy * s.vy) * DT end
        end
        t.ok(went.harpoon_eel > went.moray, "the Tiger outswims the Moray")
        t.ok(went.spitfin > went.glass_medusa, "the Spitfin outswims the jellyfish")
    end,

    ["opening the creature screen swims each one into its well, and it arrives"] = function(t)
        local ui, app, _, frames, stepped = title(everyone())
        frames(120)
        local sc = ui.school
        local from = {}
        for _, s in ipairs(sc.list) do t.eq(s.at, "wander"); from[s.id] = { s.x, s.y } end
        ui.menu = "play"
        frames(2)
        for _, s in ipairs(sc.list) do
            t.eq(s.at, "in", s.id)
            t.ok(math.abs(s.x - from[s.id][1]) < 20 and math.abs(s.y - from[s.id][2]) < 20, s.id .. " sets off from where it was")
        end
        local last = {}
        for _ = 1, 90 do
            frames(1)
            for _, s in ipairs(sc.list) do
                local p = last[s.id]
                if p then
                    local step = math.sqrt((s.x - p[1]) ^ 2 + (s.y - p[2]) ^ 2)
                    t.ok(step < 60, s.id .. " swims there, never jumps: " .. step)
                end
                last[s.id] = { s.x, s.y }
            end
        end
        for _, s in ipairs(sc.list) do
            local slot = ui.rosterRects[s.index]
            t.eq(s.at, "home", s.id)
            t.near(s.x, slot.cx, 1e-6); t.near(s.y, slot.cy, 1e-6)
            if s.id == app.game.creatureId then t.near(s.well, 0, 0.01, "the chosen one full size")
            else t.near(s.well, 1, 0.01, s.id .. " at the well's size") end
        end
        local x, y = middle(app.game)
        t.ok(math.abs(x - ui.rosterRects[1].cx) <= 8 and math.abs(y - ui.rosterRects[1].cy) <= 5, "the player in its well")
        t.ok((stepped.moray or 0) > 0, "on its own rig")
        -- Back to the menu: they swim off and wander again.
        ui.menu = "main"
        frames(2)
        for _, s in ipairs(sc.list) do t.eq(s.at, "out", s.id) end
        frames(90)
        local W = ui.titleWater
        for _, s in ipairs(sc.list) do
            t.eq(s.at, "wander", s.id)
            t.ok(s.y - s.r >= W.y0 - 1e-6 and s.y + s.r <= W.y1 + 1e-6, s.id .. " back in the water")
            t.near(s.well, 0, 0.01)
        end
    end,

    ["input works during the swim: another is chosen at once and a run starts from mid-water"] = function(t)
        local ui, app, fx, frames = title(everyone())
        frames(120)
        ui.menu = "play"
        frames(8)
        local sc = ui.school
        t.eq(sc.by.moray.at, "in")
        t.ok(fx.rig == ui.titleRigs.spitfin, "the player swims on the chosen one's rig")
        local spitfin = { sc.by.spitfin.x, sc.by.spitfin.y }
        t.ok(ui.chooseCreature("moray"), "chosen mid-swim")
        t.eq(app.game.creatureId, "moray")
        frames(1)
        t.eq(sc.by.moray.at, "in", "it swims on, from where it was")
        t.ok(math.abs(sc.by.spitfin.x - spitfin[1]) < 60 and math.abs(sc.by.spitfin.y - spitfin[2]) < 60, "so does the last")
        t.ok(fx.rig == ui.titleRigs.moray, "the player takes the new one's rig, bent as it is")
        local x, y = middle(app.game)
        t.near(x, sc.by.moray.x, 1e-6); t.near(y, sc.by.moray.y, 1e-6)
        -- Enter, still mid-swim.
        local from = { sc.by.moray.x, sc.by.moray.y }
        app.game:keypressed("return")
        t.eq(app.game.mode, "playing")
        ui.titleToRun()
        t.ok(ui.handoff, "handed off")
        t.near(ui.handoff.x0, from[1], 1e-6); t.near(ui.handoff.y0, from[2], 1e-6)
        ui.updateTitleSwim(DT)
        t.ok(not ui.school, "no school in a run")
    end,

    ["no key, pad or click waits on the school"] = function(t)
        local src = S.read("ui_input.lua")
        for _, name in ipairs({ "ui.school", "titleschool", "ui.swim" }) do t.ok(not src:find(name, 1, true), name) end
    end,

    ["a locked creature stays out of the water, chosen or not"] = function(t)
        local ui, app, _, frames = title(Save.defaults())
        frames(60)
        t.eq(ids(ui.school), "spitfin harpoon_eel")
        ui.menu = "play"
        frames(90)
        t.ok(ui.chooseCreature("moray"), "a locked one can be looked at")
        frames(2)
        t.ok(not ui.school.by.moray and not ui.swim)
        ui.menu = "main"
        frames(60)
        t.eq(ids(ui.school), "spitfin harpoon_eel")
        for _, s in ipairs(ui.school.list) do t.eq(s.at, "wander") end
    end,

    ["reduced motion: they hold still in the water and are simply in their wells"] = function(t)
        local ui, app, _, frames = title(everyone(), true)
        frames(2)
        local was = {}
        for _, s in ipairs(ui.school.list) do was[s.id] = { s.x, s.y } end
        frames(120)
        for _, s in ipairs(ui.school.list) do
            t.near(s.x, was[s.id][1], 1e-9, s.id); t.near(s.y, was[s.id][2], 1e-9, s.id)
        end
        ui.menu = "play"
        frames(1)
        for _, s in ipairs(ui.school.list) do
            t.eq(s.at, "home", s.id)
            t.near(s.x, ui.rosterRects[s.index].cx, 1e-9)
        end
    end,

    ["the title draws no tagline"] = function(t)
        local m = mainMenu()
        t.ok(m.keys["title.stats"], "the menu's words are seen here")
        t.ok(not m.keys["title.tagline"], "not asked for")
        t.ok(not S.all():find('"title.tagline"', 1, true), "no screen draws it")
        t.ok(Lang.has("title.tagline"), "kept (unused) for store text")
    end,
}
