-- The cause of death (design review, 2026-11-30: "Text, killing hit only"):
-- every hit carries what landed it (hurtPlayer's cause), a death keeps it on
-- the run, the summary reads it after DEVOURED, and the bot's CSV logs it.
local Game = require("game")
local Boss = require("boss")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A run at wave n with the boss arrived (as test_boss.lua's atBoss).
-- (order: the boss list to fight from; the depth's own by default.)
local function atBoss(n, order)
    local saved = Boss.ORDER
    if order then Boss.ORDER = order end
    local g = H.startAtWave(n)
    g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
    g:update(DT, {})                          -- the wave ends
    g.waveTimer = 0
    g:update(DT, {})                          -- the boss arrives
    Boss.ORDER = saved
    g.player.invulnerable = 999
    g.boss.entering, g.boss.cy = 0, g.boss.targetY
    return g
end

return {
    ["every fish type has a name a player reads"] = function(t)
        for id in pairs(Game.ENEMY_TYPES) do
            t.ok(require("lang").has("fish." .. id .. ".name") and #Game.fishName(id) > 0, id .. " has a name")
        end
    end,

    -- (The fish built around the dash and their hazards, 2026-12-04.)
    ["tonight's fish and hazards read as what they did"] = function(t)
        t.eq(Game.causeText({ kind = "shot", who = "vent", move = "eruption" }), "a scalding vent's eruption")
        t.eq(Game.causeText({ kind = "shot", who = "eray", move = "current" }), "an Electric Ray's current")
        t.eq(Game.causeText({ kind = "shot", who = "chainjelly", move = "current" }), "a Chain Jelly's current")
        t.eq(Game.causeText({ kind = "ram", who = "latcher", move = "bite" }), "a Latcher's bite")
        t.eq(Game.causeText({ kind = "ram", who = "coiler" }), "a Coiler's coil")
        t.eq(Game.causeText({ kind = "ram", who = "lanternfish", champ = "tyrant" }), "the Lantern Tyrant's bulk")
        t.eq(Game.causeText({ kind = "ram", who = "coiler", champ = "greatcoiler" }), "the Great Coiler's bulk")
    end,

    -- (Localisation: a cause is a phrase from lang/en.lua "cause.*"; English reads as it always did.)
    ["causes read as before, a word for every boss pattern, and follow the language"] = function(t)
        local Lang = require("lang")
        t.eq(Game.causeText({ kind = "boss", who = "bloom", move = "spiral" }), "the Bloom Matriarch's spiral")
        t.eq(Game.causeText({ kind = "boss", who = "bloom", move = "touch" }), "the Bloom Matriarch's bulk")
        t.eq(Game.causeText({ kind = "boss", who = "tidemother", move = "dive" }), "the Tidemother's rise")
        t.eq(Game.causeText({ kind = "boss", who = "eel", move = "second jaw" }), "the " .. Boss.name("eel") .. "'s second jaw")
        t.eq(Game.causeText({ kind = "boss", who = "bloom" }), "the Bloom Matriarch's shot")
        t.eq(Game.causeText({ kind = "boss", who = "nobody", move = "newmove" }), "the boss's newmove", "an id with no word reads as itself")
        t.eq(Game.causeText({ kind = "shot", who = "bombardier", move = "reflect" }), "a Bombardier's shell, turning your spit back")
        t.eq(Game.causeText({ kind = "shot", who = "bombardier", move = "pellet" }), "a Bombardier's shot")
        t.eq(Game.causeText({ kind = "shot", who = "spineburr" }), "a Spineburr's spines")
        t.eq(Game.causeText({ kind = "shot", who = "nobody" }), "a stray shot")
        t.eq(Game.causeText({ kind = "ram", who = "diver" }), "a Comb Jelly's ram")
        t.eq(Game.causeText({ kind = "cloud" }), "a Venomous elite's dying cloud")
        t.eq(Game.causeText({ kind = "gape" }), "the leviathan's jaws")
        t.eq(Game.causeText({ kind = "ram", who = "x", champ = "nobody" }), "a champion's bulk")
        -- every pattern a boss fires has its word (a new one needs a "cause.move.<id>")
        for id, def in pairs(Boss.DEFS) do
            for _, phase in ipairs(def.core or {}) do
                for _, m in ipairs(phase.moves) do
                    t.ok(Lang.has("cause.move." .. m.kind), id .. "'s " .. m.kind .. " has a word")
                end
            end
        end
        for _, id in ipairs({ "swallow", "digest", "touch", "dive", "reflect", "lash", "grab", "jet", "spin", "stab", "curtain", "sweep",
            "slam", "lunge", "second_jaw", "spear", "ball", "beak", "clubs", "engulf", "gaze", "scoop", "overcharge", "alarm",
            "volley", "inklanes", "beams", "sting", "coil", "bite2", "lurev", "slam3", "gulp",
            "arm", "arms", "embrace", "knot" }) do
            t.ok(Lang.has("cause.move." .. id), id .. " has a word")
        end
        Lang.setLanguage("qps")
        local pseudo = Game.causeText({ kind = "boss", who = "bloom", move = "spiral" })
        Lang.setLanguage("en")
        t.ok(pseudo:sub(1, 1) == "[" and pseudo ~= "the Bloom Matriarch's spiral", "the pseudo-language reaches a cause")
    end,

    ["a ram that kills is the run's cause: a Comb Jelly's ram"] = function(t)
        local g = H.started(1)
        local a = H.settle(g)[1]
        a.type = "diver"
        local p = g.player
        H.lastHit(g)
        a.state, a.wps, a.wp, a.speed = "diving", { { p.x, 900 } }, 1, 100
        a.cx, a.cy = p.x + p.w / 2, p.y + p.h / 2
        a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
        g:update(DT, {})
        t.eq(g.mode, "gameover")
        t.eq(g.run.cause.kind, "ram"); t.eq(g.run.cause.who, "diver")
        t.eq(Game.causeText(g.run.cause), "a Comb Jelly's ram")
        t.eq(Game.causeCode(g.run.cause), "ram:diver")
    end,

    ["a hit that only hurts is remembered, not yet a cause"] = function(t)
        local g = H.started(1)
        H.calm(g)
        g.hp, g.chitin = 50, 0
        local p = g.player
        g.bullets[#g.bullets + 1] = { x = p.x, y = p.y, w = 9, h = 9, owner = "alien", vx = 0, vy = 0,
            kind = "bolt", from = "sniper" }
        g:update(DT, {})
        t.eq(g.mode, "playing"); t.ok(g.hp < 50 and g.hp > 0, "hurt, alive")
        t.eq(Game.causeText(g.lastHit), "a Loosejaw's bolt")
        t.eq(g.run.cause, nil, "the run has no cause while it lives")
    end,

    ["the fish's own shots carry who fired them"] = function(t)
        local g = H.startAtWave(6, 3)
        g.player.invulnerable = 999
        local seen, untagged = 0, 0
        for _ = 1, 40 do
            H.run(g, 0.5)
            for _, b in ipairs(g.bullets) do
                if b.owner == "alien" then
                    seen = seen + 1
                    if not (b.from and Game.ENEMY_TYPES[b.from]) then untagged = untagged + 1 end
                end
            end
        end
        t.ok(seen > 0, "the fish fired (" .. seen .. " shots seen)")
        t.eq(untagged, 0, "every fish shot names its fish")
    end,

    ["a boss's shots carry the boss and its move"] = function(t)
        local g = atBoss(4)
        local seen, bad = 0, 0
        for _ = 1, 30 do
            H.run(g, 0.5)
            for _, b in ipairs(g.bullets) do
                if b.owner == "alien" then
                    seen = seen + 1
                    if b.from ~= "boss" or b.bossKind ~= g.boss.kind or type(b.move) ~= "string" then bad = bad + 1 end
                end
            end
        end
        t.ok(seen > 0, "the boss fired (" .. seen .. " shots seen)")
        t.eq(bad, 0, "every boss shot names the boss and its move")
    end,

    ["a boss's shot or body reads as the boss's move"] = function(t)
        t.eq(Game.causeText({ kind = "boss", who = "bloom", move = "spiral" }), "the Bloom Matriarch's spiral")
        t.eq(Game.causeText({ kind = "boss", who = "shellwarden", move = "touch" }), "the Shellwarden's bulk")
        t.eq(Game.causeText({ kind = "boss", who = "tidemother", move = "dive" }), "the Tidemother's rise")
        t.eq(Game.causeCode({ kind = "boss", who = "bloom", move = "spiral" }), "boss:bloom/spiral")
    end,

    ["touching a charging boss is the charge"] = function(t)
        local g = atBoss(4, { "bloom", "shellwarden", "tidemother" })      -- (a part boss's charge)
        g.player.invulnerable, g.player.dashSafe = 0, 0
        H.lastHit(g)
        local p, b = g.player, g.boss
        b.lunge = { kind = "charge", t = 0, stage = "tell", tell = 10, burst = 8, speed = 1,
            x0 = b.cx, y0 = b.cy, x1 = b.cx, y1 = b.cy }       -- still telling: it holds where it is
        p.x, p.y = b.cx - p.w / 2, b.cy - p.h / 2
        g.bullets = {}
        g:update(DT, {})
        t.eq(g.mode, "gameover")
        t.eq(Game.causeText(g.run.cause), "the Bloom Matriarch's charge")
    end,

    ["hazards and unknown shots still read"] = function(t)
        t.eq(Game.causeText({ kind = "cloud", who = "venom" }), "a Venomous elite's dying cloud")
        t.eq(Game.causeText({ kind = "gape" }), "the leviathan's jaws")
        t.eq(Game.causeText({ kind = "shot" }), "a stray shot")
        t.eq(Game.causeText({ kind = "ram", who = "riftworm" }), "a Riftworm's strike")
        t.eq(Game.causeText(nil), nil)
        t.eq(Game.causeCode(nil), "")
    end,
}
