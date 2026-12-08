-- Each creature opens its own depths (the owner, 2026-12-07): save.lua
-- Save.openLevel, the old profiles, and the creature screen's picker. The
-- picker's rules are lifted out of ui_title.lua's source and run here with a
-- real game (drawing runs only in the game).
local S = love.filesystem.load("source.lua")()
local Save = require("save")
local Threat = require("threat")
local Game = require("game")
local Creatures = require("creatures")
local Lang = require("lang")

local function won(level)
    return { result = "won", wavesCleared = 12, bosses = 3, kills = 500, time = 900, threat = level }
end

-- ui.threatOpen to ui.chooseCreature, over a profile, on the title screen.
local function picker(profile)
    local src = (S.read("ui_title.lua"):gsub(string.char(13), ""))
    local a = assert(src:find("function ui.threatOpen()", 1, true), "ui.threatOpen")
    local c = assert(src:find("function ui.chooseCreature(id)", a, true), "ui.chooseCreature")
    local b = assert(src:find("\nend\n", c, true))
    local ui, app = { profile = profile }, { game = Game.new({ seed = 1 }) }
    local env = setmetatable({ ui = ui, app = app, Save = Save, Threat = Threat, Sound = { play = function() end } },
        { __index = _G })
    local f = assert(loadstring(src:sub(a, b + 4), "=picker"))
    setfenv(f, env)
    f()
    return ui, app
end

-- The run's end as the game has it (ui_summary.lua fx.bankRun, lifted out)
-- over the picker's profile; ui.syncUnlocks stands in with its depth's line.
local function banker(ui, app)
    local src = (S.read("ui_summary.lua"):gsub(string.char(13), ""))
    local a = assert(src:find("function fx.bankRun()", 1, true), "fx.bankRun")
    local b = assert(src:find("\nend\n", a, true))
    local fx = {}
    ui.discardSavedRun, ui.writeRunLog = function() end, function() end
    ui.syncUnlocks = function() app.game:setThreat(ui.threatLevel()) end
    local env = setmetatable({ fx = fx, ui = ui, app = app, Save = Save, Threat = Threat, Creatures = Creatures,
        Milestones = require("milestones"), Sound = { play = function() end }, love = { filesystem = {} } },
        { __index = _G })
    env.Save = setmetatable({ write = function() end }, { __index = Save })
    local f = assert(loadstring(src:sub(a, b + 4), "=bankRun"))
    setfenv(f, env)
    f()
    return fx
end

-- A run of creature id at the picker's level, to its end and banked.
local function finish(ui, app, fx, result)
    app.game:start(1)
    local run = app.game.run
    run.result, run.wavesCleared = result or "won", 12
    app.game.mode, app.game.wave = (run.result == "won") and "victory" or "gameover", 12
    fx.bankRun()
    return run
end

