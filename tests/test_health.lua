-- Health and chitin (W52; the owner, 2026-12-07: "have chitin as a damage
-- reduction/armor stat and have health pools instead of the one hit ko").
-- health.lua holds the rules; game.lua hurtPlayer lands a hit, the shop heals,
-- credit gives the Tiger its lifesteal, and a run saved before the rework
-- loads with its layers as health.
local Game = require("game")
local Health = require("health")
local Boss = require("boss")
local RunSave = require("runsave")
local Traits = require("traits")
local Stats = require("stats")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A calm run (no fish, no shots; a fish still owed but no place for it, so
-- the wave never clears), the creature whole and hittable.
local function quiet(g)
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.budgetLeft, g.slots = 1, {}
    g.fireCooldown = math.huge
    g.player.invulnerable = 0
    return g
end

-- In the shop after wave 1, with meat to spend.
local function inShop(seed)
    local g = H.started(seed)
    H.toDraft(g, nil, 0)
    for _ = 1, 10 do
        if g.mode == "shop" then break end
        if g.mode == "draft" then g:draftSkip() end
    end
    return g
end

local function shot(g)
    g.player.invulnerable = 0
    H.shootPlayer(g)
    g:update(DT, {})
end

return {
    ["a run starts whole: 50 health and 20 chitin"] = function(t)
        t.eq(Stats.BASE.hpMax, 50, "halved (W70)"); t.eq(Stats.BASE.chitinMax, 2 * Health.LAYER, "the two layers it started with")
        local g = H.started(1)
        t.eq(g.hp, 50); t.eq(g.chitin, 20); t.eq(g.spare, 0)
    end,

    ["the chitin soaks a hit first; what it cannot soak comes off the health"] = function(t)
        local g = quiet(H.started(1))
        shot(g)                                       -- a fish's shot: 15
        t.eq(g.mode, "playing")
        t.near(g.chitin, 20 - 15, 1e-6, "the chitin took it all")
        t.eq(g.hp, 50, "the health untouched")
        local e = H.hasEvent(g, "shieldbreak")
        t.ok(e and e.damage == 15 and e.hurt == 0, "a crack, nothing hurt")
        shot(g)
        t.near(g.chitin, 0, 1e-6, "the chitin broke")
        t.near(g.hp, 50 - 10, 1e-6, "the 10 it could not soak")
        shot(g)
        t.near(g.hp, 25, 1e-6, "no chitin: the whole hit")
        local L = g.run.hits
        t.eq(L.counts["cracked chitin"], 1); t.eq(L.counts["chitin+health"], 1); t.eq(L.counts["health"], 1)
        t.near(L.taken.chitin, 20, 1e-6); t.near(L.taken.health, 25, 1e-6, "the run's log: the damage taken")
    end,

    -- (W73, the owner's pick, 2026-12-08: "A crack is any hit that lands, on
    -- chitin or health".)
    ["a crack is any hit that lands, once a hit, whatever took it"] = function(t)
        local Traits = require("traits")
        local real = Traits.onCrack
        local n = 0
        Traits.onCrack = function(state) n = n + 1; return real(state) end
        local ok, err = pcall(function()
            local g = quiet(H.started(1))
            shot(g)                                   -- on the chitin: 15 of 20
            t.eq(n, 1, "a hit on the chitin")
            shot(g)                                   -- the last 5, and 10 off the health
            t.eq(n, 2, "the last chitin broken and spilling into the health: one crack, not two")
            t.near(g.chitin, 0, 1e-6); t.near(g.hp, 40, 1e-6)
            shot(g)                                   -- no chitin left: the health alone
            t.eq(n, 3, "a hit on the health alone is a crack")
            g.spare = 1
            shot(g)
            t.eq(n, 4, "a spare layer's")
        end)
        Traits.onCrack = real
        if not ok then error(err, 0) end
        -- With a real crack card: Spined Hide queues its ring once for the
        -- hit that breaks the last chitin and hurts (thrown the next tick).
        local Arsenal = require("arsenal")
        local g = quiet(H.started(1))
        require("pool").take(g, "spined_hide"); Game.applyUpgrades(g)
        g.chitin = 5
        shot(g)
        t.eq(g.chitin, 0); t.ok(g.hp < g.stats.hpMax, "it hurt")
        t.eq(g.run.hits.counts["chitin+health"], 1)
        t.eq(g.arsenal.ring, Arsenal.T.spined_hide.n[1], "one ring of spines, not two")
    end,

    ["Blood Oath keeps the chain on a hit with no chitin left (W73)"] = function(t)
        local g = quiet(H.started(1))
        require("pool").take(g, "blood_oath"); Game.applyUpgrades(g)
        g.chitin = 0
        g.chain, g.chainTimer = 7, 2
        shot(g)
        t.eq(g.chain, 7, "a crack on the health keeps the chain")
        local h = quiet(H.started(1))
        h.chitin, h.chain, h.chainTimer = 0, 7, 2
        shot(h)
        t.eq(h.chain, 0, "without the card, a hit ends it")
    end,

    -- (W70, the owner, 2026-12-08: "chitin should stay broken between levels".)
    ["broken chitin stays broken, in a wave and between waves; health never regrows"] = function(t)
        local g = quiet(H.started(1))
        shot(g)
        t.near(g.chitin, 5, 1e-6)
        H.run(g, 30)
        t.near(g.chitin, 5, 1e-6, "30 s unhit: nothing regrew")
        shot(g)
        local hp = g.hp
        g.player.invulnerable = 99
        g.budgetLeft, g.aliens = 0, {}                -- the wave clears
        g:update(DT, {})
        t.eq(g.mode, "waveclear")
        H.run(g, 2.5)
        for _ = 1, 10 do
            if g.mode == "shop" then break end
            if g.mode == "draft" then g:draftSkip() end
        end
        t.eq(g.mode, "shop")
        t.eq(g.chitin, 0, "into the shop broken")
        g:shopLeave()
        t.ok(g.tideOffer[2] ~= "calm", "(the risky water: Calm Waters mends, W73)")
        g:chooseTide(2)
        t.eq(g.mode, "playing"); t.eq(g.wave, 2)
        H.run(g, 6)
        t.eq(g.chitin, 0, "and into the next wave")
        t.ok(g.hp >= hp, "the shop healed health, not chitin")
    end,

    ["a hit's damage is its source's, grown with the depth"] = function(t)
        local g = H.started(1)
        t.eq(Health.damageFor(g, { kind = "shot", who = "drone" }), 15, "a fish's shot")
        t.eq(Health.damageFor(g, { kind = "ram", who = "diver" }), 25, "a ram")
        t.eq(Health.damageFor(g, { kind = "ram", who = "diver", champ = true }), Health.STRIKE, "a champion's body")
        t.eq(Health.damageFor(g, { kind = "boss", who = "bloom", move = "spiral", shot = true }), 20, "a boss's shot")
        t.eq(Health.damageFor(g, { kind = "boss", who = "bloom", move = "lash" }), 30, "a boss's strike")
        t.eq(Health.damageFor(g, { kind = "boss", who = "gulper", move = "swallow" }), 40, "a boss's heaviest")
        t.eq(Health.damageFor(g, { kind = "cloud", who = "venom" }), Health.DAMAGE.cloud)
        t.eq(Health.damageFor(g, { kind = "shot", who = "bombardier", move = "sac" }), Health.MOVE.sac, "a move of its own")
        for w, k in pairs({ [4] = 1, [5] = Health.DEPTH[2], [9] = Health.DEPTH[3], [14] = Health.DEPTH[3] }) do
            g.wave = w
            t.near(Health.damageFor(g, { kind = "shot" }), 15 * k, 1e-9, "wave " .. w)
        end
        -- In play: a fish swimming into the creature takes a ram's worth.
        local q = quiet(H.started(1))
        q.chitin = 0
        local p = q.player
        local a = { type = "drone", hp = 1, maxHp = 1, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
            cx = p.x + p.w / 2, cy = p.y + p.h / 2, form = 1 }
        a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
        q.aliens[#q.aliens + 1] = a
        q:update(DT, {})
        t.near(q.hp, 25, 1e-6, "a ram: 25")
    end,

    ["a lighter hit leaves the creature untouchable a shorter while"] = function(t)
        local g = H.started(1)
        local base = g.stats.invulnTime
        t.near(Health.iframes(g, 30), base, 1e-9, "a heavy hit: the whole of it")
        t.near(Health.iframes(g, 25), base, 1e-9)
        t.near(Health.iframes(g, 15), base * 0.6, 1e-9, "a fish's shot: 0.6 of it")
        t.near(Health.iframes(g, 5), base * Health.IFRAME_MIN, 1e-9, "never under IFRAME_MIN of it")
        local q = quiet(H.started(1))
        shot(q)
        t.near(q.player.invulnerable, base * 0.6 - DT, DT + 1e-6, "in play")
    end,

    ["a spare layer takes a hit whole, before the chitin"] = function(t)
        local g = quiet(H.started(1))
        g.spare = 1
        shot(g)
        t.eq(g.spare, 0); t.eq(g.chitin, 20); t.eq(g.hp, 50)
        t.ok(g.spareTook, "the spare went (Coral Heart reads it)")
    end,

    ["at no health the Jaw rescues, leaving a sliver; without a charge the hit is fatal"] = function(t)
        local g = quiet(H.started(1, "moray"))
        g.hp, g.chitin = 10, 0
        g.bombCharges = 1
        shot(g)
        t.eq(g.mode, "rescue", "the rescue window opens")
        t.eq(g.hp, 0)
        g:update(DT, { bomb = true })
        t.eq(g.mode, "playing", "rescued")
        t.eq(g.hp, 1, "saved at a sliver")
        t.ok(g.player.invulnerable > 0)
        local h = quiet(H.started(1))
        h.hp, h.chitin, h.bombCharges, h.molts = 10, 0, 0, 0
        shot(h)
        t.eq(h.mode, "gameover")
        t.eq(Game.causeCode(h.run.cause), "shot", "the cause of death kept")
        local soft = quiet(H.started(1))
        soft.hp, soft.chitin, soft.bombCharges = 20, 0, 0
        shot(soft)
        t.eq(soft.mode, "playing", "a hit that leaves health is no end")
        t.near(soft.hp, 5, 1e-6)
    end,

    ["the shop heals a share of the most between waves, never past it; a boss's spoils do not"] = function(t)
        local g = H.started(1)
        g.hp = 20
        H.toDraft(g, nil, 0)
        g:draftSkip()
        for _ = 1, 10 do
            if g.mode == "shop" then break end
            if g.mode == "draft" then g:draftSkip() end
        end
        t.eq(g.mode, "shop")
        t.near(g.hp, 20 + 50 * Health.SHOP_HEAL, 1e-6, "30% of the most")
        t.near(g.shop.healed, 15, 1e-6)
        local f = H.started(2)
        f.hp = 45
        f.mode = "playing"
        Game.Shop.open(f)
        t.eq(f.hp, 50, "never past the most")
        local s = H.started(3)
        s.hp = 20
        Game.Shop.openSpoils(s)
        t.eq(s.hp, 20, "a boss's spoils heal nothing")
        -- Meat heals nothing.
        local m = quiet(H.started(4))
        m.hp = 25
        m.pickups = { H.meatOnPlayer(m) }
        m:update(DT, {})
        t.eq(m.hp, 25, "meat is growth, not health")
    end,

    ["a heal is a share of the most health: 20 and 15 at 50, twice that at 100 (W73)"] = function(t)
        t.eq(Health.HEAL, 0.40); t.eq(Health.SHARD_HEAL, 0.30)
        local g = H.started(1)
        t.eq(g.stats.hpMax, 50)
        t.near(Health.of(g, Health.HEAL), 20, 1e-9, "the standard heal")
        t.near(Health.of(g, Health.SHARD_HEAL), 15, 1e-9, "a shard")
        g.stats.hpMax = 100
        t.near(Health.of(g, Health.HEAL), 40, 1e-9)
        t.near(Health.of(g, Health.SHARD_HEAL), 30, 1e-9)
        -- The skip's heal at 100 most health: 40.
        local d = H.started(1)
        d.stats.hpMax, d.hp = 100, 10
        H.toDraft(d, nil, 2)
        d.stats.hpMax = 100
        d:draftSkip()
        t.near(d.hp, 50, 1e-6, "40% of 100")
        -- The Polyp Bud: 4% of the most a graze, up to 48% a wave.
        local Trophies, TrophyFx = require("trophies"), require("trophyfx")
        t.eq(TrophyFx.N.polyp, 0.04); t.eq(Trophies.DEFS.polyp.n, 0.48)
        t.eq(Trophies.show("polyp", Trophies.DEFS.polyp.n), "48")
        local p = H.started(1)
        p.trophies = { polyp = 1 }
        p.hp = 5
        TrophyFx.polyp(p)
        t.near(p.hp, 7, 1e-9, "2 at 50")
        for _ = 1, 20 do TrophyFx.polyp(p) end
        t.near(p.hp, 5 + 24, 1e-9, "24 a wave at 50")
    end,

    -- (W73, the owner's pick, 2026-12-08: "A shard mends 10 chitin and heals its share".)
    ["a chitin shard mends 10 chitin and heals 30%; with both full it is eaten as meat"] = function(t)
        t.eq(Health.SHARD_MEND, 10)
        local function eat(g)
            local p = g.player
            g.pickups = { { kind = "shield", cx = p.x + p.w / 2, cy = p.y + p.h / 2, vx = 0, vy = 0, t = 0, phase = 0 } }
            g:update(DT, {})
        end
        local g = quiet(H.started(1))
        g.hp, g.chitin = 10, 2
        eat(g)
        t.near(g.chitin, 12, 1e-6, "10 chitin mended"); t.near(g.hp, 25, 1e-6, "and 15 healed (30% of 50)")
        local e = H.hasEvent(g, "shieldup")
        t.ok(e and e.mend and e.heal, "one cue for both")
        local c = quiet(H.started(1))
        c.chitin = 15                                 -- health full, 5 broken
        local purse = c.purse
        eat(c)
        t.near(c.chitin, 20, 1e-6, "mends what is broken, no more"); t.eq(c.hp, 50)
        t.eq(c.purse, purse, "not eaten as meat")
        local w = quiet(H.started(1))
        purse = w.purse
        eat(w)
        t.eq(w.chitin, 20); t.eq(w.hp, 50)
        t.ok(w.purse > purse, "both full: meat")
        t.ok(require("lang").t("threat.rule.brittle_shell.text"):find("mend", 1, true), "Brittle Shell says what a shard does")
    end,

    ["what regrew a layer heals: a shard, the skip's reward, Calm Waters"] = function(t)
        local g = quiet(H.started(1))
        g.hp = 10
        local p = g.player
        g.pickups = { { kind = "shield", cx = p.x + p.w / 2, cy = p.y + p.h / 2, vx = 0, vy = 0, t = 0, phase = 0 } }
        g:update(DT, {})
        t.near(g.hp, 10 + Health.of(g, Health.SHARD_HEAL), 1e-6, "a chitin shard")
        local d = H.started(1)
        d.hp = 10
        H.toDraft(d, nil, 2)                          -- (two levels: the skip leads to the next pick, not the shop's heal)
        t.eq(d:skipReward(), "chitin", "a skip heals below full health")
        d:draftSkip()
        t.near(d.hp, 10 + Health.of(d, Health.HEAL), 1e-6)
        local w = H.started(1)
        H.toDraft(w, nil, 1)
        t.eq(w:skipReward(), nil, "nothing to heal: no reward")
    end,

    ["the Tiger's dash bite heals a share of what it deals to a fish; no other creature's"] = function(t)
        -- (W65: the bite kills any fish outright; its kill counts the fish's
        -- health left, at most the bite's nominal damage: game.lua credit.)
        local function run(creature, hp, champion)
            local g = quiet(H.started(4, creature))
            g.player.invulnerable = 99
            g.hp = 20
            local p = g.player
            local x, y = p.x + p.w / 2, p.y + p.h / 2
            local a = { type = "drone", hp = hp, maxHp = hp, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
                cx = x, cy = y - 100, form = 1, champion = champion }
            a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
            g.aliens[#g.aliens + 1] = a
            g:update(DT, { moveY = -1, dash = true })
            for _ = 1, math.ceil(Game.DASH_TIME / DT) + 4 do g:update(DT, {}) end
            return g, a
        end
        local g, a = run("harpoon_eel", 1000)
        t.ok(a.dead, "a fish of 1000 health: eaten in one bite")
        local nominal = Game.BITE_DAMAGE * g.stats.damage * Traits.damageMul(g)
        local want = Health.LIFESTEAL * Health.LIFESTEAL_UNIT * nominal / g.stats.damage
        t.near(g.hp, 20 + want, 1e-6, "5% of the bite's nominal damage, in its own damage: not of 1000")
        t.near(g.run.stolen, want, 1e-6)
        t.near(g.run.damage.bite, 1000, 1e-6, "the damage screen counts its whole health")
        local small = run("harpoon_eel", 1)
        t.near(small.hp, 20 + Health.LIFESTEAL * Health.LIFESTEAL_UNIT * 1 / small.stats.damage, 1e-6,
            "a fish with less left than the bite: its health")
        local c, ca = run("harpoon_eel", 1000, "tyrant")
        local dealt = ca.maxHp - ca.hp
        t.ok(not ca.dead and dealt > 0, "a champion: wounded")
        t.near(c.hp, 20 + Health.LIFESTEAL * Health.LIFESTEAL_UNIT * dealt / c.stats.damage, 1e-6, "what the wound dealt")
        local s = run("moray", 1000)
        t.eq(s.hp, 20, "the Moray's bite heals nothing")
        t.eq(Health.lifestealFor(g, "spit", 10), 0, "nor the Tiger's other sources")
    end,

    ["the Tiger's dash bite heals on a boss part too"] = function(t)
        local saved = Boss.ORDER
        Boss.ORDER = { "bloom", "shellwarden", "tidemother" }
        local ok, g = pcall(function()
            local g = H.startAtWave(4, 1, "harpoon_eel")
            g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
            g:update(DT, {})
            g.waveTimer = 0
            g:update(DT, {})
            return g
        end)
        Boss.ORDER = saved
        if not ok then error(g, 0) end
        local b = g.boss
        b.entering, b.cy = 0, b.targetY
        g.player.invulnerable = 999
        g.hp = 20
        local part
        for _, p in ipairs(b.list) do if not p.core and not p.dead then part = p; break end end
        local hp0 = part.hp
        g.bossBiteAt = {}
        g.dmgSrc = "bite"                             -- (in play the dash bite runs as "bite": game.lua withSrc)
        local x, y, w, h = Boss.box(b, part)
        Traits.api().biteBoss(g, x + w / 2 - 2, y + h / 2 - 2, 4, 4, 1, "dash")
        local dealt = hp0 - part.hp
        t.ok(dealt > 0, "the part bitten")
        t.near(g.hp, 20 + Health.LIFESTEAL * Health.LIFESTEAL_UNIT * dealt / g.stats.damage, 1e-6, "healed, as on a fish")
    end,

    ["Health.layers counts the chitin in old layers, a spare one each"] = function(t)
        local g = H.started(1)
        g.chitin, g.spare = 20, 0; t.eq(Health.layers(g), 2)
        g.chitin = 19.5; t.eq(Health.layers(g), 1)
        g.chitin, g.spare = 5, 1; t.eq(Health.layers(g), 1)
        g.chitin, g.spare = 0, 0; t.ok(Health.bare(g))
        g.hp = 25; t.ok(Health.low(g)); t.ok(Health.wounded(g))
        g.hp = 26; t.ok(not Health.low(g))
    end,

    -- runsave.lua: a run saved by the build before W52 held chitin layers
    -- (state.shields of stats.shieldMax) and no health. It loads, its layers
    -- become its health's share (Health.migrate); nothing is put aside.
    ["a run saved before health loads, its layers as health"] = function(t)
        for left, want in pairs({ [2] = 50, [1] = 33, [0] = 17 }) do
            local g = H.started(1)
            g.mode = "playing"
            local old = {}
            for k, v in pairs(g) do old[k] = v end
            setmetatable(old, nil)
            old.events = nil
            old.hp, old.chitin, old.spare = nil, nil, nil
            old.shields, old.layersBare = left, 0
            local st = {}
            for k, v in pairs(g.stats) do st[k] = v end
            st.hpMax, st.chitinMax, st.shieldMax = nil, nil, 2
            old.stats = st
            local text = assert(RunSave.snapshot(old, "wave", "old"))
            local back = assert(RunSave.load(text, Game), "the old run loads")
            Game.resumeCheckpoint(back, "wave")
            t.eq(back.hp, want, left .. " of 2 layers left")
            t.eq(back.chitin, back.stats.chitinMax, "the chitin whole")
            t.eq(back.shields, nil, "the layers gone")
            t.eq(back.mode, "playing")
            H.run(back, 0.5)
            t.ok(back.hp > 0, "and it plays on")
        end
    end,

    -- (W70) A run saved by the build before: 100 health, a chitin wait.
    ["a run saved with 100 health loads at the new most, its broken chitin broken"] = function(t)
        for saved, want in pairs({ [80] = 50, [30] = 30 }) do
            local g = H.started(1)
            g.mode = "playing"
            local st = {}
            for k, v in pairs(g.stats) do st[k] = v end
            st.hpMax = 100
            g.stats = st
            g.hp, g.chitin, g.chitinWait = saved, 5, 3
            local text = assert(RunSave.snapshot(g, "wave", "old"))
            local back = assert(RunSave.load(text, Game), "the old run loads")
            Game.resumeCheckpoint(back, "wave")
            t.eq(back.stats.hpMax, 50)
            t.eq(back.hp, want, "saved at " .. saved .. " of 100")
            t.eq(back.chitin, 5, "the broken chitin stays so")
            t.eq(back.mode, "playing")
            H.run(back, 0.5)
            t.ok(back.hp > 0, "and it plays on")
        end
    end,

    ["a run saved mid-build comes back with the health and chitin it had"] = function(t)
        local g = H.started(1)
        g.mode = "playing"
        g.hp, g.chitin = 17, 4
        local back = assert(RunSave.load(assert(RunSave.snapshot(g, "wave", "now")), Game))
        Game.resumeCheckpoint(back, "wave")
        t.eq(back.hp, 17); t.eq(back.chitin, 4)
    end,

    ["the shop mends the broken chitin, all of it, for MEND meat a layer by depth"] = function(t)
        local Shop = Game.Shop
        local g = inShop(1)
        t.eq(g.mode, "shop")
        t.eq(Shop.mendCost(g), nil, "whole: nothing to mend")
        g.purse = 500
        t.eq(g:shopMend(), false)
        t.eq(g.purse, 500)
        local factor = Shop.priceFactor(g.wave, g.threat or 0)
        g.chitin = 0
        local cost, broken = Shop.mendCost(g)
        t.eq(broken, 20)
        t.eq(cost, math.floor(Shop.MEND * 2 * factor + 0.5), "two layers")
        t.ok(cost < Shop.price(g, "pearl_spit", 1) / 2, "small beside a common card: " .. cost)
        t.eq(cost, math.floor(Shop.REROLL * factor + 0.5), "a whole start's bar: a first reroll's price")
        g.chitin = 10
        local half = Shop.mendCost(g)
        t.eq(half, math.floor(Shop.MEND * factor + 0.5), "half as much broken")
        g.purse = half - 1
        t.eq(g:shopMend(), false, "short of meat")
        t.eq(g.chitin, 10); t.eq(g.purse, half - 1)
        g.purse = half + 3
        local ok, mended = g:shopMend()
        t.ok(ok); t.eq(mended, 10)
        t.eq(g.chitin, g.stats.chitinMax, "mended"); t.eq(g.purse, 3, "paid")
        local row = g.run.choices[#g.run.choices]
        t.eq(row.event, "mend"); t.eq(row.price, half)
        -- Deeper, it costs more, as the cards do.
        g.chitin = 0
        g.wave = 9
        t.ok(Shop.mendCost(g) > cost, "by depth")
        -- A boss's spoils sell no mending.
        local s = H.started(3)
        s.chitin, s.purse = 0, 500
        Shop.openSpoils(s)
        t.eq(s:shopMend(), false)
        t.eq(s.chitin, 0)
    end,

    ["each Hide card grown gives 10 max health, and moving it out and back heals nothing"] = function(t)
        local Pool, Body = require("pool"), require("body")
        t.eq(Health.PART_HP.HIDE, 10)
        t.eq(Health.PART_HP.BELLY, nil, "the Belly gives none (W73)")
        local a, b = Body.MEMBERS.HIDE[1], Body.MEMBERS.HIDE[2]
        local g = inShop(5)
        g.run.bosses = 1                            -- (the Hide opens at the first molt: body.lua)
        g.tray = {}
        g.hp = 20
        Pool.take(g, a); Game.applyUpgrades(g)
        t.eq(g.stats.hpMax, 60); t.eq(g.hp, 30, "new health arrives filled")
        Pool.take(g, b); Game.applyUpgrades(g)
        t.eq(g.stats.hpMax, 70); t.eq(g.hp, 40)
        for _ = 1, 3 do
            t.ok(g:shopToTray(a))
            t.eq(g.stats.hpMax, 60); t.eq(g.hp, 30)
            t.ok(g:shopFromTray(#g.tray))
            t.eq(g.stats.hpMax, 70); t.eq(g.hp, 40, "back as it was, no free heal")
        end
        g.hp = 5                                    -- less than the card holds: never the end of the run
        t.ok(g:shopToTray(a))
        t.eq(g.hp, 1)
        t.ok(g:shopFromTray(#g.tray))
        t.eq(g.hp, 5, "and nothing gained by it")
        Health.heal(g, 999)
        t.eq(g.hp, 70); t.eq(g.hpDebt, nil)
        local belly = Body.MEMBERS.BELLY[1]
        Pool.take(g, belly); Game.applyUpgrades(g)
        t.eq(g.stats.hpMax, 70, "a Belly card adds none")
    end,

    ["the Hide's text and a Hide card's inspect say the health; a Belly card's don't"] = function(t)
        local Lang, Inspect, Body = require("lang"), require("inspect"), require("body")
        t.ok(Lang.t("part.hide.job"):find("+10 max health", 1, true))
        t.ok(not Lang.t("part.belly.job"):find("health", 1, true))
        local function says(id)
            for _, l in ipairs(Inspect.card(nil, id, 1).lines or {}) do
                if tostring(l.text):find("max health", 1, true) then return true end
            end
            return false
        end
        t.ok(says(Body.MEMBERS.HIDE[1]), "a Hide card")
        t.ok(not says(Body.MEMBERS.BELLY[1]), "a Belly card")
    end,

    ["the critical warning starts a hit from the end, whatever the most"] = function(t)
        local Clarity = require("clarity")
        t.eq(Clarity.low(20, 50), 2); t.eq(Clarity.low(21, 50), 1)
        t.eq(Clarity.low(25, 50), 1); t.eq(Clarity.low(26, 50), 0)
        t.eq(Clarity.low(25, 100), 2, "a quarter still, where that is more"); t.eq(Clarity.low(26, 100), 1)
    end,
}
