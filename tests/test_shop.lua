-- The shop (shop.lua; the UI overhaul, phase B). The owner, 2026-11-30:
-- "levels from meat let you select from stat upgrades and then the meat as
-- currency is used to buy body parts. So it doubles as experience and
-- currency." A shop after every wave; a full part's card goes to the tray
-- or is sold; pay to upgrade.
local Game = require("game")
local Pool = require("pool")
local Body = require("body")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT
local Shop = Game.Shop

-- A run in its first shop, its offers set (each at I, plain).
local function inShop(offers, seed)
    local g = H.started(seed or 1)
    H.toDraft(g, nil, 0)
    if offers then
        local s = g.shop
        s.offers, s.tiers, s.variants, s.gifts = {}, {}, {}, {}
        for i, id in ipairs(offers) do s.offers[i], s.tiers[i], s.gifts[i] = id, 1, 0 end
    end
    return g
end

-- A new profile's run in its first shop (milestones.lua), its offers set.
local function newShop(offers, seed)
    local g = H.newPlayer(seed or 1)
    H.toDraft(g, nil, 0)
    if offers then
        local s = g.shop
        s.offers, s.tiers, s.variants, s.gifts = {}, {}, {}, {}
        for i, id in ipairs(offers) do s.offers[i], s.tiers[i], s.gifts[i] = id, 1, 0 end
    end
    return g
end

-- A wave's price for amount (wave 1 meat, before depth): at the wave's
-- factor, by depth and, as Shop.FISH_PRICES is on, by its fish, never falling
-- (shop.lua Shop.priceFactor; its own tests below), at Threat 0, where a
-- run starts: the fish factor (threat.lua; 2026-12-06) in it.
local function priced(amount, wave)
    return math.floor(amount * Shop.priceFactor(wave or 1, 0) + 0.5)
end

-- A wave's own factor, before the shop keeps prices from falling.
local function own(wave)
    return (1 + Shop.DEPTH * (wave - 1)) * require("waves").fishScale(wave)
end

-- The first n Fins cards.
local function fins(n)
    local out = {}
    for k = 1, n do out[k] = Body.MEMBERS.FINS[k] end
    return out
end

