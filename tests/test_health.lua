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

-- The chitin kept from regrowing (a test's own numbers).
local function still(g) g.chitinWait = 1e9; return g end

local function shot(g)
    g.player.invulnerable = 0
    H.shootPlayer(g)
    g:update(DT, {})
end

return {
    ["a run starts whole: 100 health and 20 chitin"] = function(t)
        t.eq(Stats.BASE.hpMax, 100); t.eq(Stats.BASE.chitinMax, 2 * Health.LAYER, "the two layers it started with")
        local g = H.started(1)
        t.eq(g.hp, 100); t.eq(g.chitin, 20); t.eq(g.spare, 0)
    end,

    ["the chitin soaks a hit first; what it cannot soak comes off the health"] = function(t)
        local g = quiet(H.started(1))
        shot(g)                                       -- a fish's shot: 15
        t.eq(g.mode, "playing")
        t.near(g.chitin, 20 - 15, 1e-6, "the chitin took it all")
        t.eq(g.hp, 100, "the health untouched")
        local e = H.hasEvent(g, "shieldbreak")
        t.ok(e and e.damage == 15 and e.hurt == 0, "a crack, nothing hurt")
        shot(g)
        t.near(g.chitin, 0, 1e-6, "the chitin broke")
        t.near(g.hp, 100 - 10, 1e-6, "the 10 it could not soak")
        shot(g)
        t.near(g.hp, 75, 1e-6, "no chitin: the whole hit")
        local L = g.run.hits
        t.eq(L.counts["cracked chitin"], 1); t.eq(L.counts["chitin+health"], 1); t.eq(L.counts["health"], 1)
        t.near(L.taken.chitin, 20, 1e-6); t.near(L.taken.health, 25, 1e-6, "the run's log: the damage taken")
    end,

    ["the chitin regrows once unhit for REGROW_DELAY s, REGROW_RATE a second"] = function(t)
        local g = quiet(H.started(1))
        shot(g); shot(g)                              -- (broken)
        t.near(g.chitin, 0, 1e-6)
        H.run(g, Health.REGROW_DELAY - 0.1)
        t.near(g.chitin, 0, 1e-6, "still bare just before the delay")
        H.run(g, 0.1 + 1)
        t.near(g.chitin, Health.REGROW_RATE * 1, Health.REGROW_RATE * 2 * DT + 1e-6, "a second of regrowth")
        shot(g)                                       -- a hit starts the wait again
        local after = g.chitin
        H.run(g, Health.REGROW_DELAY - 0.1)
        t.near(g.chitin, after, 1e-6, "the wait began again")
        H.run(g, 0.1 + 20 / Health.REGROW_RATE + 0.1)
        t.eq(g.run.hits.counts["health"] or 0, 0, "(no other hit: " .. tostring(g.mode) .. ")")
        t.near(g.chitin, g.stats.chitinMax, 1e-6, "whole, and never past its most")
        t.near(g.hp, 85, 1e-6, "the third hit: 10 soaked by the regrown chitin, 5 off the health")
        local hp = g.hp
        H.run(g, 10)
        t.eq(g.hp, hp, "health never regrows on its own")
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
        local q = still(quiet(H.started(1)))
        q.chitin = 0
        local p = q.player
        local a = { type = "drone", hp = 1, maxHp = 1, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
            cx = p.x + p.w / 2, cy = p.y + p.h / 2, form = 1 }
        a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
        q.aliens[#q.aliens + 1] = a
        q:update(DT, {})
        t.near(q.hp, 75, 1e-6, "a ram: 25")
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
        t.eq(g.spare, 0); t.eq(g.chitin, 20); t.eq(g.hp, 100)
        t.ok(g.spareTook, "the spare went (Coral Heart reads it)")
    end,

    ["at no health the Jaw rescues, leaving a sliver; without a charge the hit is fatal"] = function(t)
        local g = still(quiet(H.started(1, "moray")))
        g.hp, g.chitin = 10, 0
        g.bombCharges = 1
        shot(g)
        t.eq(g.mode, "rescue", "the rescue window opens")
        t.eq(g.hp, 0)
        g:update(DT, { bomb = true })
        t.eq(g.mode, "playing", "rescued")
        t.eq(g.hp, 1, "saved at a sliver")
        t.ok(g.player.invulnerable > 0)
        local h = still(quiet(H.started(1)))
        h.hp, h.chitin, h.bombCharges, h.molts = 10, 0, 0, 0
        shot(h)
        t.eq(h.mode, "gameover")
        t.eq(Game.causeCode(h.run.cause), "shot", "the cause of death kept")
        local soft = still(quiet(H.started(1)))
        soft.hp, soft.chitin, soft.bombCharges = 20, 0, 0
        shot(soft)
        t.eq(soft.mode, "playing", "a hit that leaves health is no end")
        t.near(soft.hp, 5, 1e-6)
    end,

    ["the shop heals a share of the most between waves, never past it; a boss's spoils do not"] = function(t)
        local g = H.started(1)
        g.hp = 40
        H.toDraft(g, nil, 0)
        g:draftSkip()
        for _ = 1, 10 do
            if g.mode == "shop" then break end
            if g.mode == "draft" then g:draftSkip() end
        end
        t.eq(g.mode, "shop")
        t.near(g.hp, 40 + 100 * Health.SHOP_HEAL, 1e-6, "30% of the most")
        t.near(g.shop.healed, 30, 1e-6)
        local f = H.started(2)
        f.hp = 90
        f.mode = "playing"
        Game.Shop.open(f)
        t.eq(f.hp, 100, "never past the most")
        local s = H.started(3)
        s.hp = 40
        Game.Shop.openSpoils(s)
        t.eq(s.hp, 40, "a boss's spoils heal nothing")
        -- Meat heals nothing.
        local m = quiet(H.started(4))
        m.hp = 50
        m.pickups = { H.meatOnPlayer(m) }
        m:update(DT, {})
        t.eq(m.hp, 50, "meat is growth, not health")
    end,

    ["what regrew a layer heals: a shard, the skip's reward, Calm Waters"] = function(t)
        local g = quiet(H.started(1))
        g.hp = 50
        local p = g.player
        g.pickups = { { kind = "shield", cx = p.x + p.w / 2, cy = p.y + p.h / 2, vx = 0, vy = 0, t = 0, phase = 0 } }
        g:update(DT, {})
        t.near(g.hp, 50 + Health.SHARD_HEAL, 1e-6, "a chitin shard")
        local d = H.started(1)
        d.hp = 50
        H.toDraft(d, nil, 2)                          -- (two levels: the skip leads to the next pick, not the shop's heal)
        t.eq(d:skipReward(), "chitin", "a skip heals below full health")
        d:draftSkip()
        t.near(d.hp, 50 + Health.HEAL, 1e-6)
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
            g.hp = 50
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
        t.near(g.hp, 50 + want, 1e-6, "5% of the bite's nominal damage, in its own damage: not of 1000")
        t.near(g.run.stolen, want, 1e-6)
        t.near(g.run.damage.bite, 1000, 1e-6, "the damage screen counts its whole health")
        local small = run("harpoon_eel", 1)
        t.near(small.hp, 50 + Health.LIFESTEAL * Health.LIFESTEAL_UNIT * 1 / small.stats.damage, 1e-6,
            "a fish with less left than the bite: its health")
        local c, ca = run("harpoon_eel", 1000, "tyrant")
        local dealt = ca.maxHp - ca.hp
        t.ok(not ca.dead and dealt > 0, "a champion: wounded")
        t.near(c.hp, 50 + Health.LIFESTEAL * Health.LIFESTEAL_UNIT * dealt / c.stats.damage, 1e-6, "what the wound dealt")
        local s = run("moray", 1000)
        t.eq(s.hp, 50, "the Moray's bite heals nothing")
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
        g.hp = 50
        local part
        for _, p in ipairs(b.list) do if not p.core and not p.dead then part = p; break end end
        local hp0 = part.hp
        g.bossBiteAt = {}
        g.dmgSrc = "bite"                             -- (in play the dash bite runs as "bite": game.lua withSrc)
        local x, y, w, h = Boss.box(b, part)
        Traits.api().biteBoss(g, x + w / 2 - 2, y + h / 2 - 2, 4, 4, 1, "dash")
        local dealt = hp0 - part.hp
        t.ok(dealt > 0, "the part bitten")
        t.near(g.hp, 50 + Health.LIFESTEAL * Health.LIFESTEAL_UNIT * dealt / g.stats.damage, 1e-6, "healed, as on a fish")
    end,

    ["Health.layers counts the chitin in old layers, a spare one each"] = function(t)
        local g = H.started(1)
        g.chitin, g.spare = 20, 0; t.eq(Health.layers(g), 2)
        g.chitin = 19.5; t.eq(Health.layers(g), 1)
        g.chitin, g.spare = 5, 1; t.eq(Health.layers(g), 1)
        g.chitin, g.spare = 0, 0; t.ok(Health.bare(g))
        g.hp = 50; t.ok(Health.low(g)); t.ok(Health.wounded(g))
        g.hp = 51; t.ok(not Health.low(g))
    end,

    -- runsave.lua: a run saved by the build before W52 held chitin layers
    -- (state.shields of stats.shieldMax) and no health. It loads, its layers
    -- become its health's share (Health.migrate); nothing is put aside.
    ["a run saved before health loads, its layers as health"] = function(t)
        for left, want in pairs({ [2] = 100, [1] = 67, [0] = 33 }) do
            local g = H.started(1)
            g.mode = "playing"
            local old = {}
            for k, v in pairs(g) do old[k] = v end
            setmetatable(old, nil)
            old.events = nil
            old.hp, old.chitin, old.spare, old.chitinWait = nil, nil, nil, nil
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
}
