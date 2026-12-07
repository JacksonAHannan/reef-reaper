-- Phases 3 and 3b: eating and growth, the wave-end picks (mutations,
-- trophies), victory, weapon patterns, evolutions, dash bites, trophy
-- effects and the run summary.
local Game = require("game")
local Stats = require("stats")
local Pool = require("pool")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function playerGlobs(g)
    local n = 0
    for _, b in ipairs(g.bullets) do if b.owner == "player" then n = n + 1 end end
    return n
end

local function count(list, pred)
    local n = 0
    for _, x in ipairs(list) do if pred(x) then n = n + 1 end end
    return n
end

-- A lone stationary drone at (cx, cy), already solid.
local function drone(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 1, w = 33, h = 30, state = "cruise", cx = cx, cy = cy, vx = 0, vy = 0 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

-- A quiet scene: no swarm, no auto-fire, the ship hittable.
local function quiet(g)
    H.calm(g)
    g.fireCooldown = math.huge
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 0
    return g
end

return {
    ["meat is growth: levels bank up during a wave"] = function(t)
        local g = quiet(H.started(1))
        -- (The curve with the pace table at 1; with it, times the wave's fish:
        -- test_pace.lua.)
        local Waves = require("waves")
        local table_ = Waves.BUDGET_BY_WAVE
        Waves.BUDGET_BY_WAVE = { 1 }
        local n1, n2, n9 = Game.levelNeed(1, 1), Game.levelNeed(2, 1), Game.levelNeed(9, 1)
        local w2, w12 = Game.levelNeed(1, 2), Game.levelNeed(30, 12)
        Waves.BUDGET_BY_WAVE = table_
        t.eq(n1, 44); t.eq(n2, 44); t.eq(n9, 44,
            "every level of a wave costs the same (so more meat is that much more growth)")
        t.eq(w2, 62); t.eq(w12, 238,
            "and more each wave deeper, as the shop's prices (the owner's pick, 2026-12-01)")
        local need = Game.levelNeed(1, g.wave, g.threat)
        for _ = 1, need - 1 do g.pickups = { H.meatOnPlayer(g) }; g:update(DT, {}) end
        t.eq(g.level, 1); t.eq(g.xp, need - 1)
        g.pickups = { H.meatOnPlayer(g) }; g:update(DT, {})
        t.eq(g.level, 2, "the 44th piece levels up")
        t.eq(g.levelsBanked, 1)
        t.ok(H.hasEvent(g, "levelup"), "levelup event")
        t.eq(g.mode, "playing", "the level waits for the wave's end")
        t.eq(g.meat, need, "every piece eaten is meat to spend too")
    end,

    ["two levels from wave 1's meat (the owner, 2026-12-06), at Threat 0 and at Threat 5"] = function(t)
        -- The meat a new profile's first wave brought in the lab's beginner
        -- yardstick (`lovec lab beginner`, the Spitfin, both skills, at the
        -- level cost of 80 meat: 1.15 to 1.52 levels of wave 1's 158 meat).
        -- A Threat's fish bring that much meat in proportion to their number.
        local Threat = require("threat")
        local fewest, most = 1.15 * 158, 1.52 * 158
        for _, threat in ipairs({ 0, 5 }) do
            local scale = Threat.fishFactor(threat) / Threat.fishFactor(0)
            for _, meat in ipairs({ fewest, most }) do
                local g = quiet(H.started(1))
                g.threat = threat
                g.stats.meatMult, g.threatRules.meat, g.tideRules.meat = 1, 1, 1
                Game.gainMeat(g, math.floor(meat * scale))
                t.eq(g.levelsBanked, 2, string.format("Threat %d: %d meat is two levels of wave 1", threat, math.floor(meat * scale)))
                t.eq(g.level, 3)
            end
        end
    end,

    ["every kill drops meat; a dash bite eats the fish whole for four times its meat"] = function(t)
        local g = quiet(H.started(1))
        local p = g.player
        local a = drone(g, 300, 200)
        H.shootAt(g, a); g:update(DT, {})
        t.eq(count(g.pickups, function(k) return k.kind == "meat" end), 1, "a drone drops one piece")
        g.pickups, g.chain = {}, 0
        drone(g, p.x + p.w / 2 - 60, p.y + p.h / 2)
        g:update(DT, { moveX = -1, dash = true })
        H.run(g, Game.DASH_TIME)
        t.eq(count(g.pickups, function(k) return k.kind == "meat" end), 0, "nothing drops")
        t.eq(g.meat, Game.BITE_XP, "four times the drone's meat, eaten at once")
        t.eq(g.run.bites, 1)
        t.eq(#g.aliens, 0)
    end,

    ["a dash bite kills even armoured fish outright"] = function(t)
        local g = quiet(H.started(1))
        local p = g.player
        local a = drone(g, p.x + p.w / 2 + 70, p.y + p.h / 2, 3)
        g:update(DT, { moveX = 1, dash = true })
        H.run(g, Game.DASH_TIME)
        t.ok(not H.contains(g.aliens, a), "bitten")
        t.eq(g.chitin, g.stats.chitinMax, "a bite costs no chitin"); t.eq(g.hp, g.stats.hpMax)
        t.eq(g.mode, "playing")
    end,

    -- The owner (2026-11-30): "levels from meat let you select from stat
    -- upgrades and then the meat as currency is used to buy body parts".
    ["a cleared wave spends its banked levels, one stat upgrade pick each, then the shop"] = function(t)
        local SB = require("statbuffs")
        local g = H.started(1)
        H.toDraft(g, nil, 2)
        t.eq(g.mode, "draft"); t.eq(g.draft.kind, "stat")
        t.eq(#g.draft.offers, Game.DRAFT_CARDS, "three stat upgrades")
        t.eq(Game.DRAFT_CARDS, 3)
        local seen = {}
        for _, k in ipairs(g.draft.offers) do
            t.ok(SB.DEFS[k], "a stat buff: " .. tostring(k)); t.ok(not seen[k], "distinct"); seen[k] = true
        end
        local k = g.draft.offers[1]
        local ok, id = g:draftPick(1)
        t.ok(ok); t.eq(id, k); t.eq(SB.count(g, k), 1, "stacked")
        t.eq(g.mode, "draft", "a second level, a second pick")
        t.eq(g.levelsBanked, 1)
        g:draftPick(1)
        t.eq(g.mode, "shop", "then the shop")
        t.eq(#g.run.picks, 0, "levels grow no cards")
        g:shopLeave()
        t.eq(g.mode, "tide", "no boss fell: the tide for wave 2")
        H.calmTide(g)
        t.eq(g.mode, "playing", "then wave 2")
        t.eq(g.wave, 2)
    end,

    -- Regression (playtest, 2026-11-29: "when a wave ends and you have a
    -- chance to get the meat ... the projectiles are frozen on the screen").
    ["globs still flying when a wave ends fly on and away, not freeze"] = function(t)
        local g = H.started(1)
        H.calm(g)
        g.fireCooldown = math.huge
        g.budgetLeft, g.aliens = 0, {}
        local glob = { x = 470, y = 400, w = 8, h = 8, owner = "player", vx = 0, vy = -640, damage = 1 }
        g.bullets = { glob }
        g:update(DT, {})
        t.eq(g.mode, "waveclear", "the wave ended")
        local y0 = glob.y
        H.run(g, 0.1)
        t.eq(g.mode, "waveclear")
        t.ok(glob.y < y0 - 40, "the glob flew on (" .. math.floor(y0 - glob.y) .. " px)")
        H.run(g, 1.0)
        t.eq(#g.bullets, 0, "and left the water")
    end,

    ["a boss's spoils: a grown card's upgrade, free, instead of a card"] = function(t)
        local g = H.startAtWave(2)
        Pool.take(g, "venom_glands")
        g.bossPickDue = true
        H.toDraft(g, nil, 0)
        t.ok(g.shop and g.shop.spoils, "the spoils")
        g.purse = 0
        t.ok(Game.Shop.freeUpgrade(g), "an upgrade is free here")
        t.ok(g:shopUpgrade("venom_glands"), "upgraded for nothing")
        t.eq(Pool.tier(g, "venom_glands"), 2)
        t.eq(#g.shop.offers, 0, "it was the take: the cards go")
        t.ok(not Game.Shop.freeUpgrade(g), "and the next upgrade costs meat")
    end,

    -- Its spoils open in the shop's layout (the owner's pick, 2026-12-01).
    -- (Every level's pick first, 2026-12-04, the owner's pick: then the spoils.)
    ["a boss's fall opens its spoils after the levels' picks: rare or epic, free, one taken"] = function(t)
        local g = H.startAtWave(2)
        g.bossPickDue = true                   -- as bossDefeated sets it (test_boss.lua)
        H.toDraft(g, nil, 1)
        t.eq(g.mode, "draft", "the level's pick first"); t.eq(g.draft.kind, "stat")
        g:draftPick(1)
        t.eq(g.mode, "shop"); t.ok(g.shop.spoils, "the boss's spoils")
        t.ok(not g:shopGrow(), "no GROW in the spoils")
        t.eq(#g.shop.offers, Game.Shop.SPOILS)
        for i, id in ipairs(g.shop.offers) do
            t.ok(Pool.rarity(id) ~= "common", "rare or epic only: " .. id)
            t.eq(Game.Shop.offerPrice(g, i), 0, "free")
        end
        t.eq(g.shop.tides, nil, "no water chosen here")
        g.purse = 0
        local ok, id = g:shopBuyToTray(1)
        t.ok(ok, "taken for nothing")
        t.eq(g.tray[#g.tray].id, id)
        t.eq(g.run.picks[#g.run.picks], id)
        t.eq(#g.shop.offers, 0, "the rest go")
        t.ok(not g:shopReroll(), "nothing left to reroll")
        t.eq(g.levelsBanked, 0, "the boss's spoils spend no level (it was picked before them)")
        g:shopLeave()
        t.eq(g.mode, "shop"); t.ok(not g.shop.spoils, "then the shop")
        t.ok(not g:shopGrow(), "with no level waiting in it")
        H.calmTide(g)
        t.eq(g.mode, "playing"); t.eq(g.wave, 3)
        H.toDraft(g, nil, 0)
        t.eq(g.mode, "shop", "no levels and no boss: no picks at all, just the shop")
        H.calmTide(g)
        t.eq(g.wave, 4)
    end,

    ["rerolls spend the run's supply"] = function(t)
        local g = H.started(1)
        H.toDraft(g, nil, 3)
        local first = table.concat(g.draft.offers, ",")
        t.ok(g:draftReroll())
        t.ok(table.concat(g.draft.offers, ",") ~= first, "new cards")
        t.eq(g.rerolls, Game.REROLLS_PER_RUN - 1)
        g:draftPick(1)
        t.eq(g.rerolls, Game.REROLLS_PER_RUN - 1, "the supply carries over between picks")
        for _ = 2, Game.REROLLS_PER_RUN do t.ok(g:draftReroll()) end
        t.ok(not g:draftReroll(), "none left")
    end,

    ["rerolls never change the swarm"] = function(t)
        local a, b = H.toDraft(H.started(4)), H.toDraft(H.started(4))
        b:draftReroll(); b:draftReroll()
        a:draftSkip(); b:draftSkip()
        t.eq(a.rng.state, b.rng.state, "enemy randomness is untouched by the draft")
    end,

    ["skipping an item pick spends its level"] = function(t)
        local g = H.toDraft(H.started(1), nil, 1)
        t.ok(g:draftSkip())
        t.eq(g.levelsBanked, 0)
        H.calmTide(g)
        t.eq(g.mode, "playing"); t.eq(g.wave, 2)
        t.eq(next(g.upgrades), nil)
    end,

    ["new chitin arrives grown"] = function(t)
        -- (Ported to the new cards at the phase D cleanup.)
        local g = H.toDraft(H.started(1), { "quill_trail" })
        g:draftPick(1)
        local base = g.stats.chitinMax
        t.eq(g.chitin, base)
        H.calmTide(g)                            -- (at full health: Calm Waters pays Pearls, heals nothing)
        g.chitin, g.chitinWait = 0, 1e9         -- (none regrowing meanwhile)
        H.toDraft(g, { "bone_shards" })
        g:draftPick(1)
        -- Two Shell cards: Living Reef (Shell rank 2) adds chitin of its own.
        local LAYER = require("health").LAYER
        t.eq(g.stats.chitinMax, base + LAYER); t.eq(g.chitin, LAYER, "only the new chitin is grown")
    end,

    -- Skipping a level's pick mends a missing layer (the owner, 2026-11-30);
    -- it no longer pays Pearls. Since W52 it heals (health.lua HEAL).
    ["skipping a level's pick heals, and takes no stat buff"] = function(t)
        local g = H.toDraft(H.started(1), nil, 3)
        g.hp = g.stats.hpMax - 5
        t.eq(g:skipReward(), "chitin")
        t.ok(g:draftSkip())
        t.eq(next(g.statBuffs or {}), nil, "no stat buff")
        t.eq(g.hp, g.stats.hpMax, "healed, never past the most")
        t.eq(g.levelsBanked, 2, "for one level")
        t.eq(g.mode, "draft", "the next banked level is still a pick")
        t.ok(H.hasEvent(g, "shieldup"))
        t.eq(g:skipReward(), nil, "now whole: no heal")
        g:draftSkip()
        t.eq(g.hp, g.stats.hpMax, "never past the most")
        t.eq(g.run.bonusPearls, nil, "skips pay no Pearls")
    end,

    ["Pearls from skips are paid with the run"] = function(t)
        local Save = require("save")
        local run = { wavesCleared = 0, bosses = 0, kills = 0, result = "dead" }
        local base = Save.payout(run)
        run.bonusPearls = 6
        t.eq(Save.payout(run), base + 6)
    end,

    ["a boss pick's skip pays nothing"] = function(t)
        local g = H.toDraft(H.started(1), nil, 0)
        g.draft = { kind = "boss", offers = { "heavy_rounds" }, variants = {}, tiers = {} }
        g.hp = 40
        t.eq(g:skipReward(), nil)
        g:draftSkip()
        t.eq(g.hp, 40)
    end,

    ["banish: the card leaves the run's pool and a new one takes its place"] = function(t)
        local g = H.toDraft(H.started(1), { "gorge" }, 3)
        g:draftReroll(); g.rerolls = Game.REROLLS_PER_RUN       -- a card pick's own offers
        t.eq(g.banishes, Game.BANISHES_PER_RUN)
        local gone = g.draft.offers[2]
        local others = { g.draft.offers[1], g.draft.offers[3] }
        t.ok(g:draftBanish(2))
        t.eq(g.banishes, Game.BANISHES_PER_RUN - 1)
        t.ok(g.draft.offers[2] and g.draft.offers[2] ~= gone, "a new card in its place")
        t.eq(g.draft.offers[1], others[1]); t.eq(g.draft.offers[3], others[2], "the others stay")
        t.eq(#g.draft.offers, 3); t.ok(g.draft.tiers[2] and g.draft.variants, "dressed")
        t.eq(g.mode, "draft", "still the same pick")
        for _ = 1, 40 do
            g:draftReroll(); g.rerolls = 3
            for _, id in ipairs(g.draft.offers) do t.ok(id ~= gone, "never offered again: " .. gone) end
        end
        t.ok(g:draftBanish(1)); t.eq(g.banishes, 0)
        t.ok(not g:draftBanish(1), "none left")
    end,

    ["a run can start from where the title's creature was swimming"] = function(t)
        local g = Game.new({ seed = 1 })
        g:placePlayer(300, 280)                  -- swimming in the title's window
        g:keypressed("return")
        g:placePlayer(300, 280)                  -- main.lua hands the position over
        local p = g.player
        t.near(p.x + p.w / 2, 300, 1e-9); t.near(p.y + p.h / 2, 280, 1e-9)
        g:placePlayer(-50, 5000)
        t.near(p.x, g.world.left, 1e-9, "kept inside the arena")
        t.near(p.y + p.h, g.world.zoneBottom, 1e-9, "and above the floor")
    end,

    ["beating the last wave's boss wins the run without picks"] = function(t)
        local Boss = require("boss")
        local g = H.startAtWave(Game.LAST_WAVE)
        g.levelsBanked = 2
        g.budgetLeft, g.aliens = 0, {}
        g:update(DT, {})
        H.run(g, 2.1)
        -- Its banked levels are spent first (the user's playtest notes,
        -- 2026-11-29), then the boss.
        t.eq(g.mode, "draft", "the picks come before the boss")
        g:draftSkip(); g:draftSkip()
        t.eq(g.mode, "playing", "the last wave leads to its boss")
        t.eq(g.boss and g.boss.kind, Boss.ORDER[3], "the last depth's boss")
        local b = g.boss
        local Dread = require("dreadsquid")
        t.eq(b.rig, Dread, "the Dread Squid (shipped, 2026-12-06)")
        b.entering = 0                                   -- skip its entrance
        g.player.invulnerable = 99
        -- It is beaten through its Embrace: three bites on the eye, then
        -- its finale (dreadsquid.lua; the old squid fell to a last shot).
        b.parts.eye.hp = b.parts.eye.max * 0.09         -- (its acts pass, then the Embrace)
        for _ = 1, math.floor(15 / DT) do
            if b.embrace then break end
            b.parts.eye.hp = math.min(b.parts.eye.hp, b.parts.eye.max * 0.09)
            g:update(DT, {})
        end
        t.ok(b.embrace, "the Embrace")
        for _ = 1, require("bosskit").T.channel.bites do Dread.onBite(b, b.parts.eye) end
        H.run(g, Dread.T.finale + 0.5)
        t.eq(g.boss, nil, "beaten")
        H.run(g, Game.BOSS_CLEAR_DELAY + 0.1)
        t.eq(g.mode, "victory")
        t.eq(g.run.result, "won")
        t.eq(g.run.wavesCleared, Game.LAST_WAVE)
        g:keypressed("space")
        t.eq(g.mode, "victory", "the Bomb key does not restart")
        g:keypressed("return")
        t.eq(g.mode, "playing"); t.eq(g.wave, 1)
        t.eq(next(g.upgrades), nil); t.eq(next(g.items), nil)
        t.eq(g.level, 1); t.eq(g.meat, 0); t.eq(g.rerolls, Game.REROLLS_PER_RUN)
    end,

    -- The user's diagnosis (2026-11-29): "The triple and double shot were just
    -- always going to be the strongest build". Extra shots now add.

    ["a piercing glob hits each fish in its path once"] = function(t)
        local g = quiet(H.give(H.started(1), "pierce", 1))
        local low, high = drone(g, 300, 330, 3), drone(g, 300, 200, 3)
        g.bullets[1] = { x = 296, y = 380, w = 9, h = 24, owner = "player", vx = 0, vy = -640,
            damage = 1, pierce = 1, hits = {} }
        H.run(g, 0.5)
        t.eq(low.hp, 2, "the first fish is hit once, not once per tick")
        t.eq(high.hp, 2, "the glob carries on into the second")
        t.eq(playerGlobs(g), 0, "and stops there")
    end,

    ["meat's fractions carry over to later pieces"] = function(t)
        -- (Ported from Gorge to the stat buffs at the phase D cleanup: five
        -- Hungrier, +50% meat.)
        local StatBuffs = require("statbuffs")
        local g = H.started(1)
        for _ = 1, 5 do StatBuffs.take(g, "hungrier", 1) end
        Game.applyUpgrades(g)
        g = quiet(g)
        g.pickups = { H.meatOnPlayer(g) }; g:update(DT, {})
        t.eq(g.meat, 1, "one piece at +50% is one and a half: one now")
        g.pickups = { H.meatOnPlayer(g) }; g:update(DT, {})
        t.eq(g.meat, 3, "the half carries over: two pieces are three")
    end,

    ["Ink Gland: a dash wipes enemy shots where it began"] = function(t)
        local g = quiet(H.giveItem(H.started(1), "ink_gland"))
        local p = g.player
        local near = { x = p.x + 40, y = p.y, w = 9, h = 9, owner = "alien", vx = 0, vy = 0 }
        local far = { x = p.x + 400, y = p.y - 300, w = 9, h = 9, owner = "alien", vx = 0, vy = 0 }
        g.bullets = { near, far }
        g:update(DT, { moveX = -1, dash = true })
        t.ok(not H.contains(g.bullets, near), "the nearby shot is gone")
        t.ok(H.contains(g.bullets, far), "a distant one is not")
        t.ok(H.hasEvent(g, "ink"))
    end,

    -- Every creature draws meat in from twice its reach, slowly (the user's
    -- playtest notes, 2026-11-29); Lure Light from farther, faster.
    ["meat near you drifts in"] = function(t)
        local function reach(k, seconds)
            local g = quiet(H.started(1))
            local p = g.player
            local r = g.stats.pickupRadius
            g.pickups = { { kind = "meat", cx = p.x + p.w / 2 + r * k, cy = p.y + p.h / 2, vx = 0, vy = 0, t = 0, phase = 0 } }
            H.run(g, seconds or 0.5)
            return g.meat
        end
        t.eq(reach(1.6, 1), 1, "near meat drifts in")
        t.eq(reach(2.5, 1), 0, "farther meat does not")
    end,

    ["the run summary counts kills, bites, best chain, time and meat"] = function(t)
        local g = H.started(1)
        local formed = H.settle(g)
        t.ok(g.run.time > 0, "time runs during play")
        for i = 1, 3 do H.shootDead(g, formed[i]); g:update(DT, {}) end
        t.eq(g.run.kills, 3); t.eq(g.run.bestChain, 3); t.eq(g.run.bites, 0)
        H.run(g, 2.0)
        H.shootDead(g, formed[4]); g:update(DT, {})
        t.eq(g.run.bestChain, 3, "the best chain is kept")
        g.pickups = { H.meatOnPlayer(g) }
        g:update(DT, {})
        t.ok(g.meat >= 1, "eaten meat is counted")
        local p = g.player
        H.lastHit(g); g.bombCharge = 0
        H.shootPlayer(g); p.invulnerable, p.dashSafe = 0, 0
        g:update(DT, {})
        t.eq(g.mode, "gameover"); t.eq(g.run.result, "dead"); t.eq(g.run.wavesCleared, 0)
    end,
}
