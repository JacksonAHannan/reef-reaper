-- Reef Reaper -- the screen walk (Walk.cmd; tools/walk/main.lua runs it).
-- A check for crashes, not a playtest (it found the graft pick's and the
-- shop drag's, 2026-12-02, which the bot could not reach): whole runs played
-- through the real screens' handlers (love.keypressed, love.mousepressed and
-- love.mousereleased), drawn every frame. On every draft, tide and shop
-- screen it presses a random key that screen handles or clicks a random
-- point; fights are skipped with the dev tools (god mode, the wave cleared,
-- the boss killed), with a level banked and meat in the purse each wave so
-- every pick kind comes up. After 60 actions on one screen it moves on
-- through the game's own calls (logged). An error: its traceback and the
-- last actions, then the next run. Before each run, the creature's Workshop
-- tree (ui_workshop.lua) at the title: Pearls given, random keys (pages,
-- moves, buys, a held buy) and clicks, then closed.
-- Env: WALK_SEEDS (runs per creature, default 2), WALK_ONLY (one creature),
-- WALK_OLD_BOSSES=1 (the old eel and squid in place of the shipped gulper
-- and Dread Squid: boss.lua Boss.GULPER and Boss.DREAD off),
-- WALK_FRESH=1 (each run on a new profile, with a new player's systems still
-- to open: milestones.lua. Without it every system is open).
-- Returns the number of failed runs (an error, or a run that did not win).
return function(H, gameUpdate, gameDraw, frames)
    local Dev = require("dev")
    local Creatures = require("creatures")
    local seeds = tonumber(os.getenv("WALK_SEEDS") or "2")
    local only = os.getenv("WALK_ONLY")
    if os.getenv("WALK_OLD_BOSSES") == "1" then require("boss").GULPER, require("boss").DREAD = false, false end
    local fresh = os.getenv("WALK_FRESH") == "1"
    require("milestones").ALL_OPEN = not fresh          -- (the all-open switch: the walk reaches every system)
    local KEYS = {
        draft = { "return", "return", "return", "left", "right", "up", "down", "1", "2", "3", "4", "r", "u", "b",
                  "escape", "backspace", "i", "a", "d", "w", "s", "space" },
        shop = { "return", "return", "left", "right", "up", "down", "r", "u", "b", "x", "delete", "escape",
                 "backspace", "i", "a", "d", "w", "s" },
        tide = { "left", "right", "return", "return", "a", "d" },
        descent = { "left", "right", "return", "return", "1", "3" },
        workshop = { "q", "e", "pageup", "pagedown", "left", "right", "up", "down", "a", "d", "w", "s",
                     "return", "return", "return", "space", "escape" },
    }
    local W, Hh = love.graphics.getDimensions()
    local rng = love.math.newRandomGenerator(4242)
    local log, errors, counts = {}, {}, {}
    local function note(s)
        log[#log + 1] = s
        if #log > 14 then table.remove(log, 1) end
    end
    local function count(k) counts[k] = (counts[k] or 0) + 1 end
    local mx, my = 5, 5
    love.mouse.getPosition = function() return mx, my end
    love.mouse.getX = function() return mx end
    love.mouse.getY = function() return my end

    local function act(g)
        local mode = g.mode
        local kind = mode == "draft" and g.draft and (g.draft.kind .. (g.draft.fromShop and "(den)" or "")) or mode
        if mode == "shop" and g.shop then
            kind = g.shop.keystones and "keystones" or g.shop.spoils and "spoils" or g.shop.molt and "molt" or "shop"
        end
        count(mode .. ":" .. tostring(kind))
        if rng:random() < 0.3 then
            mx, my = math.floor(rng:random() * W), math.floor(rng:random() * Hh)
            frames(1)
            note(string.format("%s/%s click %d,%d", mode, tostring(kind), mx, my))
            love.mousepressed(mx, my, rng:random() < 0.85 and 1 or 2, false, 1)
            love.mousereleased(mx, my, 1, false, 1)
        else
            local list = KEYS[mode]
            local key = list[math.floor(rng:random() * #list) + 1]
            note(string.format("%s/%s key %s", mode, tostring(kind), key))
            love.keypressed(key, key, false)
            if love.keyreleased then love.keyreleased(key) end
        end
    end

    local function advance(g)
        note("advance " .. g.mode)
        if g.mode == "draft" then
            local ok = g.draft and g.draft.offers and #g.draft.offers > 0 and g:draftPick(1)
            if not ok then g:draftSkip() end
        elseif g.mode == "shop" then g:shopLeave()
        elseif g.mode == "tide" then g:chooseTide(1)
        elseif g.mode == "descent" then g:chooseDescent(1) end
    end

    -- The Workshop at the title, through the real handlers.
    local function workshop(creature)
        local ui = H.ui
        ui.profile.cores = (ui.profile.cores or 0) + 20000
        ui.openWorkshop(creature)
        frames(3)
        for _ = 1, 80 do
            if not ui.workshopOpen then note("workshop reopened"); ui.openWorkshop(creature) end
            count("workshop:" .. tostring(ui.workshopCreature))
            local r = rng:random()
            if r < 0.3 then
                mx, my = math.floor(rng:random() * W), math.floor(rng:random() * Hh)
                note(string.format("workshop click %d,%d", mx, my))
                love.mousemoved(mx, my, 0, 0, false)
                love.mousepressed(mx, my, 1, false, 1)
                frames(1)
                love.mousereleased(mx, my, 1, false, 1)
            elseif r < 0.4 then
                note("workshop hold return")             -- (the key held: love.keyboard says so)
                local isDown = love.keyboard.isDown
                love.keyboard.isDown = function() return true end
                love.keypressed("return", "return", false)
                local ok, err = pcall(frames, 45)
                love.keyboard.isDown = isDown
                if love.keyreleased then love.keyreleased("return") end
                if not ok then error(err, 0) end
            else
                local list = KEYS.workshop
                local key = list[math.floor(rng:random() * #list) + 1]
                note("workshop key " .. key)
                love.keypressed(key, key, false)
                if love.keyreleased then love.keyreleased(key) end
            end
            frames(2)
        end
        if ui.workshopOpen then love.keypressed("escape", "escape", false) end
        frames(2)
        if ui.workshopOpen then error("the Workshop did not close") end
    end

    local function run(creature, seed)
        if fresh then H.ui.profile = require("save").defaults() end
        H.game().mode = "title"
        -- (The Workshop first: a buy there syncs the unlocks, which on a
        -- fresh profile would close the creatures opened just below.)
        workshop(creature)
        H.ui.devAllCreatures = not fresh                -- (every creature open: the walk's save has none)
        H.ui.syncUnlocks()
        local g = H.game()
        if fresh then g:setUnlocked(nil) end            -- (every creature still walks, the systems closed)
        g.mode = "title"
        g:setCreature(creature)
        g:keypressed("return")
        frames(5)
        g = H.game()
        if g.mode == "title" or g.creatureId ~= creature then
            error("the run did not start (" .. tostring(g.creatureId) .. ", " .. tostring(g.mode) .. ")")
        end
        if fresh and not (g.run.closed and g.run.closed.tray) then
            error("a fresh profile's run started with its systems open")
        end
        g.devGod = true
        local lastMode, onScreen, waveSeen, guard = nil, 0, -1, 0
        while guard < 40000 do
            guard = guard + 1
            g = H.game()
            local mode = g.mode
            if mode == "gameover" or mode == "victory" or mode == "title" then
                return mode, g.wave
            end
            if mode ~= lastMode then note("-> " .. tostring(mode)); onScreen, lastMode = 0, mode end
            if mode == "playing" then
                g.devGod = true
                Dev.refill(g)
                if g.wave ~= waveSeen then
                    waveSeen = g.wave
                    Dev.levelUp(g)
                    g.purse = (g.purse or 0) + 25
                    frames(30)
                end
                Dev.clearWave(g)
                frames(20)
            elseif mode == "draft" or mode == "shop" or mode == "tide" or mode == "descent" then
                onScreen = onScreen + 1
                if onScreen > 60 then advance(g); onScreen = 0 else act(g) end
                frames(3)
            elseif mode == "paused" then
                note("unpause")
                g:keypressed("p")
                frames(2)
            else
                frames(5)                                  -- waveclear, rescue: their timers
            end
        end
        return "stuck in " .. tostring(H.game().mode), H.game().wave
    end

    local list = only and { only } or Creatures.ORDER
    for _, c in ipairs(list) do
        for s = 1, seeds do
            log = {}
            local ok, a, b = xpcall(function() return run(c, s) end, debug.traceback)
            if ok then
                print(string.format("%-12s run %d: ended %s at wave %s", c, s, tostring(a), tostring(b)))
                if a ~= "victory" then
                    errors[#errors + 1] = c                    -- (untouchable, every run should win)
                    print("  last actions: " .. table.concat(log, " | "))
                end
            else
                errors[#errors + 1] = c
                print(string.format("%-12s run %d: ERROR %s", c, s, tostring(a)))
                print("  last actions: " .. table.concat(log, " | "))
            end
        end
    end
    local seen = {}
    for k, v in pairs(counts) do seen[#seen + 1] = k .. " " .. v end
    table.sort(seen)
    print("screens acted on: " .. table.concat(seen, ", "))
    print(#errors == 0 and "SCREEN WALK CLEAN" or ("SCREEN WALK FAILED: " .. #errors .. " run(s)"))
    return #errors
end
