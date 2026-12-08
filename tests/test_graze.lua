-- Close calls pay (W56; clarity.lua Clarity.GRAZE, game.lua Game.grazePass
-- and Game.grazed): an enemy shot swum close past untouched is a graze, each
-- shot once; out of the band, a hit, resting or untouchable after a hit is
-- not. A graze pays a little meat and part of a dash, capped by a wave and
-- spaced apart; every graze is in the run's log and the wave's pace record.
-- A dash past counts too, at half (W59); a dash through a shot does not.
local Game = require("game")
local Clarity = require("clarity")
local PaceLog = require("pacelog")
local H = love.filesystem.load("helpers.lua")()
local S = love.filesystem.load("source.lua")()
local DT = H.DT
local G = Clarity.GRAZE

local function ready(seed)
    local g = H.started(seed or 1, "spitfin")
    H.calm(g)
    g.aliens, g.bullets, g.budgetLeft = {}, {}, 99
    g.fireCooldown = math.huge
    g.player.invulnerable, g.player.dashSafe = 0, 0
    H.whole(g)
    g.player.y = 500                                -- (room to swim up and down)
    return g
end

-- A shot falling past the creature's right side, gap world px from its hurt
-- box (0 or less: straight onto it), while the creature swims up to meet it
-- (move: the input's moveY; 0 rests). Plays until the shot is well past.
local function pass(g, gap, move, setup)
    local hurt = Clarity.hurtBox(g)
    local b = { x = hurt.x + hurt.w + gap, y = hurt.y - 80, w = 9, h = 9, owner = "alien", vx = 0, vy = 900, from = "drone" }
    if gap <= 0 then b.x = hurt.x end
    g.bullets[#g.bullets + 1] = b
    local seen = {}
    for _ = 1, 30 do
        if setup then setup(g) end
        g:update(DT, { moveY = move or -1 })
        for _, e in ipairs(g.events) do seen[e.kind] = e end
        if g.mode ~= "playing" then break end
    end
    -- (swim back down where it was, for the next)
    g.player.y = 500
    return b, seen
end

local function grazes(g) return (g.run.grazes and g.run.grazes.n) or 0 end
local function paid(g) return (g.run.grazes and g.run.grazes.paid) or 0 end
local function dashed(g) return (g.run.grazes and g.run.grazes.dash) or 0 end

-- A real dash up past a shot hanging gap world px off the hurt box's side.
-- Plays until the dash and its slip are over and the creature is well past.
local function dashPast(g, gap, setup)
    g.player.y, g.dashCharges = 500, 1
    local hurt = Clarity.hurtBox(g)
    local b = { x = hurt.x + hurt.w + gap, y = hurt.y - 60, w = 9, h = 9, owner = "alien", vx = 0, vy = 0, from = "drone" }
    g.bullets = { b }
    local seen = {}
    for i = 1, 40 do
        if setup then setup(g) end
        g:update(DT, { moveY = -1, dash = i == 1 })
        for _, e in ipairs(g.events) do seen[e.kind] = e end
    end
    g.bullets, g.player.y = {}, 500
    return b, seen
end

local function eaten(g) return g.meat + g.meatCarry end
local function worth(g, meat) return meat * g.stats.meatMult * g.threatRules.meat * g.tideRules.meat end

return {
    ["a shot swum close past is a graze, once"] = function(t)
        local g = ready()
        local b, seen = pass(g, 8)
        t.eq(grazes(g), 1, "within the band, swimming")
        t.ok(seen.graze and seen.graze.paid, "its event, paid")
        t.eq(paid(g), 1, "and paid")
        t.ok(b.grazed, "the shot is spent")
        for _ = 1, 30 do g:update(DT, { moveY = 1 }) end
        t.eq(grazes(g), 1, "counted once, however long it stays")
    end,

    ["out of the band, a hit, resting or untouchable is no graze"] = function(t)
        local g = ready()
        pass(g, Clarity.grazePad(g) + 12)
        t.eq(grazes(g), 0, "too far")
        pass(g, 8, 0)
        t.eq(grazes(g), 0, "resting: sitting by a stream pays nothing")
        local life = H.life(g)
        pass(g, 0)
        t.ok(H.life(g) < life, "the shot hit")
        t.eq(grazes(g), 0, "a hit is no graze")
        local g2 = ready(2)
        pass(g2, 8, 0, function(x) x.player.dashSafe = 1 end)
        t.eq(grazes(g2), 0, "resting in a dash's slip: nothing either")
        local g3 = ready(3)
        pass(g3, 8, -1, function(x) x.player.invulnerable = 1 end)
        t.eq(grazes(g3), 0, "untouchable after a hit: no graze")
    end,

    -- (The owner, 2026-12-07: "Dashing counts too", at half.)
    ["a dash past a shot is a graze, paying half"] = function(t)
        local g = ready()
        local meat0 = eaten(g)
        local b, seen = dashPast(g, 8)
        t.eq(grazes(g), 1); t.eq(dashed(g), 1, "a dash graze"); t.eq(paid(g), 1)
        t.ok(seen.graze and seen.graze.dash and seen.graze.paid, "its event says so")
        t.near(eaten(g) - meat0, worth(g, G.MEAT * G.DASHING), 1e-9, "half the meat")
        t.ok(b.grazed, "the shot is spent")
        -- Half the dash back, exactly.
        local share = require("cardfx").refundShare(g)
        g.run.time = (g.run.time or 0) + 1
        g.dashRegen = { 50 }
        Game.grazed(g, b, Clarity.hurtBox(g), true)
        t.near(g.dashRegen[1], 50 - g.stats.dashCooldown * G.DASH * G.DASHING * share, 1e-9)
        -- The dash's slip, swimming on, is the dash's too.
        local g2 = ready(2)
        pass(g2, 8, -1, function(x) x.player.dashSafe = 1 end)
        t.eq(grazes(g2), 1); t.eq(dashed(g2), 1)
    end,

    ["a shot that goes through the hurt box in a dash is no graze, however fast"] = function(t)
        local g = ready()
        local hurt = Clarity.hurtBox(g)
        dashPast(g, -hurt.w / 2 - 4)                       -- (dead ahead)
        t.eq(grazes(g), 0, "a dodge, not a graze")
        -- Shots fast enough to be on one side of it one tick and the other
        -- side the next.
        for gap = 0, 70, 7 do
            local x = ready()
            local h = Clarity.hurtBox(x)
            x.bullets = { { x = h.x + 2, y = h.y - 20 - gap, w = 9, h = 9, owner = "alien", vx = 0, vy = 2600, from = "drone" } }
            for i = 1, 30 do x:update(DT, { moveY = -1, dash = i == 1 }) end
            t.eq(grazes(x), 0, "from " .. gap .. " px up")
        end
    end,

    ["a dash after a hit is no graze"] = function(t)
        local g = ready()
        dashPast(g, 8, function(x) x.player.invulnerable = 1 end)
        t.eq(grazes(g), 0)
    end,

    ["dash grazes share the gap and the wave's cap"] = function(t)
        local g = ready()
        local function rest() for _ = 1, math.ceil(G.GAP / DT) do g:update(DT, {}) end end
        for _ = 1, G.CAP - 1 do pass(g, 8); rest() end
        t.eq(paid(g), G.CAP - 1)
        dashPast(g, 8); rest()
        t.eq(paid(g), G.CAP, "the dash graze takes the last of them")
        dashPast(g, 8); rest()
        pass(g, 8)
        t.eq(paid(g), G.CAP, "and none after pays, either way")
        t.eq(grazes(g), G.CAP + 2); t.eq(dashed(g), 2, "all counted")
        -- Inside the gap of a swum one, a dash's is not paid.
        g.wave = g.wave + 1
        local hurt = Clarity.hurtBox(g)
        local shot = { x = hurt.x + hurt.w + 8, y = hurt.y, w = 9, h = 9 }
        rest()
        t.ok(Game.grazed(g, shot, hurt))
        t.ok(not Game.grazed(g, shot, hurt, true))
    end,

    ["a graze pays meat and part of a dash, spaced apart and capped by the wave"] = function(t)
        local g = ready()
        g.dashCharges, g.dashRegen = 0, { 50 }
        local meat0 = g.meat + g.meatCarry
        local _, seen = pass(g, 8)
        t.ok(g.meat + g.meatCarry > meat0, "meat")
        t.ok(g.dashRegen[1] < 50 - g.stats.dashCooldown * G.DASH * 0.5 - 30 * DT, "part of a dash back")
        t.eq(seen.refund, nil, "quietly: the graze is its own cue")
        for _ = 1, 40 do g:update(DT, {}) end
        -- Two at once: the second is counted, not paid (GAP).
        local hurt = Clarity.hurtBox(g)
        g.bullets[#g.bullets + 1] = { x = hurt.x + hurt.w + 6, y = hurt.y - 80, w = 9, h = 9, owner = "alien", vx = 0, vy = 900 }
        g.bullets[#g.bullets + 1] = { x = hurt.x - 15, y = hurt.y - 80, w = 9, h = 9, owner = "alien", vx = 0, vy = 900 }
        for _ = 1, 30 do g:update(DT, { moveY = -1 }) end
        t.eq(grazes(g), 3); t.eq(paid(g), 2, "one of the pair paid, the other inside the gap")
        -- The cap: many more, well spaced, pay CAP in all.
        for _ = 1, G.CAP + 3 do
            pass(g, 8)
            for _ = 1, math.ceil(G.GAP / DT) do g:update(DT, {}) end
        end
        t.eq(paid(g), G.CAP, "at most CAP a wave")
        t.eq(grazes(g), G.CAP + 6, "every one counted")
        t.ok(g.run.grazes.meat <= G.CAP * G.MEAT * 2, "the meat stays small")
        -- The next wave pays again.
        g.wave = g.wave + 1
        pass(g, 8)
        t.eq(paid(g), G.CAP + 1, "a new wave, a new cap")
    end,

    ["the logs: the run's counts, the wave's record, its CSV row and lastrun.txt"] = function(t)
        local g = ready()
        pass(g, 8)
        pass(g, Clarity.grazePad(g) - 3)
        t.eq(grazes(g), 2)
        t.eq(g.run.hits.counts.graze, 2, "logHit's outcome")
        t.eq(g.run.hits.causes["shot:drone"], nil, "a graze reached nothing")
        local w = g.run.paceCur
        t.ok(w, "a wave record")
        t.eq(w.grazes, 2, "the wave's record")
        t.eq(w.layers, 0, "not a hit taken"); t.eq(w.passes, 0, "nor a pass")
        t.eq(PaceLog.COLUMNS[#PaceLog.COLUMNS - 1], "grazes")
        t.eq(PaceLog.COLUMNS[#PaceLog.COLUMNS], "dashGrazes", "appended last")
        local meta = { date = "2026-12-07 10:00", build = "dev", seed = 1, creature = "spitfin", threat = 0 }
        local back = PaceLog.parse(PaceLog.header() .. "\n" .. PaceLog.waveRows(g.run, meta)[1])
        t.eq(back[1].grazes, 2, "the CSV row")
        t.ok(PaceLog.table(g.run)[2]:find("grazes", 1, true), "lastrun.txt's wave table")
        t.ok(S.read("ui_summary.lua"):find("line(PaceLog.grazeLine(run))", 1, true), "lastrun.txt's line")
        t.ok(PaceLog.grazeLine(g.run):find("Close calls: 2 grazes (0 dashing), ", 1, true), PaceLog.grazeLine(g.run))
        dashPast(g, 8)
        t.eq(w.grazes, 3, "a dash graze is a graze"); t.eq(w.dashGrazes, 1, "and counted apart")
        t.eq(g.run.hits.counts["dashgraze"], 1)
        t.ok(PaceLog.grazeLine(g.run):find("3 grazes (1 dashing)", 1, true), PaceLog.grazeLine(g.run))
        back = PaceLog.parse(PaceLog.header() .. "\n" .. PaceLog.waveRows(g.run, meta)[1])
        t.eq(back[1].dashGrazes, 1, "its CSV cell")
        -- a file begun before the column keeps its header; new rows still name it
        local short = PaceLog.header():gsub(",dashGrazes$", "")
        back = PaceLog.parse(short .. "\n" .. PaceLog.waveRows(g.run, meta)[1])
        t.eq(back[1].dashGrazes, 1)
        -- an old row without the column still reads
        local old = PaceLog.parse("date,wave,grazes\n2026-12-07,1,")
        t.eq(old[1].grazes, "")
    end,

    ["the first paid graze shows its tip"] = function(t)
        local Tips = require("tips")
        t.ok(Tips.DEFS.graze and Tips.DEFS.graze.mode == "playing")
        local ev = S.read("fx_events.lua")
        local at = ev:find('elseif kind == "graze" then', 1, true)
        t.ok(at and ev:find('ui.tip("graze")', at, true), "fx_events shows it")
        t.ok(ev:find('Sound.play("closedodge", 1.35, fx.panX(x), 0.25)', at, true), "at a quarter of the close dodge's level")
    end,
}
