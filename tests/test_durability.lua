-- Sturdier fish and the dash bite (the user, 2026-11-29: "We need enemies to
-- just be overall more durable... most enemies are 1 hp. We also might've
-- made chain dashing too strong"). A bite wounds rather than kills: it takes
-- BITE x damage, once a fish per dash.
local Game = require("game")
local Elites = require("elites")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A started run in a quiet scene, the creature untouchable.
local function quiet()
    local g = Game.new({ seed = 7 })
    g:keypressed("return")
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    g.fireCooldown = math.huge
    return g
end

-- A still fish of kind with hp, just ahead of the creature along +x.
local function ahead(g, hp, kind)
    local p = g.player
    local a = { type = kind or "drone", hp = hp, maxHp = hp, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
        cx = p.x + p.w / 2 + 70, cy = p.y + p.h / 2, form = 1 }
    a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

local function dashRight(g)
    g.player.dashSafe = 0
    g:update(DT, { moveX = 1, dash = true })
    H.run(g, Game.DASH_TIME + DT)
end

return {
    -- The user, 2026-11-30: "Enemies should have slowly scaling health at
    -- each level as well."
    ["fish grow a little sturdier every wave; the small brood keeps its one hit"] = function(t)
        local Waves = require("waves")
        local last = 0
        for n = 1, 16 do
            local k = Waves.hpScale(n)
            t.ok(k > last, "wave " .. n .. " sturdier than the last")
            last = k
        end
        t.eq(Waves.hpScale(1), 1, "wave 1 as drawn")
        local g = H.startAtWave(7)
        local drone, fry
        for _, a in ipairs(g.aliens) do if a.type == "drone" then drone = a; break end end
        t.near(drone.hp, Game.ENEMY_TYPES.drone.hp * Game.FORM_HP[drone.form] * Waves.hpScale(7), 1e-9)
        local Swarm = require("swarm")
        fry = Swarm.newEnemy(g, "fry", nil)
        t.eq(fry.hp, Game.ENEMY_TYPES.fry.hp * Game.FORM_HP[fry.form], "a fry is not grown")
    end,

    ["no fish but the small brood dies to one plain hit"] = function(t)
        for kind, def in pairs(Game.ENEMY_TYPES) do
            if kind ~= "fry" and kind ~= "parasite" then
                t.ok(def.hp >= 2, kind .. " takes more than one hit (" .. def.hp .. ")")
            end
        end
    end,

    ["a dash bite kills a young school fish in one"] = function(t)
        local g = quiet()
        local a = ahead(g, Game.ENEMY_TYPES.drone.hp)
        dashRight(g)
        t.ok(not H.contains(g.aliens, a), "eaten")
        t.eq(g.run.bites, 1)
    end,

    ["a dash bite wounds a sturdy fish, once a dash"] = function(t)
        local g = quiet()
        local a = ahead(g, 20)
        dashRight(g)
        t.ok(H.contains(g.aliens, a), "it lives")
        t.near(a.hp, 20 - Game.BITE_DAMAGE * g.stats.damage, 1e-9, "one bite, however long the dash touched it")
        t.eq(g.run.bites, 0, "a wound is not a bite kill")
    end,

    ["an Armoured elite is still killed outright by a bite"] = function(t)
        local g = quiet()
        local a = ahead(g, 20)
        Elites.apply(a, "armoured")
        dashRight(g)
        t.ok(not H.contains(g.aliens, a), "a bite cracks the crust")
    end,
}
