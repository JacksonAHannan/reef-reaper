-- Reef Reaper -- the lab's pace step (`lovec lab pace`; the owner, 2026-12-05:
-- waves of 60-75 s for a median build, set by a budget table by wave,
-- waves.lua Waves.BUDGET_BY_WAVE, "so refitting after creature changes is
-- one step"). Each creature with the ladder's build (its cards at the wave,
-- its levels' stat buffs) plays whole waves of the real game: the swarm,
-- its pulses, refills, dives and stragglers, the champions.
--
-- Deterministic, not bot play (the bot is for bugs only): a fixed seed and a
-- fixed script, untouchable.
--   * The spit fires on its own, auto-aimed, as in the game.
--   * It swims to a place HOLD of its dash below the nearest fish in the
--     water (the Anglerfish inside its glow) and dashes at that fish every
--     DASH_EVERY s when it is within reach (a creature whose dash is its
--     weapon, the Harpoon Eel: whenever a charge is ready).
--   * It uses the Jaw whenever it has a charge.
-- Measured per wave: its length (the start to the clear), the seconds after
-- its last fish set out (pacelog.lua's tail), the kills, the longest kill
-- chain, the play time (the run's clock, the clear included: a win's time is
-- this and the bosses'), and the meat the wave brought (the clear's pull
-- included) over the wave's level cost: the levels it is worth. (Kills, chain
-- and play time are what the count thresholds of milestones.lua and
-- achievements.lua are set from.)
--
-- At a Threat level (threat, the 4th word of the command: P.THREAT, 5, by
-- default): the base game's fish are 0.70 of the wave table's at Threat 0,
-- rising to 1.00 at Threat 5 (threat.lua Threat.fishFactor; the owner,
-- 2026-12-06), so the table is the Threat 5 numbers and the fit is made there.

local P = {}

P.DT = 1 / 120
P.THREAT = 5                                     -- (the table's own numbers: the fish factor is 1)
P.CAP = 400
P.HOLD, P.HOLD_AURA = 0.8, 0.7
P.DASH_EVERY, P.DASH_WEAPON = 1.2, 0.35

local NOT_SOLID = { queued = true, warping = true, burst = true, rifttell = true, lurking = true }

-- A run at the start of wave w (plain: no theme) with build { cards, buffs, levels }.
-- build.tree: Workshop levels for the creature's tree (lab/ladder.lua
-- L.PACE_TREES; sig_a and sig_b its first two signature items).
local function start(creature, w, build, seed, threat)
    local Game, Pool, StatBuffs, Cards, Waves = require("game"), require("pool"), require("statbuffs"),
        require("cards"), require("waves")
    local g = Game.new({ seed = seed })
    g:setCreature(creature)
    g:setThreat(threat or P.THREAT)
    if build.tree then
        local sig, levels = require("workshop").SIGNATURE[creature], {}
        for id, n in pairs(build.tree) do
            levels[(id == "sig_a" and sig[1]) or (id == "sig_b" and sig[2]) or id] = n
        end
        g:setTrees({ [creature] = levels })
    end
    g:keypressed("return")
    g.mode, g.wave, g.bullets = "draft", w - 1, {}
    g.levelsBanked, g.bossPickDue = 0, false
    for _, c in ipairs(build.cards or {}) do
        local id, tier = c[1], c[2] or 1
        if Cards.DEFS[id] and Cards.forCreature(id, creature) then
            Pool.take(g, id)
            for _ = 2, tier do Pool.upgrade(g, id) end
        end
    end
    for kind, n in pairs(build.buffs or {}) do
        for _ = 1, n do StatBuffs.take(g, kind, Waves.sector(w)) end
    end
    g.level = 1 + (build.levels or 0)
    Game.applyUpgrades(g)
    g.run.themes, g.run.themeAlts = {}, {}
    g.draft = { kind = "trophy", offers = {} }
    g:draftSkip()
    for _ = 1, 20 do
        if g.mode == "shop" then g:shopLeave() end
        if g.mode == "draft" and g.draft and g.draft.fromShop then g:draftPick(1) end
        if g.mode == "tide" then g:chooseTide(1) end
        if g.mode == "playing" then break end
    end
    assert(g.mode == "playing", "pace: the wave did not start (" .. tostring(g.mode) .. ")")
    g.shields = g.stats.shieldMax
    return g
end

-- One wave. Returns { time, cleared, tail, kills, chain, play, meat, levels }.
function P.wave(creature, w, build, seed, threat)
    local Game, Creatures = require("game"), require("creatures")
    threat = threat or P.THREAT
    local g = start(creature, w, build, seed, threat)
    local p, W = g.player, g.world
    local def = Creatures.get(creature)
    local every = (def.weapon == "none" and not def.aura and not def.jawWeapon) and P.DASH_WEAPON or P.DASH_EVERY
    local hold = P.HOLD * g.stats.dashDistance
    if creature == "anglerfish" then hold = math.min(hold, P.HOLD_AURA * Game.auraReach(g)) end
    local t, dashT, tail = 0, 0, 0
    local kills0, meat0, play0 = g.run.kills or 0, g.meat or 0, g.run.time or 0
    while g.mode == "playing" and t < P.CAP do
        p.invulnerable = 1e9
        if (g.shields or 0) <= 0 then g.shields = g.stats.shieldMax end
        local cx, cy = p.x + p.w / 2, p.y + p.h / 2
        local target, best = nil, math.huge
        for _, a in ipairs(g.aliens) do
            if not a.dead and a.hp > 0 and not NOT_SOLID[a.state]
               and a.cx >= 0 and a.cx <= W.w and a.cy >= W.top and a.cy <= W.h then
                local d = (a.cx - cx) ^ 2 + (a.cy - cy) ^ 2
                if d < best then target, best = a, d end
            end
        end
        local input = {}
        dashT = dashT - P.DT
        if target then
            if dashT <= 0 and (g.dashCharges or 0) >= 1 and best <= (1.1 * g.stats.dashDistance) ^ 2 then
                local dx, dy = target.cx - cx, target.cy - cy
                local d = math.max(1e-6, math.sqrt(dx * dx + dy * dy))
                input.moveX, input.moveY, input.dash = dx / d, dy / d, true
                dashT = every
            elseif (p.dashTimer or 0) <= 0 then
                local hy = math.max(W.ceiling + p.h / 2, math.min(W.zoneBottom - p.h / 2, target.cy + hold))
                local dx, dy = target.cx - cx, hy - cy
                local d = math.sqrt(dx * dx + dy * dy)
                if d > 6 then input.moveX, input.moveY = dx / d, dy / d end
            end
            if (g.bombCharges or 0) >= 1 then input.bomb = true end
        end
        if (g.budgetLeft or 0) <= 0 then tail = tail + P.DT end
        g:update(P.DT, input)
        t = t + P.DT
    end
    local cleared = g.mode ~= "playing"
    local kills = (g.run.kills or 0) - kills0
    -- The meat phase: the last pieces come in before the shop.
    for _ = 1, math.floor(3 / P.DT) do
        if g.mode ~= "waveclear" then break end
        g:update(P.DT, {})
    end
    local meat = (g.meat or 0) - meat0
    return { time = t, cleared = cleared, tail = tail, kills = kills, meat = meat,
        chain = g.run.bestChain or 0, play = (g.run.time or 0) - play0,
        levels = meat / Game.levelNeed(1, w, threat) }
end

return P
