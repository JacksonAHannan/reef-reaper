-- Phases 3 and 3b: eating and growth, the wave-end picks (mutations,
-- trophies), victory, weapon patterns, evolutions, dash bites, trophy
-- effects and the run summary.
local Game = require("game")
local Stats = require("stats")
local Upgrades = require("upgrades")
local Items = require("items")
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
        t.eq(Game.levelNeed(1), 10); t.eq(Game.levelNeed(2), 16)
        for _ = 1, 9 do g.pickups = { H.meatOnPlayer(g) }; g:update(DT, {}) end
        t.eq(g.level, 1); t.eq(g.xp, 9)
        g.pickups = { H.meatOnPlayer(g) }; g:update(DT, {})
        t.eq(g.level, 2, "the 10th piece levels up")
        t.eq(g.levelsBanked, 1)
        t.ok(H.hasEvent(g, "levelup"), "levelup event")
        t.eq(g.mode, "playing", "the level waits for the wave's end")
        t.eq(g.meat, 10)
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
        t.eq(g.shields, 1, "a bite costs no chitin")
        t.eq(g.mode, "playing")
    end,

    ["a cleared wave spends its banked levels, one mutation pick each"] = function(t)
        local g = H.started(1)
        H.toDraft(g, { "rapid_fire", "heavy_rounds", "velocity" }, 2)
        t.eq(g.mode, "draft"); t.eq(g.draft.kind, "mutation")
        local ok, id, n = g:draftPick(1)
        t.ok(ok); t.eq(id, "rapid_fire"); t.eq(n, 1)
        t.near(g.stats.fireCooldown, Stats.BASE.fireCooldown * 0.87, 1e-12)
        t.eq(g.mode, "draft", "a second level, a second pick")
        t.eq(g.levelsBanked, 1)
        g:draftPick(1)
        t.eq(g.mode, "tide", "wave 1 earns no trophy: the tide for wave 2")
        H.calmTide(g)
        t.eq(g.mode, "playing", "then wave 2")
        t.eq(g.wave, 2)
        t.eq(#g.run.picks, 2)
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

    ["every other wave ends with a trophy pick"] = function(t)
        local g = H.startAtWave(2)
        H.toDraft(g, nil, 1)
        t.eq(g.draft.kind, "mutation", "levels first")
        g:draftPick(1)
        t.eq(g.mode, "draft"); t.eq(g.draft.kind, "trophy", "then the trophy")
        local ok, id = g:draftPick(1)
        t.ok(ok); t.ok(g.items[id], "the trophy is held")
        t.eq(g.run.trophies[1], id)
        H.calmTide(g)
        t.eq(g.mode, "playing"); t.eq(g.wave, 3)
        H.toDraft(g, nil, 0)
        t.eq(g.mode, "tide", "no levels and an odd wave: no picks at all, just the tide")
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

    ["skipping a mutation pick spends its level"] = function(t)
        local g = H.toDraft(H.started(1), nil, 1)
        t.ok(g:draftSkip())
        t.eq(g.levelsBanked, 0)
        H.calmTide(g)
        t.eq(g.mode, "playing"); t.eq(g.wave, 2)
        t.eq(next(g.upgrades), nil)
    end,

    ["new chitin layers arrive filled"] = function(t)
        local g = H.toDraft(H.started(1), { "hull_plating" })
        g:draftPick(1)
        t.eq(g.stats.shieldMax, 2); t.eq(g.shields, 2)
        g.shields = 0
        H.giveItem(g, "molt_husk")
        t.eq(g.stats.shieldMax, 3); t.eq(g.shields, 1, "only the new layer is filled")
    end,

    ["a level can be sacrificed to regrow a chitin layer"] = function(t)
        local g = H.toDraft(H.started(1), nil, 2)
        t.ok(not g:canDraftChitin(), "not while every layer is whole")
        t.ok(not g:draftChitin())
        g.shields = 0
        t.ok(g:canDraftChitin())
        t.ok(g:draftChitin())
        t.eq(g.shields, 1, "one layer back")
        t.eq(g.levelsBanked, 1, "for one level")
        t.eq(g.mode, "draft", "the next banked level is still a pick")
        t.ok(H.hasEvent(g, "shieldup"))
        g:draftChitin()
        t.eq(g.shields, 1, "never past the maximum")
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
        t.eq(g.mode, "playing", "the last wave leads to its boss")
        t.eq(g.boss and g.boss.kind, "tidemother")
        local b = g.boss
        b.entering, b.cy = 0, b.targetY                  -- skip its entrance
        for _, part in ipairs(b.list) do
            if not part.core then part.hp, part.dead = 0, true end
        end
        b.parts.core.hp = 0.5
        local x, y, w, h = Boss.box(b, b.parts.core)
        g.player.invulnerable = 99
        g.bullets = { { x = x + w / 2 - 4, y = y + h / 2 - 4, w = 8, h = 8, owner = "player", vx = 0, vy = 0, damage = 1 } }
        g:update(DT, {})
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

    ["every maw spits the whole fan: Twin Maws and Spore Sacs multiply"] = function(t)
        local g = H.give(H.started(1), "twin_cannons", 1)     -- 2 maws
        H.give(g, "spread", 1)                                -- a 3-way fan
        H.calm(g)
        g.bullets, g.fireCooldown = {}, 0
        g:update(DT, {})
        t.eq(playerGlobs(g), 6, "two maws with a 3-way fan spit six")

        g = H.give(H.started(1), "twin_cannons", 3)           -- 3 maws
        H.give(g, "spread", 3)                                -- a 5-way fan
        H.calm(g)
        g.bullets, g.fireCooldown = {}, 0
        g:update(DT, {})
        t.eq(playerGlobs(g), 15)
        t.eq(count(g.bullets, function(b) return b.owner == "player" and b.vx ~= 0 end), 12, "four angled per maw")
        local xs = {}
        for _, b in ipairs(g.bullets) do
            if b.owner == "player" then
                local x0 = math.floor(b.x + b.w / 2 - b.vx * DT + 0.5)   -- where it left the maw
                xs[x0] = (xs[x0] or 0) + 1
            end
        end
        local origins = 0
        for _, n in pairs(xs) do origins = origins + 1; t.eq(n, 5, "each maw fires straight plus four") end
        t.eq(origins, 3, "from three maws")
    end,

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

    ["Skewer: maxed Barbed Spines plus Barbed Tongue splash acid"] = function(t)
        local g = H.give(H.started(1), "pierce", 5)
        t.ok(not g.weapon.skewer, "no evolution without the trophy")
        H.giveItem(g, "barbed_tongue")
        t.ok(g.weapon.skewer, "evolved")
        quiet(g)
        local target = drone(g, 300, 200, 5)
        local near, far = drone(g, 354, 200, 5), drone(g, 440, 200, 5)
        H.shootAt(g, target)
        g:update(DT, {})
        t.eq(target.hp, 4)
        t.near(near.hp, 5 - Upgrades.SKEWER_SPLASH, 1e-12, "the neighbour is splashed")
        t.eq(far.hp, 5, "fish out of range are not")
    end,

    ["Spore Storm: maxed Spore Sacs plus Spore Pod burst rings"] = function(t)
        local g = H.give(H.started(1), "spread", 5)
        H.giveItem(g, "spore_pod")
        t.ok(g.weapon.sporeStorm)
        quiet(g)
        g.ringTimer = DT / 2
        g:update(DT, {})
        t.eq(playerGlobs(g), Upgrades.SPORE_RING_GLOBS)
        t.ok(H.hasEvent(g, "sporering"))
        t.near(g.ringTimer, Upgrades.SPORE_RING_EVERY, 1e-9)
    end,

    ["Living Carapace: a chitin crack sets off a free Bomb"] = function(t)
        local g = H.give(H.started(1), "hull_plating", 5)
        H.giveItem(g, "molt_husk")
        t.ok(g.weapon.carapace)
        t.eq(g.shields, 7, "1 + 5 layers + Molt Husk")
        quiet(g)
        local p = g.player
        local victim = drone(g, p.x + p.w / 2 + 150, p.y - 60)
        g.bombCharge = 0.5
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.shields, 6)
        local bomb = H.hasEvent(g, "bomb")
        t.ok(bomb and bomb.free, "a free bomb went off")
        t.ok(g.bombCharge >= 0.5, "the Bomb's own charge is not spent")
        t.ok(not H.contains(g.aliens, victim), "it hits fish in range")
    end,

    ["Gluttony's fractions carry over to later pieces"] = function(t)
        local g = quiet(H.give(H.started(1), "salvager", 1))
        for _ = 1, 5 do g.pickups = { H.meatOnPlayer(g) }; g:update(DT, {}) end
        t.eq(g.meat, 6, "five pieces at +20% are six")
    end,

    ["Barbed Tongue: dash kills spray barbs at fish nearby"] = function(t)
        local g = quiet(H.giveItem(H.started(1), "barbed_tongue"))
        local p = g.player
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        drone(g, px + 70, py)
        local bystander = drone(g, px + 70, py - 60, 3)
        g:update(DT, { moveX = 1, dash = true })
        H.run(g, Game.DASH_TIME)
        t.eq(bystander.hp, 3 - Items.BARB_DAMAGE)
    end,

    ["Spore Pod: every 12th kill bursts globs"] = function(t)
        local g = quiet(H.giveItem(H.started(1), "spore_pod"))
        for i = 1, Items.SPORE_POD_EVERY do
            local a = drone(g, 100 + i * 10, 150)
            H.shootAt(g, a); g:update(DT, {})
            if i < Items.SPORE_POD_EVERY then t.eq(playerGlobs(g), 0, "no burst yet at kill " .. i) end
        end
        t.eq(playerGlobs(g), Items.SPORE_POD_GLOBS)
    end,

    ["Second Stomach: two dashes back to back"] = function(t)
        local g = quiet(H.giveItem(H.started(1), "second_stomach"))
        t.eq(g.dashCharges, 2)
        g:update(DT, { moveX = -1, dash = true })
        H.run(g, Game.DASH_TIME + DT)
        g:update(DT, { moveX = 1, dash = true })
        t.ok(H.hasEvent(g, "dash"), "second dash right away")
        t.eq(g.dashCharges, 0)
        g:update(DT, { moveX = 1, dash = true })
        t.ok(not H.hasEvent(g, "dash"), "then empty")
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

    ["Lure Light: meat drifts in from further away"] = function(t)
        local function reach(withLure)
            local g = quiet(H.started(1))
            if withLure then H.giveItem(g, "lure_light"); quiet(g) end
            local p = g.player
            local r = g.stats.pickupRadius
            g.pickups = { { kind = "meat", cx = p.x + p.w / 2 + r * 1.6, cy = p.y + p.h / 2, vx = 0, vy = 0, t = 0, phase = 0 } }
            H.run(g, 0.5)
            return g.meat
        end
        t.eq(reach(false), 0, "out of reach without it")
        t.eq(reach(true), 1, "pulled in with it")
    end,

    ["the run summary counts kills, bites, best chain, time and meat"] = function(t)
        local g = H.started(1)
        local formed = H.settle(g)
        t.ok(g.run.time > 0, "time runs during play")
        for i = 1, 3 do H.shootAt(g, formed[i]); g:update(DT, {}) end
        t.eq(g.run.kills, 3); t.eq(g.run.bestChain, 3); t.eq(g.run.bites, 0)
        H.run(g, 2.0)
        H.shootAt(g, formed[4]); g:update(DT, {})
        t.eq(g.run.bestChain, 3, "the best chain is kept")
        g.pickups = { H.meatOnPlayer(g) }
        g:update(DT, {})
        t.ok(g.meat >= 1, "eaten meat is counted")
        local p = g.player
        g.shields, g.bombCharge = 0, 0
        H.shootPlayer(g); p.invulnerable, p.dashSafe = 0, 0
        g:update(DT, {})
        t.eq(g.mode, "gameover"); t.eq(g.run.result, "dead"); t.eq(g.run.wavesCleared, 0)
    end,
}
