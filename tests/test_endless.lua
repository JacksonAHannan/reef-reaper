-- Endless (the content pass, 2026-11-29): a won run can dive deeper, past
-- wave Game.LAST_WAVE until it dies; the bosses come round again, grown with
-- the depth; the win stays banked and the deeper waves are their own record.
local Game = require("game")
local Waves = require("waves")
local Save = require("save")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A run that has just won.
local function won(items)
    local g = H.startAtWave(Game.LAST_WAVE)
    for _, id in ipairs(items or {}) do H.give(g, id) end     -- (a pick: before the win)
    g.mode = "victory"
    g.run.result = "won"
    g.levelsBanked, g.bossPickDue = 0, false
    return g
end

-- Through any picks and the tide, to the next wave.
local function onward(g)
    for _ = 1, 20 do
        if g.mode == "playing" then return g end
        if g.mode == "draft" then g:draftSkip()
        elseif g.mode == "shop" then g:shopLeave()
        elseif g.mode == "tide" then g:chooseTide(1)
        else g:update(DT, {}) end
    end
    return g
end

return {
    ["a won run dives deeper into wave 13, everything held"] = function(t)
        local g = won({ "bitter_bile" })
        t.ok(g:diveDeeper(), "it dives")
        t.ok(g.endless)
        t.ok(not g:diveDeeper(), "only once")
        onward(g)
        t.eq(g.mode, "playing")
        t.eq(g.wave, Game.LAST_WAVE + 1)
        t.ok(g.items.bitter_bile, "its items come along")
        t.eq(g.run.result, "won", "the win stands")
    end,

    ["only a won run can dive"] = function(t)
        local g = H.started(1)
        t.ok(not g:diveDeeper(), "not mid-run")
        g.mode = "gameover"
        t.ok(not g:diveDeeper(), "not after a death")
    end,

    ["an endless clear goes on to the next wave, never to victory"] = function(t)
        local g = won()
        g:diveDeeper()
        onward(g)
        g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
        g:update(DT, {})
        t.eq(g.mode, "waveclear")
        g.waveTimer = 0
        g:update(DT, {})
        t.ok(g.mode ~= "victory", "no second victory (" .. g.mode .. ")")
    end,

    ["the bosses come round again, grown with the depth"] = function(t)
        local kind, grow = Game.endlessBoss(16)
        t.eq(kind, require("boss").ORDER[1]); t.near(grow, 4, 1e-9)
        kind, grow = Game.endlessBoss(20)
        t.eq(kind, require("boss").ORDER[2]); t.near(grow, 2.5, 1e-9)
        kind, grow = Game.endlessBoss(24)
        t.eq(kind, require("boss").ORDER[3]); t.near(grow, 2, 1e-9)
        kind, grow = Game.endlessBoss(28)
        t.eq(kind, require("boss").ORDER[1]); t.near(grow, 7, 1e-9)
    end,

    ["past wave 12 the shadow crosses every other wave and gapes every fourth"] = function(t)
        t.ok(not Waves.build(13).shadow, "not on 13")
        t.ok(Waves.build(14).shadow and not Waves.build(14).gape, "crossing on 14")
        t.ok(Waves.build(16).shadow and Waves.build(16).gape, "gaping on 16")
        t.ok(Waves.build(20).budget > Waves.build(12).budget, "and the waves keep growing")
    end,

    ["an endless dive's end pays for every wave past the last, and keeps the deepest"] = function(t)
        local p = Save.defaults()
        local run = { endlessFrom = 12, wavesCleared = 15 }
        local earned, record = Save.recordEndless(p, run, 16, 1)
        t.eq(earned, 3 * Save.ENDLESS_PEARLS)
        t.ok(record)
        t.eq(p.best.endless, 16)
        local _, again = Save.recordEndless(p, { endlessFrom = 12, wavesCleared = 13 }, 14, 1)
        t.ok(not again, "a shallower dive is no record")
        t.eq(p.best.endless, 16)
    end,
}