return {
    -- (The owner, 2026-12-07: "Newly opened depth".)
    ["a win that opens a level moves that creature's picker to it, and HUNT AGAIN plays it"] = function(t)
        local p = Save.defaults()
        local ui, app = picker(p)
        local fx = banker(ui, app)
        ui.chooseCreature("anglerfish")
        t.eq(ui.threatLevel(), 0)
        local run = finish(ui, app, fx)
        t.eq(run.threat, 0, "the run just played keeps its own")
        t.eq(Save.openLevel(p, "anglerfish"), 1)
        t.eq(ui.threatLevel(), 1, "the picker moved")
        app.game:keypressed("return")                       -- HUNT AGAIN
        t.eq(app.game.mode, "playing"); t.eq(app.game.run.threat, 1, "played at the new depth")
        -- Only the winner's choice moves: the Anglerfish's, stepped down, stays.
        app.game.mode = "title"
        ui.chooseCreature("anglerfish")
        ui.stepThreat(-1)
        ui.chooseCreature("spitfin")
        finish(ui, app, fx)
        t.eq(ui.threatLevel(), 1, "the Spitfin's moved")
        app.game.mode = "title"
        ui.chooseCreature("anglerfish")
        t.eq(ui.threatLevel(), 0, "the Anglerfish's stayed")
    end,

    ["a win that opens nothing, or a loss, leaves the picker where it was"] = function(t)
        local p = Save.defaults()
        p.creature.anglerfish = { runs = 3, wins = 2, bestWave = 12, threat = 2, prestige = 0 }
        local ui, app = picker(p)
        local fx = banker(ui, app)
        ui.chooseCreature("anglerfish")
        ui.stepThreat(-1); ui.stepThreat(-1)
        t.eq(ui.threatLevel(), 1)
        finish(ui, app, fx)                                  -- (below its deepest open, 3)
        t.eq(Save.openLevel(p, "anglerfish"), 3)
        t.eq(ui.threatLevel(), 1); t.eq(app.game.threat, 1)
        app.game.mode = "title"
        ui.stepThreat(1); ui.stepThreat(1)
        finish(ui, app, fx, "dead")
        t.eq(ui.threatLevel(), 3, "a loss at the deepest")
        -- At the deepest there is: nothing past it to move to.
        p.creature.anglerfish.threat = Threat.MAX
        app.game.mode = "title"
        for _ = 1, Threat.MAX do ui.stepThreat(1) end
        finish(ui, app, fx)
        t.eq(ui.threatLevel(), Threat.MAX); t.eq(app.game.threat, Threat.MAX)
    end,

    ["DIVE DEEPER after an opening win stays at the depth the run was played at"] = function(t)
        local ui, app = picker(Save.defaults())
        local fx = banker(ui, app)
        ui.chooseCreature("anglerfish")
        finish(ui, app, fx)
        t.eq(app.game.threat, 1, "the next run's")
        t.ok(app.game:diveDeeper())
        t.eq(app.game.threat, 0, "the dive's prices and levels are the run's")
        t.eq(app.game.run.threat, 0)
        t.ok(S.read("ui_title.lua"):find("app.game:setThreat(ui.threatLevel())", 1, true), "syncUnlocks' line")
    end,

    ["a creature's open level is one past its own deepest win, or 0 before one"] = function(t)
        local p = Save.defaults()
        for _, id in ipairs(Creatures.ORDER) do t.eq(Save.openLevel(p, id), 0, id) end
        Save.record(p, { result = "dead", wavesCleared = 11, bosses = 2, kills = 400, time = 800, threat = 0 }, 1, "spitfin")
        t.eq(Save.openLevel(p, "spitfin"), 0, "runs without a win open nothing")
        p.creature.moray = { runs = 4, wins = 2, bestWave = 12, threat = 3, prestige = 0 }
        t.eq(Save.openLevel(p, "moray"), 4)
        p.creature.moray.threat = Threat.MAX
        t.eq(Save.openLevel(p, "moray"), Threat.MAX, "capped")
        t.eq(Save.openLevel(p, nil), 0)
        t.eq(Save.deepestOpen(p), Threat.MAX, "the records show the deepest any creature has")
    end,

    ["a win opens the next level for that creature only, and says whose"] = function(t)
        local p = Save.defaults()
        local _, beat = Save.record(p, won(0), 1000, "anglerfish")
        t.eq(beat.threat, 1); t.eq(beat.creature, "anglerfish")
        for _, id in ipairs(Creatures.ORDER) do
            t.eq(Save.openLevel(p, id), id == "anglerfish" and 1 or 0, id)
        end
        -- Another creature's first win at Sunlight I opens its own Sunlight II,
        -- though a creature already had it.
        local _, beat2 = Save.record(p, won(0), 1000, "spitfin")
        t.eq(beat2.threat, 1); t.eq(beat2.creature, "spitfin")
    end,

    ["the victory screen names the depth and the creature it opened for"] = function(t)
        local src = (S.read("ui_summary.lua"):gsub(string.char(13), ""))
        local a = assert(src:find("function ui.summarySub(state)", 1, true), "ui.summarySub")
        local b = assert(src:find("\nend\n", a, true))
        local run = won(0)
        local p = Save.defaults()
        local _, beat = Save.record(p, run, 1000, "anglerfish")
        local ui = { bankedRun = run, payout = { beat = beat } }
        local env = setmetatable({ ui = ui, Lang = Lang, Threat = Threat, Creatures = Creatures, Game = Game },
            { __index = _G })
        local f = assert(loadstring(src:sub(a, b + 4), "=summarySub"))
        setfenv(f, env)
        f()
        local line, opened = ui.summarySub({ mode = "victory", run = run, creatureId = "anglerfish", wave = 12 })
        t.eq(line, "SUNLIGHT II OPENED FOR THE ANGLERFISH"); t.eq(opened, true)
        -- A win that opens nothing keeps the usual line.
        local _, again = Save.record(p, run, 1000, "anglerfish")
        ui.payout = { beat = again }
        local line2, opened2 = ui.summarySub({ mode = "victory", run = run, creatureId = "anglerfish", wave = 12 })
        t.ok(not line2:find("OPENED", 1, true)); t.eq(opened2, nil)
    end,

    ["an old profile: each creature keeps what its own wins opened, the shared level gone"] = function(t)
        -- The shape of a version 6 profile: the shared level 1, from the
        -- Anglerfish's win; the Spitfin played, never won.
        local p, valid = Save.parse("version = 6\nruns = 5\nwins = 1\nthreat = 1\n" ..
            "creature.anglerfish.runs = 3\ncreature.anglerfish.wins = 1\ncreature.anglerfish.threat = 0\n" ..
            "creature.spitfin.runs = 2\ncreature.spitfin.wins = 0\ncreature.spitfin.threat = 0\n")
        t.ok(valid); t.eq(p.version, Save.VERSION); t.eq(Save.VERSION, 8)
        t.eq(Save.openLevel(p, "anglerfish"), 1, "Sunlight II for the Anglerfish")
        t.eq(Save.openLevel(p, "spitfin"), 0, "Sunlight I for the Spitfin, though the shared level was higher")
        t.eq(Save.openLevel(p, "moray"), 0)
        t.eq(p.threat, nil, "no shared level")
        local text = Save.serialize(p)
        t.ok(not ("\n" .. text):find("\nthreat = ", 1, true), "and none written back")
        local back = Save.parse(text)
        t.eq(Save.openLevel(back, "anglerfish"), 1); t.eq(Save.openLevel(back, "spitfin"), 0)
        -- A shared level far past any creature's own wins opens nothing by itself.
        local high = Save.parse("version = 6\nthreat = 9\ncreature.moray.wins = 1\ncreature.moray.threat = 2\n")
        t.eq(Save.openLevel(high, "moray"), 3); t.eq(Save.openLevel(high, "spitfin"), 0)
    end,

    ["the picker follows the chosen creature: switching clamps the level to what it has open"] = function(t)
        local p = Save.defaults()
        p.creature.anglerfish = { runs = 3, wins = 2, bestWave = 12, threat = 2, prestige = 0 }
        local ui, app = picker(p)
        t.ok(ui.chooseCreature("anglerfish"))
        t.eq(ui.threatOpen(), 3); t.eq(ui.threatLevel(), 3, "its deepest to start")
        t.eq(app.game.threat, 3, "and the next run is played there")
        t.ok(ui.chooseCreature("spitfin"))
        t.eq(ui.threatOpen(), 0); t.eq(ui.threatLevel(), 0)
        t.eq(app.game.threat, 0, "the next run does not take the Anglerfish's depth with it")
        t.eq(ui.stepThreat(1), false, "nothing to step to")
        t.eq(app.game.threat, 0)
        ui.chooseCreature("anglerfish")
        t.ok(ui.stepThreat(-1)); t.eq(app.game.threat, 2)
        ui.stepThreat(1); ui.stepThreat(1)
        t.eq(app.game.threat, 3, "no further than it has open")
        ui.stepThreat(-1)
        ui.chooseCreature("spitfin"); ui.chooseCreature("anglerfish")
        t.eq(app.game.threat, 2, "its choice kept for the session")
    end,

    ["the F10 cheat opens every level to every creature, and clamps again when it goes"] = function(t)
        local p = Save.defaults()
        local ui, app = picker(p)
        ui.chooseCreature("spitfin")
        ui.devAllCreatures = true
        for _, id in ipairs(Creatures.ORDER) do
            ui.chooseCreature(id)
            t.eq(ui.threatOpen(), Threat.MAX, id)
        end
        ui.chooseCreature("spitfin")
        for _ = 1, Threat.MAX do ui.stepThreat(1) end
        t.eq(app.game.threat, Threat.MAX)
        ui.devAllCreatures = false
        t.eq(ui.threatOpen(), 0); t.eq(ui.threatLevel(), 0)
        t.eq(Save.openLevel(p, "spitfin"), 0, "the cheat wrote nothing to the profile")
    end,

    ["the creature screen's keys, clicks and pad all choose a creature with its depth"] = function(t)
        for _, name in ipairs(S.files()) do
            if name ~= "ui_title.lua" then
                t.ok(not S.read(name):find("app.game:setCreature(", 1, true), name .. " goes through ui.chooseCreature")
            end
        end
    end,
}
