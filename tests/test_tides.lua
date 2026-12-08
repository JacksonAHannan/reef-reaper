-- Phase 6: the tide chosen before each wave (tides.lua): Calm Waters, or a
-- riskier tide that pays more.
local Game = require("game")
local Tides = require("tides")
local Pool = require("pool")
local Shop = require("shop")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A run at the tide screen before wave n + 1 (n >= 1), the offer forced.
local function atTide(n, risky)
    local g = H.startAtWave(n)
    g.mode, g.levelsBanked, g.bossPickDue = "draft", 0, false
    g.draft = { kind = "trophy", offers = {} }
    g:draftSkip()
    if g.mode == "shop" then g:shopLeave() end     -- the shop comes first (shop.lua)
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
        t.near(growth(g) / growth(calm), 2.0, 1e-9, "double meat")
    end,

    -- (A new profile meets banish after its first boss: milestones.lua. Until
    -- then Riptide pays a pick reroll in its place, the owner's pick,
    -- 2026-12-05.)
    ["before banish opens, Riptide pays a pick reroll and no banish, and says so"] = function(t)
        local g = atTide(1, "riptide")
        g.run.closed = { banish = true }
        local banishes, rerolls = g.banishes, g.rerolls
        t.ok(g:chooseTide(2))
        t.eq(g.banishes, banishes, "no banish")
        t.eq(g.rerolls, rerolls + 1, "a pick reroll")
        local reward, short = Tides.reward("riptide", g.run.closed)
        for _, text in ipairs({ reward, short }) do
            t.ok(not text:lower():find("banish", 1, true), text)
            t.ok(text:lower():find("pick reroll", 1, true), text)
        end
        reward, short = Tides.reward("riptide")
        for _, text in ipairs({ reward, short }) do
            t.ok(text:lower():find("banish", 1, true), "with banish, as before: " .. text)
            t.ok(not text:lower():find("reroll", 1, true), text)
        end
    end,

    ["Riptide: a banish, then surges that push you and the shots, warned first"] = function(t)
        local g = atTide(1, "riptide")
        local banishes, rerolls = g.banishes, g.rerolls
        g:chooseTide(2)
        t.eq(g.banishes, banishes + 1, "a banish")
        t.eq(g.rerolls, rerolls, "no reroll now")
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

    -- (W70, the owner, 2026-12-08: "the event decision needs more meat to make
    -- it worth it".)
    ["the risky tides pay x2, x1.8 and x1.9 the meat, and say so; Calm none more"] = function(t)
        for id, want in pairs({ calm = 1, blood = 2.0, riptide = 1.8, dark = 1.9 }) do
            t.near(Tides.rules(id).meat, want, 1e-9, id)
            local g = atTide(1, (id ~= "calm") and id or "blood")
            g:chooseTide((id == "calm") and 1 or 2)
            g.pickups = {}
            for _ = 1, 10 do g.pickups[#g.pickups + 1] = H.meatOnPlayer(g) end
            g.meat, g.meatCarry, g.purse = 0, 0, 0
            g:update(DT, {})
            t.near(g.meat + g.meatCarry, 10 * g.stats.meatMult * want, 1e-6, id .. ": the meat eaten")
        end
        for id, said in pairs({ blood = "+100%", riptide = "+80%", dark = "+90%" }) do
            local _, short = Tides.reward(id)
            t.ok(short:find(said, 1, true), id .. " says " .. said .. ": " .. short)
        end
        local _, short = Tides.reward("riptide", { banish = true })
        t.ok(short:find("+80%", 1, true), "before banish opens too")
    end,

    -- (W73, the owner's pick, 2026-12-08: "Calm Waters mends the chitin and
    -- heals its share. Keep its Pearls-at-full rule only when both are full.")
    ["Calm Waters mends the chitin and heals, or pays Pearls with both full"] = function(t)
        local g = atTide(1, "dark")
        local pearls = g.run.bonusPearls or 0     -- the setup's own Calm Waters, at full health
        g.hp, g.chitin = 10, 3
        g:chooseTide(1)
        t.eq(g.tide, "calm"); t.eq(g.hp, 10 + require("health").of(g, require("health").HEAL), "healed")
        t.eq(g.chitin, g.stats.chitinMax, "the chitin mended whole")
        t.eq(g.run.bonusPearls or 0, pearls, "and no Pearls")
        -- Health full, the chitin broken: it mends, no Pearls.
        local c = atTide(1, "dark")
        pearls = c.run.bonusPearls or 0
        c.hp, c.chitin = c.stats.hpMax, 0
        c:chooseTide(1)
        t.eq(c.chitin, c.stats.chitinMax, "mended at full health")
        t.eq(c.run.bonusPearls or 0, pearls, "no Pearls while the chitin was broken")
        -- The chitin whole, the health hurt: it heals, no Pearls.
        local h = atTide(1, "dark")
        pearls = h.run.bonusPearls or 0
        h.hp, h.chitin = 10, h.stats.chitinMax
        h:chooseTide(1)
        t.eq(h.hp, 10 + require("health").of(h, require("health").HEAL))
        t.eq(h.run.bonusPearls or 0, pearls)
        local whole = atTide(1, "dark")
        pearls = whole.run.bonusPearls or 0
        whole.hp, whole.chitin = whole.stats.hpMax, whole.stats.chitinMax
        whole.events = {}
        whole:chooseTide(1)
        t.eq(whole.hp, whole.stats.hpMax)
        t.eq(whole.run.bonusPearls, pearls + Game.SKIP_PEARLS, "Pearls with both full")
        t.ok(H.hasEvent(whole, "skippearls"))
        t.ok(require("lang").t("tide.calm.reward"):find("Mends", 1, true))
    end,

    -- A free upgrade (the user, 2026-11-30; was a rare or epic pick), kept
    -- for the shop (the owner's pick, 2026-12-01; was a screen of its own).
    ["Blood Tide: after the wave, a free upgrade kept for the shop, spent on a card grown"] = function(t)
        local g = atTide(2, "blood")
        g:chooseTide(2)
        local id = "venom_glands"
        Pool.take(g, id)                                             -- a card grown, at I
        local tier = Pool.tier(g, id)
        g.budgetLeft, g.aliens, g.bullets, g.levelsBanked = 0, {}, {}, 0
        g:update(DT, {})
        H.run(g, 2.1)
        t.eq(g.mode, "shop", "straight on to the shop: no screen of its own")
        t.eq(g.freeUpgrades, 1, "one free upgrade kept")
        g.purse = 0
        t.ok(Shop.freeUpgrade(g))
        t.ok(Shop.upgrade(g, id), "upgraded with no meat")
        t.eq(Pool.tier(g, id), tier + 1, "a tier up")
        t.eq(g.freeUpgrades, 0, "spent")
        t.eq(g.purse, 0, "free")
        t.eq(Shop.upgrade(g, id), false, "the next one costs meat again")
        g:shopLeave()
        t.eq(g.mode, "tide", "then the next tide")
    end,

    ["Blood Tide: nothing grown yet, the free upgrade is kept anyway"] = function(t)
        local g = atTide(2, "blood")
        g:chooseTide(2)
        g.tiers = g.tiers or {}
        for _, id in ipairs(Pool.upgradeable(g)) do g.tiers[id] = Pool.MAX_TIER end   -- all at III
        g.budgetLeft, g.aliens, g.bullets, g.levelsBanked = 0, {}, {}, 0
        g:update(DT, {})
        H.run(g, 2.1)
        t.eq(g.mode, "shop", "on to the shop")
        t.eq(g.freeUpgrades, 1, "kept, for a card bought later")
        g:shopLeave()
        t.eq(g.mode, "tide", "then the next tide")
    end,

    -- In the shop (shop.lua): every offer a tier up, free; the first card
    -- bought spends it and the others drop back.
    ["Deep Dark: the next card bought arrives a tier higher, free, once"] = function(t)
        local Shop = Game.Shop
        local g = atTide(2, "dark")
        g:chooseTide(2)
        t.eq(g.tierUp, 1)
        g.budgetLeft, g.aliens, g.bullets, g.levelsBanked = 0, {}, {}, 0
        g:update(DT, {})
        H.run(g, 2.1)
        t.eq(g.mode, "shop")
        local s = g.shop
        for i = 1, #s.offers do
            t.ok(s.tiers[i] >= 2, "card " .. i .. " a tier up")
            t.eq(Shop.offerPrice(g, i), Shop.price(g, s.offers[i], s.tiers[i] - s.gifts[i], s.variants[i]), "the gift is free")
        end
        g.purse = 1000
        local id, before = s.offers[1], {}
        for i = 2, #s.offers do before[i - 1] = s.tiers[i] - s.gifts[i] end
        t.ok(g:shopBuy(1))
        t.ok(Pool.tier(g, id) >= 2, "taken a tier higher")
        t.eq(g.tierUp, 0, "spent")
        for i = 1, #s.offers do t.eq(s.tiers[i], before[i], "the others drop back") end
    end,

    ["a tide lasts its wave"] = function(t)
        local g = atTide(1, "dark")
        g:chooseTide(2)
        t.eq(g.tide, "dark"); t.ok(g.tideRules.dark)
        g.mode, g.levelsBanked, g.bossPickDue = "draft", 0, false
        g.draft = { kind = "trophy", offers = {} }
        g:draftSkip()
        g:shopLeave()
        t.eq(g.mode, "tide", "the next wave asks again")
        g:chooseTide(1)
        t.eq(g.tide, "calm"); t.eq(g.tideRules.dark, false); t.eq(g.tideRules.meat, 1)
    end,

    -- (The Steam Deck audit: the tide and descent screens had no pause, so no
    -- settings or quit until a choice was made.)
    ["the tide screen pauses, and resumes into the same offer"] = function(t)
        local g = atTide(1, "riptide")
        local offer = g.tideOffer
        t.eq(g.mode, "tide")
        g:keypressed("p")
        t.eq(g.mode, "paused")
        g:update(DT, {})
        t.eq(g.mode, "paused", "it stays paused")
        g:keypressed("p")
        t.eq(g.mode, "tide"); t.ok(g.tideOffer == offer, "the same offer")
        t.ok(g:chooseTide(1), "and it can still be chosen")
    end,

    ["every tide says its danger and its reward"] = function(t)
        local Lang = require("lang")
        for id in pairs(Tides.DEFS) do
            for _, part in ipairs({ "name", "danger", "reward", "danger_short", "reward_short" }) do
                t.ok(Lang.has("tide." .. id .. "." .. part), id .. "'s " .. part)
            end
            t.ok(#Tides.name(id) > 0 and #Tides.danger(id) > 0 and #(Tides.reward(id)) > 0, id)
            local r = Tides.rules(id)
            t.ok(r.meat >= 1, id .. ": never less growth")
        end
    end,
}
