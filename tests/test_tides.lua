-- Phase 6: the tide chosen before each wave (tides.lua): Calm Waters, or a
-- riskier tide that pays more.
local Game = require("game")
local Tides = require("tides")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A run at the tide screen before wave n + 1 (n >= 1), the offer forced.
local function atTide(n, risky)
    local g = H.startAtWave(n)
    g.mode, g.levelsBanked, g.bossPickDue = "draft", 0, false
    g.draft = { kind = "trophy", offers = {} }
    g:draftSkip()
    if risky then g.tideOffer = { "calm", risky } end
    return g
end

local function elites(g)
    local n = 0
    for _, a in ipairs(g.aliens) do if a.elite then n = n + 1 end end
    return n
end

return {
    ["after the picks comes the tide: Calm Waters and one riskier"] = function(t)
        local g = atTide(1)
        t.eq(g.mode, "tide")
        t.eq(g.tideOffer[1], "calm", "calm is always offered first")
        local found = false
        for _, id in ipairs(Tides.RISKY) do if g.tideOffer[2] == id then found = true end end
        t.ok(found, "then a risky tide (" .. tostring(g.tideOffer[2]) .. ")")
        local x = g.player.x
        H.run(g, 0.5, { moveX = 1 })
        t.eq(g.mode, "tide"); t.eq(g.player.x, x, "the world waits for the choice")
        t.ok(g:chooseTide(1)); t.eq(g.mode, "playing"); t.eq(g.wave, 2); t.eq(g.tide, "calm")
        t.eq(g:chooseTide(1), false, "not mid-wave")
    end,

    ["Blood Tide: two more elites, more growth from meat"] = function(t)
        local g = atTide(3, "blood")
        g:chooseTide(2)
        t.eq(g.wave, 4); t.eq(g.tide, "blood")
        t.eq(elites(g), 1 + 2, "the wave's one, plus two")
        local calm = atTide(3, "blood")
        calm:chooseTide(1)
        t.eq(elites(calm), 1)
        local function growth(game)
            game.pickups = {}
            for _ = 1, 10 do game.pickups[#game.pickups + 1] = H.meatOnPlayer(game) end
            game.meat, game.meatCarry = 0, 0
            game:update(DT, {})
            return game.meat + game.meatCarry
        end
        t.near(growth(g) / growth(calm), 1.5, 1e-9)
    end,

    ["Riptide: a reroll, then surges that push you and the shots, warned first"] = function(t)
        local g = atTide(1, "riptide")
        local rerolls = g.rerolls
        g:chooseTide(2)
        t.eq(g.rerolls, rerolls + 1, "a reroll")
        H.calm(g)
        g.fireCooldown = math.huge
        g.player.invulnerable = 999
        local C = Tides.CURRENT
        local warned = false
        for _ = 1, math.floor((C.gap[2] + 1) / DT) do
            g:update(DT, {})
            g.player.invulnerable = 999
            if H.hasEvent(g, "currentwarn") then warned = true end
            if g.current.phase == "flow" then break end
        end
        t.ok(warned, "a warning before the surge")
        t.eq(g.current.phase, "flow")
        local dir = g.current.dir
        local p = g.player
        p.x = g.world.w / 2
        local shot = { x = 300, y = 300, w = 9, h = 9, owner = "alien", vx = 0, vy = 0 }
        local glob = { x = 500, y = 300, w = 8, h = 8, owner = "player", vx = 0, vy = 0, damage = 1 }
        g.bullets = { shot, glob }
        local x0 = p.x
        H.run(g, 1.0)
        t.near(p.x - x0, dir * C.push, 3, "the creature drifts with it")
        t.near(shot.x - 300, dir * C.push, 3, "so do the enemy shots")
        t.eq(glob.x, 500, "the creature's own globs hold their line")
        H.run(g, C.flow)
        t.eq(g.current.phase, "calm", "and the surge passes")
    end,

    ["a tide lasts its wave"] = function(t)
        local g = atTide(1, "dark")
        g:chooseTide(2)
        t.eq(g.tide, "dark"); t.ok(g.tideRules.dark)
        g.mode, g.levelsBanked, g.bossPickDue = "draft", 0, false
        g.draft = { kind = "trophy", offers = {} }
        g:draftSkip()
        t.eq(g.mode, "tide", "the next wave asks again")
        g:chooseTide(1)
        t.eq(g.tide, "calm"); t.eq(g.tideRules.dark, false); t.eq(g.tideRules.meat, 1)
    end,

    ["every tide says its danger and its reward"] = function(t)
        for id, def in pairs(Tides.DEFS) do
            t.ok(#def.name > 0 and #def.danger > 0 and #def.reward > 0, id)
            local r = Tides.rules(id)
            t.ok(r.meat >= 1, id .. ": never less growth")
        end
    end,
}
