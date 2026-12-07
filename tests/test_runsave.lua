-- The run saved mid-way (runsave.lua; game.lua Game.onCheckpoint and
-- Game.resumeCheckpoint; 2026-12-05, the owner's decision for 1.0: mid-run
-- saves). The proof that a checkpoint holds the whole run: a game resumed
-- from it plays on exactly as the game it was taken from.
local Game = require("game")
local RunSave = require("runsave")
local Dev = require("dev")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A save folder in memory, with the calls RunSave.check makes (love.filesystem's).
local function disk(files)
    local d = { files = files or {} }
    d.getInfo = function(name) return d.files[name] and { type = "file" } or nil end
    d.read = function(name) return d.files[name] end
    d.write = function(name, text) d.files[name] = text; return true end
    d.remove = function(name) d.files[name] = nil; return true end
    return d
end

-- A run saved by a build of another format.
local function foreign(version)
    local mine = RunSave.VERSION
    RunSave.VERSION = version
    local text = assert(RunSave.snapshot({ wave = 3 }, "wave", "old"))
    RunSave.VERSION = mine
    return text
end

-- One step of a game between waves or in play: the picks taken as they
-- come (the first offer, else skip), the shop left, the first water; in
-- play the creature swims a fixed pattern by tick, untouchable.
local function step(g, tick, clearTo)
    local m = g.mode
    if m == "draft" then
        local ok = g.draft and #(g.draft.offers or {}) > 0 and g:draftPick(1)
        if not ok then g:draftSkip() end
    elseif m == "shop" then g:shopLeave()
    elseif m == "tide" then g:chooseTide(1)
    elseif m == "descent" then g:chooseDescent(1)
    elseif m == "playing" or m == "waveclear" or m == "rescue" then
        if clearTo and m == "playing" and g.wave < clearTo and not g.boss then Dev.clearWave(g) end
        -- A boss on the way is fought a minute, then finished (its health is
        -- set for fights of 100-180 s: boss length by health, 2026-12-05).
        if clearTo and m == "playing" and g.wave < clearTo and g.boss and (g.boss.t or 0) > 60 then Dev.clearWave(g) end
        local phase = math.floor(tick / 60) % 4
        g.player.invulnerable = 999
        g:update(DT, { moveX = (phase == 0) and 1 or ((phase == 2) and -1 or 0), moveY = (phase == 1) and -0.5 or 0,
            dash = tick % 150 == 0, bomb = false })
    else
        return false
    end
    return true
end

-- What two games must share after the same play.
local function same(t, a, b, label)
    t.eq(a.mode, b.mode, label .. ": mode")
    t.eq(a.wave, b.wave, label .. ": wave")
    t.eq(a.score, b.score, label .. ": score")
    t.eq(a.run.kills, b.run.kills, label .. ": kills")
    t.eq(a.meat, b.meat, label .. ": meat")
    t.eq(#a.aliens, #b.aliens, label .. ": fish")
    t.eq(a.rng.state, b.rng.state, label .. ": the swarm's random place")
    t.near(a.player.x, b.player.x, 1e-9, label .. ": x")
    t.near(a.player.y, b.player.y, 1e-9, label .. ": y")
    t.near(a.hp, b.hp, 1e-9, label .. ": health"); t.near(a.chitin, b.chitin, 1e-9, label .. ": chitin")
end

-- A game played to a checkpoint of kind at or past wave n: the game, the
-- snapshot, its kind.
local function toCheckpoint(n, want, clearTo)
    local snap, kind
    Game.onCheckpoint = function(state, k)
        if not snap and state.wave >= n and (not want or k == want) then
            snap, kind = assert(RunSave.snapshot(state, k, "test")), k
        end
    end
    local g = H.started(7)
    local tick = 0
    while not snap and tick < 120 * 600 do
        tick = tick + 1
        if not step(g, tick, clearTo) then break end
    end
    Game.onCheckpoint = nil
    return g, snap, kind
end

return {
    ["a run saved at a wave's start comes back and plays on exactly as it would have"] = function(t)
        local a, snap, kind = toCheckpoint(3)
        t.ok(snap, "a checkpoint at wave 3")
        t.eq(kind, "wave")
        local b, bkind, build = RunSave.load(snap, Game)
        t.ok(b, "loaded")
        t.eq(bkind, "wave"); t.eq(build, "test")
        Game.resumeCheckpoint(b, bkind)
        same(t, a, b, "at once")
        for tick = 1, 120 * 25 do
            step(a, tick); step(b, tick)
        end
        same(t, a, b, "25 s on")
    end,

    ["a boss fight saved at its start comes back the same"] = function(t)
        local a, snap, kind = toCheckpoint(4, "boss", 4)
        t.ok(snap, "a checkpoint before the first boss")
        t.eq(kind, "boss")
        local b = RunSave.load(snap, Game)
        Game.resumeCheckpoint(b, kind)
        t.ok(a.boss and b.boss, "both fighting")
        t.eq(a.boss.kind, b.boss.kind)
        for tick = 1, 120 * 15 do
            step(a, tick); step(b, tick)
        end
        same(t, a, b, "15 s into the fight")
    end,

    -- The reworks shipped (2026-12-06). A boss checkpoint is taken before the
    -- boss is built, so a save made by a build with the old eel or squid
    -- comes back as the gulper or the Dread Squid; and a run that fought the
    -- gulper saves at the next wave as before.
    ["a boss save from the old eel's or squid's build resumes as the rework; a run past the gulper saves"] = function(t)
        for _, c in ipairs({ { 8, "gulper" }, { 12, "dreadsquid" } }) do
            local _, snap, kind = H.switched({ GULPER = false, DREAD = false }, toCheckpoint, c[1], "boss", c[1] + 1)
            t.ok(snap, "a checkpoint before the boss of wave " .. c[1])
            t.eq(kind, "boss")
            local b = assert(RunSave.load(snap, Game))
            Game.resumeCheckpoint(b, kind)
            t.eq(b.boss and b.boss.rig, require(c[2]), c[2])
            for tick = 1, 120 * 15 do step(b, tick) end
            t.ok(b.boss, "15 s into the fight")
        end
        local _, snap9, kind9 = toCheckpoint(9, "wave", 9)
        t.ok(snap9, "a checkpoint at wave 9, after the gulper")
        t.eq(kind9, "wave")
        t.ok(RunSave.load(snap9, Game), "and it loads")
    end,

    ["the state holds nothing a save could not keep"] = function(t)
        local g = toCheckpoint(5, nil, 5)
        local snap, why = RunSave.snapshot(g, "wave")
        t.ok(snap, "the whole run keeps: " .. tostring(why))
        g.bad = function() end
        local none, err = RunSave.snapshot(g, "wave")
        t.eq(none, nil, "a function refused")
        t.ok(tostring(err):find("state.bad", 1, true), "named: " .. tostring(err))
        g.bad = setmetatable({}, { __index = {} })
        none = RunSave.snapshot(g, "wave")
        t.eq(none, nil, "a foreign metatable refused")
    end,

    ["shared tables, cycles and the random generators keep their shape"] = function(t)
        local RNG = require("rng")
        local shared = { 1, 2, 3 }
        local s = { a = shared, b = shared, rng = RNG.new(42), x = 0.1 + 0.2, big = 2 ^ 53 + 0.5, neg = -1e-300,
            name = "with spaces; and: punctuation}{", flag = false, [7] = "seven" }
        s.self = s
        s.rng:random()
        local back = RunSave.load(assert(RunSave.snapshot(s, "wave")), Game)
        t.ok(back.a == back.b, "one table still")
        t.ok(back.self == back, "the cycle")
        t.eq(getmetatable(back.rng), RNG, "a generator again")
        t.eq(back.rng.state, s.rng.state)
        t.eq(back.rng:random(), s.rng:random(), "drawing the same next")
        t.eq(back.x, s.x, "a float exactly"); t.eq(back.big, s.big); t.eq(back.neg, s.neg)
        t.eq(back.name, s.name); t.eq(back.flag, false); t.eq(back[7], "seven")
    end,

    -- (Found by the frame benchmark, 2026-12-05: a Spitfin with Lure Gut was
    -- never saved, its lures' bites keyed by the fish they bit.)
    ["a table kept as a key comes back as the same table"] = function(t)
        local fish = { cx = 10, hp = 3 }
        local s = { aliens = { fish }, lures = { { bit = { [fish] = 4.5 } } } }
        local back = RunSave.load(assert(RunSave.snapshot(s, "wave")), Game)
        local k, v = next(back.lures[1].bit)
        t.ok(k == back.aliens[1], "the key is the fish itself")
        t.eq(v, 4.5)
        local lonely = { bit = { [{ cx = 1 }] = true } }
        local back2 = RunSave.load(assert(RunSave.snapshot(lonely, "wave")), Game)
        t.eq(next(back2.bit).cx, 1, "a key held nowhere else is kept whole")
        local _, err = RunSave.snapshot({ f = { [print] = 1 } }, "wave")
        t.ok(err and err:find("function key", 1, true), "a function key still refused: " .. tostring(err))
    end,

    ["a damaged or foreign file is refused, and never run"] = function(t)
        t.eq(RunSave.load("", Game), nil)
        t.eq(RunSave.load("os.exit(1)", Game), nil, "Lua is not read as Lua")
        local good = assert(RunSave.snapshot({ wave = 3 }, "wave"))
        t.eq(RunSave.load(good:sub(1, #good - 5), Game), nil, "cut short")
        local _, err = RunSave.load(good:gsub("version", "versioN", 1), Game)
        t.ok(err, "an unknown version: " .. tostring(err))
    end,

    ["a save this build can't read is kept aside, never deleted"] = function(t)
        for label, text in pairs({ older = foreign(RunSave.VERSION - 1), newer = foreign(RunSave.VERSION + 1),
            damaged = foreign(RunSave.VERSION):sub(1, 40), foreign = "not a run at all" }) do
            local d = disk({ [RunSave.FILE] = text })
            local status, name, why = RunSave.check(d, Game, "20261205-101500")
            t.eq(status, "aside", label)
            t.eq(name, "run-unreadable-20261205-101500.sav", label)
            t.eq(d.files[name], text, label .. ": kept whole")
            t.eq(d.files[RunSave.FILE], nil, label .. ": out of the way")
            t.ok(why, label .. ": why")
            t.eq(RunSave.check(d, Game, "20261205-101501"), "none", label .. ": said once")
        end
    end,

    ["a readable save stays where it is, and no save is no news"] = function(t)
        local text = foreign(RunSave.VERSION)
        local d = disk({ [RunSave.FILE] = text })
        t.eq(RunSave.check(d, Game, "s"), "ok")
        t.eq(d.files[RunSave.FILE], text)
        t.eq(RunSave.check(disk(), Game, "s"), "none")
    end,

    ["an earlier save kept aside is not written over"] = function(t)
        local d = disk({ [RunSave.FILE] = "second", ["run-unreadable-s.sav"] = "first" })
        local status, name = RunSave.check(d, Game, "s")
        t.eq(status, "aside"); t.eq(name, "run-unreadable-s-2.sav")
        t.eq(d.files["run-unreadable-s.sav"], "first")
        t.eq(d.files[name], "second")
    end,

    ["a save that cannot be copied or opened is left alone"] = function(t)
        for label, spoil in pairs({
            ["the copy is refused"] = function(d) d.write = function() return false end end,
            ["the copy comes out short"] = function(d) d.write = function(n, s) d.files[n] = s:sub(1, 2); return true end end,
            ["the old file will not go"] = function(d) d.remove = function() return false end end,
            ["it will not open"] = function(d) d.read = function() return nil, "locked" end end,
        }) do
            local d = disk({ [RunSave.FILE] = "unreadable" })
            spoil(d)
            t.eq(RunSave.check(d, Game, "s"), "stuck", label)
            t.eq(d.files[RunSave.FILE], "unreadable", label)
        end
    end,

    -- (A new profile's systems: the run keeps what it started with, whatever
    -- the profile has opened since.)
    ["a saved run keeps the systems it started with"] = function(t)
        local Milestones = require("milestones")
        local g = H.newPlayer(3)
        local b = assert(RunSave.load(assert(RunSave.snapshot(g, "wave", "test")), Game))
        b:setGates(nil)                                      -- (the profile has opened everything since)
        for _, s in ipairs(Milestones.SYSTEMS) do t.ok(not Game.opened(b, s), s .. " still closed") end
        b:start(5)
        for _, s in ipairs(Milestones.SYSTEMS) do t.ok(Game.opened(b, s), s .. " open in the next run") end
    end,
}
