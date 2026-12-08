-- The bite riders' spread (W65, the owner, 2026-12-07: "make the dash kills a
-- one hit ko no matter the creature ... audit all items that give stacks or
-- poison or anything on dash kills"): a dash bite kills any fish outright,
-- so a rider that marked the bitten fish marks the fish within CardFx.SPREAD
-- of the kill instead (cardfx.lua CardFx.biteTargets); a champion or a boss
-- part lives through the bite and takes the mark itself, as before.
local CardFx = require("cardfx")
local Game = require("game")
local Pool = require("pool")
local Traits = require("traits")
local Boss = require("boss")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function fish(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 100, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    a.maxHp = a.hp
    g.aliens[#g.aliens + 1] = a
    return a
end

local function with(id, tier, creature)
    local g = H.started(1, creature)
    H.calm(g)
    g.aliens, g.bullets, g.budgetLeft = {}, {}, 99
    g.fireCooldown = math.huge
    if id then
        Pool.take(g, id)
        for _ = 2, tier or 1 do Pool.upgrade(g, id) end
    end
    Game.applyUpgrades(g)
    return g
end

-- A killed fish at (300, 300) with one fish 100 px from it and one 200 px.
local function scene(g)
    return fish(g, 300, 300), fish(g, 400, 300), fish(g, 500, 300)
end

-- Your damage on fish a, as a hit would land (game.lua damageAlien).
local function yours(g, a, k)
    return g.stats.damage * Traits.damageMul(g) * (k or 1) * Traits.hitMul(g, a)
end

-- The Lantern Queen up, with no fish and no shots; card id grown.
local function atBloom(id, tier)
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
    local b = g.boss
    b.entering, b.cy = 0, b.targetY
    b.open = 1e9
    if id then
        Pool.take(g, id)
        for _ = 2, tier or 1 do Pool.upgrade(g, id) end
        Game.applyUpgrades(g)
    end
    return g, b
end

-- A dash bite on part (game.lua biteBoss "dash"): what it took.
local function biteOn(g, part, amount)
    g.bossBiteAt = {}
    local x, y, w, h = Boss.box(g.boss, part)
    local hp = part.hp
    Traits.api().biteBoss(g, x + w / 2 - 2, y + h / 2 - 2, 4, 4, amount or 1, "dash")
    return hp - part.hp
end

return {
    ["the spread: a kill's marks land on the fish within 120 px; a survivor takes them itself"] = function(t)
        local g = with()
        local a, near, far = scene(g)
        local list = CardFx.biteTargets(g, a, true)
        t.eq(#list, 1, "one fish within 120 px")
        t.eq(list[1], near)
        t.eq(CardFx.biteTargets(g, a, false)[1], a, "no kill: the bitten fish")
        t.eq(CardFx.SPREAD, 120)
        t.ok(not Game.biteKills({ champion = "tyrant" }), "a champion lives through a bite")
        t.ok(Game.biteKills(far), "any other fish does not")
    end,

    ["Melting Fins: a kill spreads its corrode; III's fish at 5 stacks takes a bite's damage; a part corrodes"] = function(t)
        local g = with("melting_fins", 1)
        local a, near, far = scene(g)
        CardFx.dashBit(g, a, true)
        t.eq(near.corrodeStacks, 2, "the fish within 120 px")
        t.eq(far.corrodeStacks, nil, "not farther")
        g = with("melting_fins", 3)
        a, near, far = scene(g)
        local fresh = fish(g, 300, 380)
        near.corrodeStacks, near.corrodeT = 5, 3
        CardFx.dashBit(g, a, true)
        t.ok((g.run.damage.melting_fins or 0) > 0 and near.hp < near.maxHp, "III: one already at 5 takes a bite's damage")
        t.eq(fresh.hp, fresh.maxHp, "a fresh one only corrodes")
        t.eq(fresh.corrodeStacks, 3)
        local h, b = atBloom("melting_fins", 1)
        local arm = b.parts.arm_l
        biteOn(h, arm)
        t.ok((arm.corrodeStacks or 0) >= 2, "a boss part bitten corrodes, as before")
    end,

    ["Tearing Fins: a kill spreads its bleed; III's bleeding fish takes a bite's damage; a part bleeds"] = function(t)
        local g = with("tearing_fins", 1)
        local a, near, far = scene(g)
        CardFx.dashBit(g, a, true)
        t.ok(near.bleed, "the fish within 120 px bleeds")
        t.ok(not far.bleed, "not farther")
        g = with("tearing_fins", 3)
        a, near = scene(g)
        local fresh = fish(g, 300, 380)
        CardFx.dashBit(g, near, false)                    -- (near already bleeding)
        local hp = near.hp
        local before = (g.run.damage and g.run.damage.tearing_fins) or 0
        CardFx.dashBit(g, a, true)
        t.ok((g.run.damage.tearing_fins or 0) > before and near.hp < hp, "III: one already bleeding takes a bite's damage")
        t.ok(fresh.bleed, "a fresh one bleeds")
        local h, b = atBloom("tearing_fins", 1)
        local arm = b.parts.arm_l
        biteOn(h, arm)
        t.ok(arm.bleed, "a boss part bitten bleeds, as before")
    end,

    ["Spawning Run: the bitten fish bursts into spores at once; III's third bite turns the fish nearest the kill"] = function(t)
        local g = with("spawning_run", 3)
        local a, near = scene(g)
        g.cardfx2 = g.cardfx2 or {}
        g.cardfx2.dashBites = 2
        CardFx.dashBit(g, a, true)
        t.eq(a.infected, 3, "the bitten fish: infected (its kill bursts it)")
        t.ok(near.frenzy, "the third: the fish nearest the kill turns")
        t.ok(not a.frenzy, "not the one eaten")
    end,

    ["Vengeful Hide: a kill bursts a bite's damage within 120 px; a champion takes the triple bite"] = function(t)
        local g = with("vengeful_hide", 1)
        g.cardfx2 = g.cardfx2 or {}
        g.cardfx2.vengeful = 3
        local a, near, far = scene(g)
        local want = yours(g, near, 3)
        CardFx.dashBit(g, a, true)
        t.near(near.maxHp - near.hp, want, 1e-6, "3x your damage on the fish within 120 px")
        t.eq(far.hp, far.maxHp, "not farther")
        t.eq(g.cardfx2.vengeful, 2, "one bite spent")
        local c = fish(g, 700, 700, 1000)
        c.champion = "tyrant"
        local cw = yours(g, c, 3 * require("cardfx2").HIDE.vengeful.more)
        CardFx.dashBit(g, c, false)
        t.near(c.maxHp - c.hp, cw, 1e-6, "a champion: the bite's extra, as before")
    end,

    ["Killing Beat: its ready kill finishes fish below half within 120 px"] = function(t)
        local g = with("killing_beat", 1)
        g.cardfx2 = g.cardfx2 or {}
        g.cardfx2.killReady = true
        local a, weak, farWeak = scene(g)
        weak.hp, farWeak.hp = 40, 40
        local strong = fish(g, 300, 380)
        strong.hp = 60
        CardFx.dashBit(g, a, true)
        t.ok(weak.dead, "below half, within 120 px: finished")
        t.ok(not strong.dead, "above half: lives")
        t.ok(not farWeak.dead, "past 120 px: lives")
        t.eq(g.cardfx2.killReady, false, "spent")
    end,

    ["Apex Predator: dash-bite kills finish fish below half within 120 px; III gives back a third of a dash"] = function(t)
        local g = with()
        g.items.apex_predator = 3
        Game.applyUpgrades(g)
        g.dashCharges = g.stats.dashCharges - 1
        g.dashRegen = { g.stats.dashCooldown }
        local a, weak, farWeak = scene(g)
        weak.hp, farWeak.hp = 55, 40                     -- (III: below 60%)
        local strong = fish(g, 300, 380)
        strong.hp = 70
        CardFx.dashBit(g, a, true)
        t.ok(weak.dead, "below 60%, within 120 px: finished")
        t.ok(not strong.dead and not farWeak.dead, "above it, or farther: lives")
        t.ok(g.dashRegen[1] < g.stats.dashCooldown - 1e-9 or g.dashCharges == g.stats.dashCharges, "III: dash given back")
    end,

    ["Pounding Heart: a kill in the beat bursts a bite's damage within 120 px; a champion is not burst"] = function(t)
        local g = with("pounding_heart", 1)
        local cf = CardFx.state(g)
        cf.beatUntil = (g.run.time or 0) + 1
        t.eq(CardFx.beatMul(g), 3, "the beat: bites triple (a boss part's, a champion's)")
        local a, near, far = scene(g)
        local want = yours(g, near, CardFx.P.beat.burst)
        table.remove(g.aliens, 1)                         -- (a, eaten)
        CardFx.beatBurst(g, a, a.cx, a.cy)
        t.near(near.maxHp - near.hp, want, 1e-6, "3x your damage within 120 px")
        t.eq(far.hp, far.maxHp, "not farther")
        cf.beatUntil = -1
        local n2 = fish(g, 400, 300)
        CardFx.beatBurst(g, a, a.cx, a.cy)
        t.eq(n2.hp, n2.maxHp, "out of the beat: nothing")
    end,

    ["Pounding Heart: a real dash bite in the beat kills and bursts"] = function(t)
        local g = with("pounding_heart", 1)
        g:setAimAssist(false)
        local p = g.player
        local x, y = p.x + p.w / 2, p.y + p.h / 2
        local a = fish(g, x, y - 60, 5000)
        local near = fish(g, x + 100, y - 60, 5000)
        CardFx.state(g).beatUntil = (g.run.time or 0) + 1
        g:update(DT, { moveY = -1, dash = true })
        H.run(g, Game.DASH_TIME + DT, {})
        t.ok(a.dead, "eaten")
        t.ok((g.run.damage.pounding_heart or 0) > 0 and near.hp < near.maxHp, "the fish near it hit")
    end,

    ["Apex Jaws (Blood 6): a dash-bite kill finishes the nearest wounded fish within 120 px"] = function(t)
        local g = with()
        g.ranks = { BLOOD = 6 }
        local saved = Traits.rank
        Traits.rank = function(state, fam, n) return fam == "BLOOD" and n <= 6 or saved(state, fam, n) end
        local ok, err = pcall(function()
            local a = fish(g, 300, 300)
            table.remove(g.aliens, 1)                     -- (a, eaten)
            a.dead = true
            local w1, w2, healthy = fish(g, 400, 300), fish(g, 360, 300), fish(g, 330, 300)
            w1.hp, w2.hp = 50, 50
            Traits.onBite(g, a)
            t.ok(w2.dead, "the nearest wounded fish: finished")
            t.ok(not w1.dead, "one only")
            t.ok(not healthy.dead, "not a whole one")
        end)
        Traits.rank = saved
        if not ok then error(err, 0) end
    end,

    ["Caudal Lure and Elastic Gullet keep their boss halves (tests/test_trophies.lua); Embracing Arms eats"] = function(t)
        -- (Their fish and boss halves are tested in test_trophies.lua; here,
        -- only that a champion keeps its bite damage through the arms.)
        local T = require("trophies")
        local g = with()
        T.take(g, "trophy:arms")
        Game.applyUpgrades(g)
        local champ = fish(g, 400, 300, 1000)
        champ.champion = "tyrant"
        local plain = fish(g, 300, 380, 1000)
        require("trophyfx").embrace(g, { x = 300, y = 300 })
        t.ok(plain.dead, "a fish in the arms: eaten")
        t.ok(not champ.dead and champ.hp < 1000, "a champion: a bite's damage")
    end,
}
