-- The cards' effects on a boss (the owner's picks, 2026-12-07, on
-- research/effects-vs-bosses.md): the "hits on X" payoffs count a boss part
-- (CardFx.partHitMul), the dash bite's riders land on a boss (CardFx.partBit),
-- a boss counts as kills for the kill cards (Game.bossKills), bleed sticks to
-- a part, and the cards' own venom and corrode reach a part
-- (CardFx.partOnHit). Paralysis, ink and turn stay off; executes unchanged.
local Game = require("game")
local Boss = require("boss")
local CardFx = require("cardfx")
local Marks = require("marks")
local Pool = require("pool")
local Traits = require("traits")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A run at wave 4 with the part-built bloom up (arms guard its core), after
-- its entrance, with no fish and no spit of its own.
local function atBloom(creature)
    local saved = Boss.ORDER
    Boss.ORDER = { "bloom", "shellwarden", "tidemother" }
    local ok, g = pcall(function()
        local g = H.startAtWave(4, 1, creature)
        g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
        g:update(DT, {})                          -- the wave ends
        g.waveTimer = 0
        g:update(DT, {})                          -- the boss arrives
        return g
    end)
    Boss.ORDER = saved
    if not ok then error(g, 0) end
    g.player.invulnerable = 999
    g.fireCooldown = math.huge
    local b = g.boss
    b.entering, b.cy = 0, b.targetY
    return g, b
end

local function grow(g, id, tier)
    Pool.take(g, id)
    for _ = 2, tier or 1 do Pool.upgrade(g, id) end
    Game.applyUpgrades(g)
end

-- A still glob of damage on part's centre, resolved in one tick; what it
-- took from the part.
local function globOn(g, part, damage)
    local x, y, w, h = Boss.box(g.boss, part)
    local hp = part.hp
    g.bullets[#g.bullets + 1] = { x = x + w / 2 - 4, y = y + h / 2 - 4, w = 8, h = 8, owner = "player",
        vx = 0, vy = 0, damage = damage or 1 }
    g:update(DT, {})
    return hp - part.hp
end

-- A dash bite on part (game.lua biteBoss, key "dash"), for amount.
local function dashBite(g, part, amount)
    g.bossBiteAt = {}
    local x, y, w, h = Boss.box(g.boss, part)
    return Traits.api().biteBoss(g, x + w / 2 - 2, y + h / 2 - 2, 4, 4, amount or 1, "dash")
end

local function payoff(g, part)
    return CardFx.partHitMul(g, g.boss, Game.partTarget(g.boss, part))
end

local function spores(g)
    local n = 0
    for _, b in ipairs(g.bullets) do if b.spore then n = n + 1 end end
    return n
end