return {
    ["meat fills the purse as it grows you, and spending takes no level away"] = function(t)
        local g = H.started(1)
        local meat, purse = g.meat, g.purse
        local got = Game.gainMeat(g, 200)
        t.ok(got > 0)
        t.eq(g.purse - purse, g.meat - meat, "the purse fills as the growth does")
        local level, xp = g.level, g.xp
        g.mode = "shop"; g.shop = { rerolls = 0, offers = { "razor_fins" }, tiers = { 1 }, variants = {}, gifts = { 0 } }
        g.purse = 1000
        t.ok(g:shopBuy(1))
        t.eq(g.level, level); t.eq(g.xp, xp, "spending is not growing backwards")
    end,

    ["the shop opens after every wave, holding the world still, then the tide"] = function(t)
        local g = inShop()
        t.eq(g.mode, "shop")
        t.eq(#g.shop.offers, Shop.SIZE, "six offers")
        t.ok(H.hasEvent(g, "shopopen"))
        local x = g.player.x
        H.run(g, 0.5, { moveX = 1 })
        t.eq(g.player.x, x, "the world waits")
        t.ok(g:shopLeave())
        t.eq(g.mode, "tide")
        t.ok(not g:shopLeave(), "only in the shop")
        H.calmTide(g)
        H.toDraft(g, nil, 0)
        t.eq(g.mode, "shop", "and after the next wave")
    end,

    ["buying pays the price and grows the card; short of meat, nothing"] = function(t)
        local g = inShop({ "razor_fins", "acid_wake" })
        local price = Shop.offerPrice(g, 1)
        t.eq(price, priced(Shop.PRICE[Pool.rarity("razor_fins")]), "a wave 1 price")
        t.ok(price > Shop.PRICE[Pool.rarity("razor_fins")], "the wave's fish raise it")
        g.purse = price - 1
        t.ok(not g:shopBuy(1), "short")
        g.purse = price + 5
        local ok, id = g:shopBuy(1)
        t.ok(ok); t.eq(id, "razor_fins")
        t.eq(g.purse, 5, "paid")
        t.ok(Pool.held(g, "razor_fins")); t.eq(Pool.tier(g, "razor_fins"), 1)
        t.eq(#g.shop.offers, 1, "the offer is gone"); t.eq(g.shop.offers[1], "acid_wake")
        t.eq(g.run.picks[#g.run.picks], "razor_fins")
        t.eq(g.paid.razor_fins, price)
        t.ok(H.hasEvent(g, "shopbuy"))
    end,

    -- The owner's bug report (2026-11-30): buying a card beside one with a
    -- variant slid the other along without its variant (the variants list
    -- has holes, which table.remove did not shift past).
    ["an offer that leaves the row takes only its own variant"] = function(t)
        -- (The variants are set a slot at a time, as the shop deals them. A
        -- variant on the third offer alone leaves the list's length at 0, so
        -- table.remove moved nothing: the third card slid left without its
        -- variant, and the fourth slid under it.)
        local function row()
            local g = inShop({ "acid_wake", "glow_decoy", "quill_trail", "remora" })
            local v = {}
            for i, x in ipairs({ false, false, "holo", false }) do v[i] = x or nil end
            g.shop.variants = v
            g.purse = 10000
            return g
        end
        local g = row()
        t.ok(g:shopBuy(1))
        t.eq(g.shop.offers[2], "quill_trail"); t.eq(g.shop.variants[2], "holo", "Quill Trail kept its variant")
        t.eq(g.shop.variants[3], nil, "Remora did not take it")
        local tr = row()
        t.ok(tr:shopBuyToTray(1))
        t.eq(tr.shop.variants[2], "holo", "into the tray, too"); t.eq(tr.shop.variants[3], nil)
        local b = row()
        require("shop").dropOffer(b.shop, 1)                -- (as a banish with nothing left to deal)
        t.eq(b.shop.variants[2], "holo"); t.eq(b.shop.variants[3], nil); t.eq(#b.shop.offers, 3)
    end,

    ["a full part gives its card to the tray; the tray full, the card is sold"] = function(t)
        local f = fins(5)
        local g = inShop({ f[1], f[2], f[3], f[4] })
        g.purse = 10000
        g:shopBuy(1)                                         -- f[1]
        g:shopBuy(1)                                         -- f[2]: the Fins' two places full
        local ok, _, fate, old = g:shopBuy(1)                -- f[3]
        t.ok(ok); t.eq(fate, "tray"); t.eq(old, f[1])
        t.ok(not Pool.held(g, f[1]), "off the body"); t.eq(g.tray[1].id, f[1], "into the tray")
        t.ok(Pool.held(g, f[3]))
        g.tray[2] = { id = f[5], tier = 1, paid = 10 }
        local purse, paid2 = g.purse, g.paid[f[2]]
        local ok2, _, fate2, old2 = g:shopBuy(1)             -- f[4]: the tray is full
        t.ok(ok2); t.eq(fate2, "sold"); t.eq(old2, f[2])
        t.eq(g.purse, purse - g.paid[f[4]] + Shop.sellValue(g, f[2], paid2), "sold for half")
        t.eq(#g.tray, 2)
    end,

    ["selling brings half of all that was paid, from the body or the tray"] = function(t)
        local g = inShop({ "razor_fins" })
        g.purse = 10000
        g:shopBuy(1)
        local cost = Shop.upgradeCost(g, "razor_fins")
        t.ok(g:shopUpgrade("razor_fins"))
        local base = Shop.PRICE[Pool.rarity("razor_fins")]
        t.eq(cost, priced(base), "the upgrade at the wave's price")
        local paid = priced(base) + cost
        t.eq(g.paid.razor_fins, paid)
        local purse = g.purse
        local ok, v = g:shopSell("razor_fins")
        t.ok(ok); t.eq(v, math.floor(paid / 2 + 0.5)); t.eq(g.purse, purse + v)
        t.ok(not Pool.held(g, "razor_fins"), "gone")
        t.ok(not g:shopSell("razor_fins"), "not twice")
        g.tray = { { id = "acid_wake", tier = 2, paid = 40 } }
        local ok2, v2 = g:shopSell(nil, 1)
        t.ok(ok2); t.eq(v2, 20); t.eq(#g.tray, 0)
    end,

    ["a tray card snaps back onto its part, trading places with what is there"] = function(t)
        local f = fins(3)
        local g = inShop({ f[1], f[2] })
        g.purse = 10000
        g:shopBuy(1); g:shopBuy(1)                           -- the Fins' two places full
        g.tray = { { id = f[3], tier = 2, variant = "holo", paid = 77 } }
        local ok, old = g:shopFromTray(1)
        t.ok(ok); t.eq(old, f[1])
        t.ok(Pool.held(g, f[3])); t.eq(Pool.tier(g, f[3]), 2, "its tier kept")
        t.eq(g.variants[f[3]], "holo", "its variant kept"); t.eq(g.paid[f[3]], 77)
        t.eq(g.tray[1].id, f[1], "the other to the tray"); t.eq(g.tray[1].tier, 1)
    end,

    ["upgrading costs the card's price, then twice it; nothing past III"] = function(t)
        local g = inShop({ "razor_fins" })
        g.purse = 10000
        g:shopBuy(1)
        local base = Shop.PRICE[Pool.rarity("razor_fins")]
        local p, p2 = priced(base), priced(2 * base)
        t.eq(Shop.upgradeCost(g, "razor_fins"), p, "I to II")
        t.ok(g:shopUpgrade("razor_fins")); t.eq(Pool.tier(g, "razor_fins"), 2)
        t.eq(Shop.upgradeCost(g, "razor_fins"), p2, "II to III")
        g.purse = p2 - 1
        t.ok(not g:shopUpgrade("razor_fins"), "short")
        g.purse = p2
        t.ok(g:shopUpgrade("razor_fins")); t.eq(Pool.tier(g, "razor_fins"), 3); t.eq(g.purse, 0)
        t.eq(Shop.upgradeCost(g, "razor_fins"), nil)
        g.purse = 10000
        t.ok(not g:shopUpgrade("razor_fins"), "nothing past III")
        t.ok(not g:shopUpgrade("acid_wake"), "only a card grown")
    end,

    ["a reroll costs more each time in a shop, and the next shop starts again"] = function(t)
        local g = inShop()
        g.purse = 10000
        local c1 = Shop.rerollCost(g)
        t.eq(c1, priced(Shop.REROLL))
        local first = table.concat(g.shop.offers, ",")
        t.ok(g:shopReroll())
        t.eq(g.purse, 10000 - c1)
        t.ok(table.concat(g.shop.offers, ",") ~= first, "new cards")
        t.eq(Shop.rerollCost(g), priced(Shop.REROLL + Shop.STEP))
        g.purse = 0
        t.ok(not g:shopReroll(), "short")
        g:shopLeave(); H.calmTide(g); H.toDraft(g, nil, 0)
        t.eq(Shop.rerollCost(g), priced(Shop.REROLL, 2), "back to the start (a depth deeper)")
    end,

    ["banish: the card leaves the run's pool, a new one in its place"] = function(t)
        local g = inShop()
        local gone, others = g.shop.offers[2], { g.shop.offers[1], g.shop.offers[3] }
        local n = g.banishes
        t.ok(g:shopBanish(2))
        t.eq(g.banishes, n - 1)
        t.ok(g.shop.offers[2] and g.shop.offers[2] ~= gone, "a new card")
        t.eq(g.shop.offers[1], others[1]); t.eq(g.shop.offers[3], others[2])
        g.purse = 100000
        for _ = 1, 30 do
            g:shopReroll()
            for _, id in ipairs(g.shop.offers) do t.ok(id ~= gone, "never again: " .. gone) end
        end
        g.banishes = 0
        t.ok(not g:shopBanish(1), "none left")
    end,

    ["prices never fall from one shop to the next, though some waves hold fewer fish"] = function(t)
        local g = inShop({ "barracuda_fang" })
        local dips, price, roll, up = 0, 0, 0, 0
        for w = 1, 40 do
            g.wave = w
            local p, r, u = Shop.price(g, "barracuda_fang", 1), Shop.rerollCost(g), Shop.priceFactor(w)
            t.ok(p >= price, "wave " .. w .. ": " .. p .. " after " .. price)
            t.ok(r >= roll, "the reroll, wave " .. w)
            t.ok(u >= up - 1e-9, "the factor, wave " .. w)
            price, roll, up = p, r, u
            if w > 1 and own(w) < own(w - 1) then dips = dips + 1 end
        end
        t.ok(dips >= 3, "the waves' own factors do fall (" .. dips .. " times)")
    end,

    ["the price factor is the wave's own where it rises, and keeps the run's buying power"] = function(t)
        for w = 1, 3 do t.near(Shop.priceFactor(w), own(w), 1e-9, "wave " .. w .. " rises: unchanged") end
        local a, b = 0, 0
        for w = 1, Shop.FIT_WAVES do a, b = a + math.log(own(w)), b + math.log(Shop.priceFactor(w)) end
        t.near(b, a, 1e-9, "the factors' geometric mean over the run, kept")
        for w = 1, 16 do
            t.near(Shop.fishScale(w) * (1 + Shop.DEPTH * (w - 1)), Shop.priceFactor(w), 1e-9, "the fish scale in it, wave " .. w)
        end
    end,

    ["a stretch that dips shares one price; endless never goes back down"] = function(t)
        local Waves = require("waves")
        local was = Waves.fishScale
        -- (made-up fish: wave 3 holds 0.7 of the others', all of endless a tenth)
        Waves.fishScale = function(n) return (n == 3 and 0.7) or (n > 12 and 0.1) or 1 end
        local ok, err = pcall(function()
            local function d(w) return 1 + Shop.DEPTH * (w - 1) end
            t.near(Shop.priceFactor(1), d(1), 1e-9, "before the dip")
            local shared = Shop.priceFactor(3)
            t.ok(shared < d(2) and shared > d(3) * 0.7, "between the two")
            t.near(Shop.priceFactor(2), shared, 1e-9, "the wave before shares it")
            t.near(Shop.priceFactor(12), d(12), 1e-9, "after the dip, its own")
            t.near(Shop.priceFactor(20), d(12), 1e-9, "endless: no lower than the last")
        end)
        Waves.fishScale = was
        if not ok then error(err, 0) end
    end,

    ["a common card after each of the run's waves"] = function(t)
        local g = inShop({ "barracuda_fang" })
        -- Threat 5 and up, the wave table's own numbers (waves 1-4 half the
        -- fit since 2026-12-06, the owner: "shrink the early waves"; they were
        -- 245, 306, 340, 421, and 421 after waves 5-9)
        local want = { 127, 160, 178, 228, 417, 417, 417, 417, 417, 440, 440, 440 }
        g.threat = 5
        for w = 1, 12 do
            g.wave = w
            t.eq(Shop.price(g, "barracuda_fang", 1), want[w], "Threat 5, wave " .. w)
        end
        -- Threat 0 (the base game's 0.70 of the fish; the owner, 2026-12-06): 0.70 of them
        local base0 = { 89, 112, 125, 159, 292, 292, 292, 292, 292, 308, 308, 308 }
        g.threat = 0
        for w = 1, 12 do
            g.wave = w
            t.eq(Shop.price(g, "barracuda_fang", 1), base0[w], "Threat 0, wave " .. w)
        end
        -- (every Threat's own: the fish factor ramps 0.70 .. 1.00 by Threat 5)
        g.wave = 1
        local prev = 0
        for level = 0, 9 do
            g.threat = level
            local p = Shop.price(g, "barracuda_fang", 1)
            t.ok(p >= prev, "dearer or level with the Threat, " .. level)
            t.near(p / 127, require("threat").fishFactor(level), 0.01, "its fish factor, Threat " .. level)
            prev = p
        end
    end,

    ["the pace table moves the prices only with FISH_PRICES"] = function(t)
        local Waves = require("waves")
        t.eq(Shop.FISH_PRICES, true, "on in the game")
        local g = inShop({ "barracuda_fang" })
        g.wave, g.threat = 5, 5                                -- (Threat 5: the fish factor is 1)
        local was, on = Waves.BUDGET_BY_WAVE, Shop.FISH_PRICES
        local function at(tbl, fish)
            Waves.BUDGET_BY_WAVE, Shop.FISH_PRICES = tbl, fish
            local p, r = Shop.price(g, "barracuda_fang", 1), Shop.rerollCost(g)
            local scale = Waves.fishScale(5)
            Waves.BUDGET_BY_WAVE, Shop.FISH_PRICES = was, on
            return p, r, scale
        end
        local ones, twos = {}, {}
        for i = 1, 12 do ones[i], twos[i] = 1, 2 end
        local p1, r1 = at(ones, false)
        local p2, r2 = at(twos, false)
        t.eq(p2, p1, "off: the prices by depth alone, whatever the fish"); t.eq(r2, r1)
        local p3, r3, scale = at(twos, true)
        local p0 = at(ones, true)
        t.eq(p0, p1, "on, with the table at 1: the same")
        t.ok(scale > 1.5, "the wave holds more fish")
        t.near(p3 / p1, scale, 0.05, "on: the price grows with the fish")
        t.near(r3 / r1, scale, 0.1, "and the reroll")
    end,

    ["prices grow with depth and the wave's fish; a tier up or a variant costs more"] = function(t)
        local g = inShop({ "barracuda_fang" })                -- (a common: Razor Fins is an epic now)
        local base = Shop.PRICE[Pool.rarity("barracuda_fang")]
        local p1 = Shop.price(g, "barracuda_fang", 1)
        t.eq(p1, priced(base, 1), "wave 1")
        for _, w in ipairs({ 5, 9, 12 }) do
            g.wave = w
            t.eq(Shop.price(g, "barracuda_fang", 1), priced(base, w), "wave " .. w)
            t.ok(Shop.price(g, "barracuda_fang", 1) > math.floor(base * (1 + (w - 1) * Shop.DEPTH) + 0.5),
                "more than by depth alone, wave " .. w)
        end
        g.wave = 5
        t.ok(Shop.price(g, "barracuda_fang", 1) > p1, "deeper, dearer (wave 5 against wave 1)")
        g.wave = 1
        t.ok(Shop.price(g, "barracuda_fang", 2) > p1 and Shop.price(g, "barracuda_fang", 3) > Shop.price(g, "barracuda_fang", 2))
        t.ok(Shop.price(g, "barracuda_fang", 2) < 2 * p1, "a tier up: less than buying and upgrading")
        t.ok(Shop.price(g, "barracuda_fang", 1, "foil") > p1, "a variant")
        t.ok(Shop.price(g, "barracuda_fang", 1, nil) < Shop.price(g, "giants_bane", 1), "rarer, dearer")
    end,

    ["the first shop offers cards for the parts open from the start"] = function(t)
        local g = inShop()
        for _, id in ipairs(g.shop.offers) do t.ok(Body.OPENING[Body.slot(id)], id) end
    end,

    -- The owner (2026-11-30) put the tide choice into the shop: leaving is
    -- choosing the next wave's water.
    ["the shop offers the next wave's two tides; leaving by one begins the wave in it"] = function(t)
        local Tides = require("tides")
        local g = inShop()
        local tides = g.shop.tides
        t.eq(#tides, 2); t.eq(tides[1], "calm", "Calm Waters first")
        local risky = false
        for _, id in ipairs(Tides.RISKY) do if tides[2] == id then risky = true end end
        t.ok(risky, "then a riskier one: " .. tostring(tides[2]))
        t.ok(not g:shopLeave(3), "only one of the two")
        t.eq(g.mode, "shop")
        t.ok(g:shopLeave(2))
        t.eq(g.mode, "playing"); t.eq(g.wave, 2); t.eq(g.tide, tides[2], "in the water chosen")
    end,

    ["leaving with no tide goes on to the tide screen, with the shop's two"] = function(t)
        local g = inShop()
        local tides = g.shop.tides
        g:shopLeave()
        t.eq(g.mode, "tide"); t.eq(g.tideOffer[1], tides[1]); t.eq(g.tideOffer[2], tides[2])
    end,

    ["a card can be bought straight into the tray, while a space is free"] = function(t)
        local g = inShop({ "razor_fins", "acid_wake", "ink_gland" })
        g.purse = 10000
        local price = Shop.offerPrice(g, 1)
        t.ok(g:shopBuyToTray(1))
        t.eq(g.purse, 10000 - price, "paid")
        t.ok(not Pool.held(g, "razor_fins"), "not grown")
        t.eq(g.tray[1].id, "razor_fins"); t.eq(g.tray[1].paid, price)
        t.eq(g.shop.offers[1], "acid_wake", "the offer is gone")
        t.ok(g:shopBuyToTray(1))
        t.ok(not g:shopBuyToTray(1), "the tray is full")
        t.ok(g:shopFromTray(1)); t.ok(Pool.held(g, "razor_fins"), "and grows from it")
    end,

    ["a grown card moves to the tray for nothing, and back"] = function(t)
        local g = inShop({ "razor_fins" })
        g.purse = 10000
        g:shopBuy(1)
        g:shopUpgrade("razor_fins")
        local purse = g.purse
        t.ok(g:shopToTray("razor_fins"))
        t.eq(g.purse, purse, "free")
        t.ok(not Pool.held(g, "razor_fins")); t.eq(g.tray[1].tier, 2, "its tier kept")
        t.ok(not g:shopToTray("razor_fins"), "not twice")
        t.ok(g:shopFromTray(1)); t.eq(Pool.tier(g, "razor_fins"), 2)
    end,

    ["a card for a part not grown yet can be neither bought onto it nor grown back"] = function(t)
        local g = inShop({ "evasive" })                   -- a Hide card: Hide grows after the first boss
        g.purse = 10000
        t.ok(not g:shopBuy(1), "the Hide is not grown")
        t.ok(g:shopBuyToTray(1), "into the tray it can go")
        t.ok(not g:shopFromTray(1), "but not onto the body yet")
        g.run.bosses = 1
        t.ok(g:shopFromTray(1), "after the molt")
    end,

    ["a run starts with an empty purse and tray"] = function(t)
        local g = H.started(1)
        t.eq(g.purse, 0); t.eq(#g.tray, 0)
    end,

    -- A new profile's run (the owner's ladder, 2026-12-05): no tray or
    -- banish before the first boss, and plain first shops.
    ["without the tray: a full part sells what it gives up, and nothing goes to a tray"] = function(t)
        local f = fins(3)
        local g = newShop({ f[1], f[2], f[3] })
        t.eq(Shop.traySize(g), 0); t.ok(not Shop.trayFree(g))
        g.purse = 10000
        t.ok(not g:shopBuyToTray(1), "no tray to buy into")
        g:shopBuy(1); g:shopBuy(1)                           -- the Fins' two places full
        t.ok(not g:shopToTray(f[1]), "nor to move a card to")
        local purse, paid = g.purse, g.paid[f[1]]
        local ok, _, fate, old = g:shopBuy(1)
        t.ok(ok); t.eq(fate, "sold"); t.eq(old, f[1])
        t.eq(g.purse, purse - g.paid[f[3]] + Shop.sellValue(g, f[1], paid), "sold for half")
        t.eq(#(g.tray or {}), 0)
    end,

    ["without banish: neither the shop nor a pick banishes, even with one in hand"] = function(t)
        local g = newShop()
        g.banishes = 3
        local first = g.shop.offers[1]
        t.ok(not g:shopBanish(1))
        t.eq(g.shop.offers[1], first); t.eq(g.banishes, 3)
        local d = H.newPlayer(2)
        H.toDraft(d, { "razor_fins", "acid_wake", "venom_glands" }, 1)
        d.banishes = 3
        t.ok(not d:draftBanish(1))
        t.eq(d.draft.offers[1], "razor_fins"); t.eq(d.banishes, 3)
    end,

    -- (Built as proposed on the board: plain is a common that needs no other
    -- card; the shops after waves 1 and 2, rerolls too.)
    ["a new profile's shops after waves 1 and 2 deal plain cards; then the whole pool"] = function(t)
        local later, never = 0, 0
        for seed = 1, 6 do
            local g, all = newShop(nil, seed), inShop(nil, seed)
            g.purse, all.purse = 1000000, 1000000
            for _ = 1, 8 do
                for _, id in ipairs(all.shop.offers) do
                    if not Pool.isPlain(id) then never = never + 1 end
                end
                all:shopReroll()
            end
            for wave = 1, 3 do
                t.eq(g.wave, wave)
                for _ = 1, 8 do
                    for _, id in ipairs(g.shop.offers) do
                        if wave <= Game.PLAIN_WAVES then t.ok(Pool.isPlain(id), "wave " .. wave .. ": " .. id)
                        elseif not Pool.isPlain(id) then later = later + 1 end
                    end
                    t.ok(g:shopReroll())
                end
                if wave < 3 then g:shopLeave(); H.calmTide(g); H.toDraft(g, nil, 0) end
            end
        end
        t.ok(later > 0, "from wave 3, the whole pool")
        t.ok(never > 0, "a profile past its first boss: the whole pool from the first shop")
    end,

    ["a plain card is a common that needs no other card"] = function(t)
        local plain = 0
        for id, d in pairs(require("cards").DEFS) do
            if Pool.isPlain(id) then
                plain = plain + 1
                t.eq(d.rarity, "common", id); t.ok(not d.requires, id)
            end
        end
        t.ok(plain > 40, "enough of them: " .. plain)
        t.ok(not Pool.isPlain("fever_sight"), "a common that needs another card")
    end,
    -- The pity rule counts shops (the owner's pick, 2026-12-08: it counted
    -- level-pick drafts only, which no longer open).
    ["a shop's opening deal counts toward the pity rule; a rare or better clears it"] = function(t)
        local g = inShop()
        g.pityCount = 0
        Shop.open(g)
        local rare = false
        for _, id in ipairs(g.shop.offers) do if Pool.rarity(id) ~= "common" then rare = true end end
        t.eq(g.pityCount, rare and 0 or 1, "one shop counted")
        g.pityCount = Pool.PITY_AFTER
        Shop.open(g)
        rare = false
        for _, id in ipairs(g.shop.offers) do if Pool.rarity(id) ~= "common" then rare = true end end
        t.ok(rare, "after PITY_AFTER shops with none, the deal has a rare or better")
        t.eq(g.pityCount, 0, "and the count clears")
    end,
}
