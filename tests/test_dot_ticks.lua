-- W86: damage over time ticks you can see (the owner, 2026-12-08: "damage
-- over time effects like poison and bleed should tick more obviously"). The
-- game reports poison and bleed as ticks of their kind (dmgfeed.lua
-- DmgFeed.hit), on a fish and on a boss part; the finishing blow on a boss,
-- quiet too, is no tick. The drawing (fx_damage.lua) is read for its rules:
-- the family's colour, REDUCED MOTION, FADE YOUR EFFECTS NEAR YOU.
local H = love.filesystem.load("helpers.lua")()
local S = love.filesystem.load("source.lua")()
local Game = require("game")
local Boss = require("boss")
local Pool = require("pool")
local DmgFeed = require("dmgfeed")
local DT = H.DT

-- fn as in play: ticks gathered, the numbers in BIG HITS, the clock running
-- with the game; put back after.
local function live(fn)
    DmgFeed.clear()
    DmgFeed.mode, DmgFeed.live = "big", true
    local ok, err = xpcall(fn, debug.traceback)
    DmgFeed.clear()
    DmgFeed.mode, DmgFeed.live = "off", false
    assert(ok, err)
end

local function step(g, seconds)
    for _ = 1, math.floor(seconds / DT + 0.5) do
        g:update(DT, {})
        DmgFeed.update(DT)
    end
end

-- Every tick let out so far, by kind: { [kind] = { [target] = n } }.
local function drain()
    local out = { {}, {} }
    while true do
        local tg, kind = DmgFeed.nextTick()
        if tg == nil then return out end
        out[kind][tg] = (out[kind][tg] or 0) + 1
    end
end

local function started(items)
    local g = Game.new({ seed = 7 })
    g:keypressed("return")
    for _, id in ipairs(items or {}) do H.give(g, id) end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    g.fireCooldown = math.huge
    g:update(DT, {})
    return g
end

local function fish(g)
    local a = { type = "drone", hp = 1e6, maxHp = 1e6, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
        cx = 400, cy = 200, form = 1 }
    a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

-- A run at wave 4 with the part-built bloom up (test_boss_effects.lua's).
local function atBloom()
    local saved = Boss.ORDER
    Boss.ORDER = { "bloom", "shellwarden", "tidemother" }
    local ok, g = pcall(function()
        local g = H.startAtWave(4, 1)
        g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
        g:update(DT, {})
        g.waveTimer = 0
        g:update(DT, {})
        return g
    end)
    Boss.ORDER = saved
    if not ok then error(g, 0) end
    g.player.invulnerable = 999
    g.fireCooldown = math.huge
    g.boss.entering, g.boss.cy = 0, g.boss.targetY
    return g, g.boss
end

return {
    ["a poisoned fish ticks as poison, a bleeding fish as bleed, about twice a second"] = function(t)
        live(function()
            local g = started({ "rending_teeth" })
            local p, b = fish(g), fish(g)
            Game.poison(g, p)
            require("arsenal").onHit(g, b)
            drain()
            step(g, 2)
            local got = drain()
            t.ok((got[1][p] or 0) >= 3 and (got[1][p] or 0) <= 4, "poison: " .. tostring(got[1][p]) .. " ticks in 2 s")
            t.ok((got[2][b] or 0) >= 3 and (got[2][b] or 0) <= 4, "bleed: " .. tostring(got[2][b]) .. " ticks in 2 s")
            t.eq(got[2][p], nil, "the poisoned fish never ticks as bleed")
            t.eq(got[1][b], nil, "nor the bleeding one as poison")
            local kinds = {}
            for i = 1, DmgFeed.count() do if DmgFeed.tick[i] then kinds[DmgFeed.tick[i]] = true end end
            t.ok(kinds[1] and kinds[2], "both numbered in BIG HITS")
        end)
    end,

    ["a boss part's venom and bleed tick by kind; the finishing blow is no tick"] = function(t)
        live(function()
            local g, b = atBloom()
            Pool.take(g, "rending_teeth"); Game.applyUpgrades(g)
            local arm = b.parts.arm_l
            Game.partTarget(b, arm)
            Game.poison(g, arm)
            require("arsenal").onHit(g, arm)
            drain()
            step(g, 1.5)
            local got = drain()
            t.ok((got[1][arm] or 0) >= 2, "its venom ticks: " .. tostring(got[1][arm]))
            t.ok((got[2][arm] or 0) >= 2, "its bleed ticks: " .. tostring(got[2][arm]))
            DmgFeed.clear()
            DmgFeed.live = true
            Game.finishBoss(g)
            local core = drain()
            t.eq(next(core[1]), nil); t.eq(next(core[2]), nil)
            t.eq(DmgFeed.count(), 0, "no number for it")
        end)
    end,

    ["the drawing: family colours (the colour-blind palette's too), no motion with REDUCED MOTION, faded near you"] = function(t)
        local src = S.read("fx_damage.lua")
        t.ok(src:find("ui.TAG_COLOR[fx.DOT_FAMILY[kind]]", 1, true), "a tick's number in its family's colour (ui.TAG_COLOR, swapped by the setting)")
        t.ok(src:find('fx.DOT_FAMILY = { "VENOM", "BLOOD" }', 1, true), "poison Venom's, bleed Blood's")
        t.ok(src:find("local rise = motion and", 1, true), "no drift with REDUCED MOTION")
        t.ok(src:find("Clarity.fadeAt", src:find("function fx.dotPulse", 1, true), true), "the pulse thins near you")
        t.ok(src:find("fx.feelTicks()", src:find("function fx.feelBigHits", 1, true), true), "drained each frame")
        local enemies = S.read("fx_enemies.lua")
        t.ok(enemies:find("fx.dotPulse(a)", 1, true), "a fish's wash pulses")
        t.ok(S.read("fx_bosses.lua"):find("fx.dotPulse(part)", 1, true), "a part's too")
        t.ok(S.read("main.lua"):find("DmgFeed.mode, DmgFeed.live = app.settings.damageNumbers or DmgFeed.DEFAULT, true", 1, true),
            "only the game gathers ticks")
    end,
}