return {
    -- 1. "Hits on X take more" count a boss part, each by its condition.
    ["Wounded Prey: a part (or the boss) below 75%, or bleeding, takes more"] = function(t)
        local g, b = atBloom()
        local arm = b.parts.arm_l
        local full = globOn(g, arm, 1)
        grow(g, "wounded_prey", 1)
        t.near(globOn(g, arm, 1), full, 1e-9, "a whole part: no payoff")
        arm.hp = arm.max * 0.5
        t.near(globOn(g, arm, 1), full * 1.2, 1e-9, "a wounded part: x1.2, through the glob's hit")
        arm.hp = arm.max
        arm.bleed = 2
        t.near(payoff(g, arm), 1.2, 1e-9, "a bleeding part counts as wounded")
        arm.bleed = nil
        for _, p in ipairs(b.list) do p.hp = p.max * 0.6 end
        arm.hp = arm.max
        t.near(payoff(g, arm), 1.2, 1e-9, "the whole boss below 75%: every part")
    end,

    ["Predator's Eye: its triple hit rolls on a boss part"] = function(t)
        local g, b = atBloom()
        grow(g, "predators_eye", 1)
        g.rng = { random = function() return 0 end }   -- (certain)
        t.near(payoff(g, b.parts.arm_l), 3, 1e-9, "triple")
        g.rng = { random = function() return 0.99 end }
        t.near(payoff(g, b.parts.arm_l), 1, 1e-9, "a miss")
    end,

    ["Killer's Eye: a part or the boss below a third"] = function(t)
        local g, b = atBloom()
        grow(g, "killers_eye", 1)
        local arm = b.parts.arm_l
        t.near(payoff(g, arm), 1, 1e-9)
        arm.hp = arm.max * 0.3
        t.near(payoff(g, arm), 1.4, 1e-9)
        t.ok(arm.killerMarked, "marked for III's refund at its break")
    end,

    ["Shock Reflex and Stilling Light read a stunned boss; Ambush the first hit after a dash"] = function(t)
        local g, b = atBloom()
        local arm = b.parts.arm_l
        grow(g, "shock_reflex", 1)
        t.near(payoff(g, arm), 1, 1e-9, "not stunned")
        b.stunned = 1
        t.near(payoff(g, arm), 1.2, 1e-9, "a stunned boss counts as paralysed")
        local g2, b2 = atBloom()
        grow(g2, "stilling_light", 1)
        b2.stunned = 1
        t.near(payoff(g2, b2.parts.arm_l), 2, 1e-9, "the first hit on a stunned boss")
        t.near(payoff(g2, b2.parts.arm_l), 1, 1e-9, "once a stun")
        b2.stunned = 0
        payoff(g2, b2.parts.arm_l)
        b2.stunned = 1
        t.near(payoff(g2, b2.parts.arm_l), 2, 1e-9, "again at the next stun")
        local g3, b3 = atBloom()
        grow(g3, "ambush", 1)
        t.near(payoff(g3, b3.parts.arm_l), 1, 1e-9, "no dash yet")
        CardFx.onDash(g3, 100, 100)
        t.near(payoff(g3, b3.parts.arm_l), 1.2, 1e-9, "the first hit after a dash")
        t.near(payoff(g3, b3.parts.arm_l), 1, 1e-9, "only the first")
    end,

    ["Stonefish Gaze counts a part's venom; Far Sight its distance"] = function(t)
        local g, b = atBloom()
        local arm = b.parts.arm_l
        grow(g, "stonefish_gaze", 1)
        arm.venom, arm.venomStacks = 2, 3
        t.near(payoff(g, arm), 1.3, 1e-9, "10% a stack")
        local g2, b2 = atBloom()
        grow(g2, "far_sight", 1)
        local p, x, y = g2.player, b2.parts.arm_l
        Game.partTarget(b2, x)
        p.x, p.y = x.cx - p.w / 2, x.cy + 400 - p.h / 2
        t.near(payoff(g2, x), 1.2, 1e-9, "400 px off")
        p.y = x.cy + 100 - p.h / 2
        t.near(payoff(g2, x), 1, 1e-9, "100 px off")
        _ = y
    end,

    ["Fever Sight and Etcher's Eye count a part's stacks as fish; Eye of the Storm a stunned boss"] = function(t)
        local g, b = atBloom()
        grow(g, "fever_sight", 1)
        b.parts.arm_l.venom, b.parts.arm_l.venomStacks = 2, 3
        CardFx.eyesTick(g, DT)
        t.eq(g.cardfx.fevered, 3, "three stacks, three fish")
        local X = require("cardfx2")
        local g2, b2 = atBloom()
        grow(g2, "etchers_eye", 1)
        grow(g2, "storm_eye", 1)
        Marks.corrode(g2, b2.parts.arm_r, 2)
        b2.stunned = 1
        X.eyesTick(g2, DT)
        t.eq(g2.cardfx2.corroded, 2)
        t.eq(g2.cardfx2.held, X.BOSS_HELD)
    end,

    -- 2. The dash bite's riders land on a boss (damage, venom, corrode, bleed).
    ["the dash riders land on a boss part: Barbed Fins, Melting Fins, Tearing Fins"] = function(t)
        local g, b = atBloom()
        grow(g, "barbed_fins", 1)
        grow(g, "melting_fins", 1)
        grow(g, "tearing_fins", 1)
        local arm = b.parts.arm_l
        t.ok(dashBite(g, arm), "bit")
        t.ok((arm.venomStacks or 0) >= 1 and arm.venom, "Barbed Fins: poisoned")
        t.ok(arm.venomStacks <= Game.BOSS.VENOM_STACKS, "within the part's cap")
        t.ok((arm.corrodeStacks or 0) >= 1, "Melting Fins: corroded")
        t.ok(arm.bleed and (arm.bleedStacks or 0) >= 1, "Tearing Fins: bleeding")
    end,

    ["Vengeful Hide's bites hit a boss part three times as hard; Hunter's Lunge reads a wounded part"] = function(t)
        local g, b = atBloom()
        local arm = b.parts.arm_l
        local hp = arm.hp
        dashBite(g, arm, 1)
        local plain = hp - arm.hp
        grow(g, "vengeful_hide", 1)
        g.cardfx2 = g.cardfx2 or {}
        g.cardfx2.vengeful = 1
        hp = arm.hp
        dashBite(g, arm, 1)
        t.ok(hp - arm.hp > plain + g.stats.damage * 2, "the rider's bite lands on the part")
        t.eq(g.cardfx2.vengeful, 0, "and spends a charge")
        local g2, b2 = atBloom()
        grow(g2, "hunters_lunge", 1)
        g2.dashRegen = { 0.5 }
        local arm2 = b2.parts.arm_l
        arm2.hp = arm2.max * 0.5
        dashBite(g2, arm2, 0.001)
        t.ok(g2.dashRegen[1] < 0.5, "a bite on a wounded part gives dash back")
    end,

    ["the executes are unchanged: Apex Predator and Gutting Bite never finish a part"] = function(t)
        local g, b = atBloom()
        grow(g, "apex_predator", 1)
        grow(g, "gutting_bite", 1)
        local arm = b.parts.arm_l
        arm.hp = arm.max * 0.05
        dashBite(g, arm, 0.001)
        globOn(g, arm, 0.001)
        t.ok(not arm.dead and arm.hp > 0, "the part stands")
    end,

    -- 3. A boss counts as kills.
    ["a broken part counts as its share of BOSS.KILLS kills for the kill cards"] = function(t)
        local g, b = atBloom()
        grow(g, "spore_queen", 1)
        local arm = b.parts.arm_l
        local n = Game.partKills(b, arm)
        local total = 0
        for _, p in ipairs(b.list) do total = total + p.max end
        t.eq(n, math.max(1, math.floor(Game.BOSS.KILLS * arm.max / total + 0.5)), "its share of the boss's health")
        t.ok(n >= 1)
        local chain = g.chain
        arm.hp = 0.5
        local before = spores(g)
        globOn(g, arm, 5)
        t.ok(arm.dead, "broken")
        t.eq(spores(g) - before, n, "Spore Queen: a spore a kill")
        t.eq(g.chain - chain, n, "each kill adds to the chain")
        t.eq(g.run.kills, 0, "no fish counted")
    end,

    ["the core pays a kill each 1/BOSS.KILLS of the boss's health it loses; Thrall rises as the boss's own fish"] = function(t)
        local g, b = atBloom()
        grow(g, "storm_gut", 1)
        for _, p in ipairs(b.list) do if p.guard then p.hp, p.dead = 0, true end end
        local total = 0
        for _, p in ipairs(b.list) do total = total + p.max end
        local per = total / Game.BOSS.KILLS
        local core = b.parts.core
        Traits.api().hitBossNear(g, core.cx or b.cx, core.cy or b.cy, 4000, 0)   -- (its centre known)
        local cf = CardFx.state(g)
        local hit = per * 2.5 / Traits.bossHitMul(g)
        Game.partTarget(b, core)
        globOn(g, core, hit)
        t.eq(cf.stormKills, 2, "two kills' worth: two kills")
        globOn(g, core, per * 0.6 / Traits.bossHitMul(g))
        t.eq(cf.stormKills, 3, "the remainder carries")
        -- Thrall: a kill at the part rises as the rig's summons kind (or a drone jelly).
        local g2, b2 = atBloom()
        grow(g2, "thrall", 3)
        g2.rng = { random = function() return 0 end }
        Game.bossKills(g2, Game.partTarget(b2, b2.parts.arm_l), 1)
        local rise = g2.keystone and g2.keystone.rise
        t.ok(rise and rise[1] and rise[1].type == "diver", "a small fish rises")
        t.eq(b2.parts.arm_l.type, nil, "the part keeps no fish type")
    end,

    -- 4. Bleed sticks to a part; the cards' venom and corrode reach it.
    ["bleed sticks to a boss part, at most its venom's stacks (W86), eats at it and wears off"] = function(t)
        local g, b = atBloom()
        grow(g, "rending_teeth", 1)
        local arm = b.parts.arm_l
        for _ = 1, 8 do globOn(g, arm, 0.001) end
        t.eq(arm.bleedStacks, require("arsenal").BLEED_PART_STACKS, "capped")
        t.eq(require("arsenal").BLEED_PART_STACKS, Game.BOSS.VENOM_STACKS, "a part's venom's cap")
        local hp = arm.hp
        H.run(g, 1, {})
        t.ok(hp - arm.hp > 0, "it eats at the part")
        H.run(g, require("arsenal").T.rending_teeth.time + 0.5, {})
        t.eq(arm.bleed, nil, "and wears off")
    end,

    ["the cards' own venom and corrode reach a part; paralysis, ink and turn do not"] = function(t)
        local g, b = atBloom()
        grow(g, "venom_glands", 1)
        grow(g, "caustic_spit", 1)
        local arm = b.parts.arm_l
        for _ = 1, 8 do globOn(g, arm, 0.001) end
        t.eq(arm.venomStacks, Game.BOSS.VENOM_STACKS, "Venom Glands: up to the part's cap")
        t.ok((arm.corrodeStacks or 0) >= 1, "Caustic Spit: corroded")
        Game.partTarget(b, arm)
        t.eq(Marks.paralyse(g, arm, 1), false, "never paralysed")
        Marks.ink(g, arm, 1)
        t.eq(arm.inkT, nil, "never inked")
        t.eq(Marks.turn(g, arm), false, "never turned")
    end,

    -- W65: the Cookiecutter's bite, a share of a fish's health before, is 2x
    -- your damage, and reaches a part.
    ["Cookiecutter bites a boss part for 2x your damage"] = function(t)
        local g, b = atBloom()
        grow(g, "cookiecutter", 1)
        local arm = b.parts.arm_l
        local x, y, w, h = Boss.box(b, arm)
        local p = g.player
        p.x, p.y = x + w / 2 - p.w / 2, y + h + 30
        local hp = arm.hp
        local X = require("cardfx2")
        for _ = 1, math.ceil(2.05 / DT) do X.tick(g, DT) end
        t.ok(arm.hp < hp or (g.run.damage and (g.run.damage.cookiecutter or 0) > 0), "a part bitten")
        t.ok((g.run.damage and g.run.damage.cookiecutter or 0) > 0, "by the cookiecutter")
    end,

    -- Every card at III through a boss fight's hits, bites and breaks: no error.
    ["every card grown at III survives a boss's hits, dash bites, broken parts and kills"] = function(t)
        for _, creature in ipairs({ "spitfin", "harpoon_eel", "anglerfish" }) do
            local g, b = atBloom(creature)
            g.items = {}
            for id in pairs(require("cards").DEFS) do g.items[id] = 3 end
            Game.applyUpgrades(g)
            g.rng = require("rng").new(3)
            for _, p in ipairs(b.list) do
                if g.boss ~= b then break end
                dashBite(g, p, 1)
                if g.boss == b and not p.dead then globOn(g, p, 1) end
                if g.boss == b and not p.dead and not p.core then p.hp = 0.1; globOn(g, p, 1) end
            end
            if g.boss == b then H.run(g, 2, {}) end
            t.ok(true, creature)
        end
    end,

    -- The owner's pick 6: what still skips a boss says "(fish)" on the card,
    -- once a text; what now reaches a boss says nothing.
    ["a card's text marks what still skips a boss with (fish), and only that"] = function(t)
        local Lang = require("lang")
        local was = Lang.current
        Lang.setLanguage("en")
        local function text(id, tier) return Lang.t("card." .. id .. ".text." .. tier) end
        for _, id in ipairs({ "numbing_spit", "sepia_spit", "death_bloom", "gutting_bite", "apex_predator",
            "thunderclap", "wasp_crest" }) do
            for tier = 1, 3 do t.ok(text(id, tier):find("(fish)", 1, true), id .. " " .. tier .. " skips a boss") end
        end
        for _, id in ipairs({ "predators_eye", "barbed_fins", "venom_glands", "wounded_prey", "killers_eye",
            "spore_queen", "stonefish_gaze", "far_sight", "thrall" }) do
            t.ok(not text(id, 1):find("(fish)", 1, true), id .. " reaches a boss")
        end
        for tier = 2, 3 do t.ok(not text("thrall", tier):find("(fish)", 1, true), "thrall " .. tier .. " reaches a boss (W84)") end
        for _, id in ipairs(Pool.ORDER) do
            for tier = 1, Pool.MAX_TIER do
                local s = Pool.text(id, nil, tier) or ""
                local _, n = s:gsub("%(fish%)", "")
                t.ok(n <= 1, id .. " " .. tier .. ": one mark at most")
            end
        end
        Lang.setLanguage(was)
    end,
}
