-- Boss trophies (W60; the owner's picks, 2026-12-07, on the W58 proposal,
-- research/boss-trophies.md; trophies.lua, trophyfx.lua): after every boss
-- three of its trophies are offered and one taken, before its spoils; they
-- need no slot, count toward no family, and stay all run. In place of the
-- grafts (their spoils, pick and save flows are covered here again).
local Trophies = require("trophies")
local TrophyFx = require("trophyfx")
local Pool = require("pool")
local Game = require("game")
local Boss = require("boss")
local Traits = require("traits")
local Health = require("health")
local RunSave = require("runsave")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A run at wave 1 with the trophies given (ids, or "id:deep"), no fish, no
-- shots, nothing firing, whole.
local function grown(list, creature)
    local g = H.started(1, creature)
    H.calm(g)
    g.aliens, g.bullets, g.budgetLeft = {}, {}, 99
    g.fireCooldown = math.huge
    for _, id in ipairs(list or {}) do Trophies.take(g, "trophy:" .. id) end
    Game.applyUpgrades(g)
    H.whole(g)
    g.player.invulnerable = 0
    return g
end

local function fish(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 5000, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    a.maxHp = a.hp
    g.aliens[#g.aliens + 1] = a
    return a
end

local function center(g) return g.player.x + g.player.w / 2, g.player.y + g.player.h / 2 end

-- A fish just above the creature, and a real dash up into it: what the
-- dash's bite dealt (run.damage.bite).
local function dashInto(g, a)
    local x, y = center(g)
    a = a or fish(g, x, y - 60)
    a.cx, a.cy = x, y - 60
    a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
    g.dashCharges = math.max(1, g.dashCharges or 0)
    local before = (g.run.damage and g.run.damage.bite) or 0
    g:update(DT, { moveY = -1, dash = true })
    for _ = 1, 40 do
        if g.player.dashTimer <= 0 then break end
        g:update(DT, {})
    end
    return ((g.run.damage and g.run.damage.bite) or 0) - before, a
end

-- A run at wave 4 with the Lantern Queen up, after its entrance, with no
-- fish and no shots of its own; trophies given.
local function atBoss(list, creature)
    local g = H.startAtWave(4, 1, creature)
    g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
    g:update(DT, {})                          -- the wave ends
    g.waveTimer = 0
    g:update(DT, {})                          -- the boss arrives
    g.player.invulnerable = 999
    g.fireCooldown = math.huge
    local b = g.boss
    b.entering, b.cy = 0, b.targetY
    b.open = 1e9                              -- (open: its armor lets the hits through, bosskit.lua)
    for _, id in ipairs(list or {}) do Trophies.take(g, "trophy:" .. id) end
    Game.applyUpgrades(g)
    return g, b
end

-- A part that can be hit, as the cards' target.
local function part(g)
    for _, p in ipairs(g.boss.list) do
        if not p.dead and not Boss.shielded(g.boss, p) then return Game.partTarget(g.boss, p) end
    end
end

-- A dash bite on part (game.lua biteBoss, "dash"): what it took.
local function biteOn(g, p, amount)
    g.bossBiteAt = {}
    local x, y, w, h = Boss.box(g.boss, p)
    local hp = p.hp
    Traits.api().biteBoss(g, x + w / 2 - 2, y + h / 2 - 2, 4, 4, amount or 10, "dash")
    return hp - p.hp
end

-- A shot of the creature's own (src) on fish or part o: what it took.
local function shotOn(g, o, src, amount)
    local hp = o.hp
    local prev = g.dmgSrc
    g.dmgSrc = src
    Traits.api().damageFish(g, o, amount or 10)
    g.dmgSrc = prev
    return hp - o.hp
end

-- An enemy shot that grazes: swum past close, then gone by (game.lua
-- Game.grazed, called as grazePass would).
local function graze(g)
    local p = g.player
    local b = { x = p.x - 20, y = p.y, w = 9, h = 9, owner = "alien", vx = 0, vy = 0 }
    local hurt = { x = p.x, y = p.y, w = p.w, h = p.h }
    return Game.grazed(g, b, hurt)
end

return {
    -- ---------------------------------------------------------------------
    -- The list, the cards, the offer

    ["fifteen trophies, five a boss, each a card with its name, text and a deepened copy"] = function(t)
        local n = 0
        for _, kind in ipairs(Boss.ORDER) do
            t.eq(#Trophies.BY_BOSS[kind], 5, kind)
            for _, id in ipairs(Trophies.BY_BOSS[kind]) do
                n = n + 1
                local card = "trophy:" .. id
                t.ok(Pool.def(card), card)
                t.ok(require("lang").has("trophy." .. id .. ".name"), id .. " name")
                local text = Pool.text(card, nil, 1)
                t.ok(text and text:find("%d"), id .. " text shows its number: " .. tostring(text))
                t.ok(Pool.def(card .. ":deep"), card .. ":deep")
                t.ok(Pool.name(card .. ":deep"):find("II", 1, true), "a deepened copy says so")
                t.eq(Trophies.DEFS[id].boss, kind)
                t.ok(Pool.def(card).art, id .. " borrows a card's art")
            end
        end
        t.eq(n, 15)
    end,

    ["a deepened copy's number is x1.5 (the jet's wait /1.5)"] = function(t)
        local g = grown({ "barb", "jet" })
        t.eq(Trophies.num(g, "barb"), 3)
        Trophies.take(g, "trophy:barb:deep")
        Trophies.take(g, "trophy:jet:deep")
        t.eq(Trophies.level(g, "barb"), 2)
        t.near(Trophies.num(g, "barb"), 4.5, 1e-9)
        t.near(Trophies.num(g, "jet"), 10 / 1.5, 1e-9, "the jet comes more often")
    end,

    ["a boss offers three of its own, none already grown"] = function(t)
        local g = H.started(1)
        local rng = love.math.newRandomGenerator(7)
        for _, kind in ipairs(Boss.ORDER) do
            local o = Trophies.offers(g, kind, rng)
            t.eq(#o, 3, kind)
            local seen = {}
            for _, card in ipairs(o) do
                local id, deep = Trophies.parse(card)
                t.eq(Trophies.DEFS[id].boss, kind, card)
                t.ok(not deep and not seen[id], "fresh and distinct: " .. card)
                seen[id] = true
            end
        end
        Trophies.take(g, "trophy:barb"); Trophies.take(g, "trophy:fringe")
        for _ = 1, 20 do
            for _, card in ipairs(Trophies.offers(g, "jelly", rng)) do
                local id = Trophies.parse(card)
                t.ok(id ~= "barb" and id ~= "fringe", "not one already grown: " .. card)
            end
        end
        t.eq(Trophies.bossOf("bloom"), "jelly", "a retired boss offers its depth's")
    end,

    ["endless: fewer than three left, the row is filled with deepened copies; none left, none"] = function(t)
        local g = H.started(1)
        local rng = love.math.newRandomGenerator(3)
        for _, id in ipairs({ "eye", "belt", "line", "arms" }) do Trophies.take(g, "trophy:" .. id) end
        local o = Trophies.offers(g, "squid", rng)
        t.eq(#o, 3)
        t.eq(o[1], "trophy:jet", "the one left first")
        for i = 2, 3 do t.ok(select(2, Trophies.parse(o[i])), "then deepened: " .. o[i]) end
        Trophies.take(g, "trophy:jet")
        o = Trophies.offers(g, "squid", rng)
        t.eq(#o, 3)
        for _, card in ipairs(o) do t.ok(select(2, Trophies.parse(card)), "all deepened: " .. card) end
        for _, id in ipairs(Trophies.BY_BOSS.squid) do Trophies.take(g, "trophy:" .. id .. ":deep") end
        t.eq(#Trophies.offers(g, "squid", rng), 0, "every one deepened: nothing left")
    end,

    -- ---------------------------------------------------------------------
    -- The pick: after the boss, before its spoils; DIVE DEEPER; the save

    ["the boss's trophies come first, then its keystone pick"] = function(t)
        local g = H.started(1, "spitfin")
        g.wave, g.run.bosses = 5, 1                       -- (past the first boss: its picks due)
        g.trophyPicks, g.bossPickDue, g.keystoneSpoils, g.levelsBanked = { "jelly" }, true, true, 0
        g.mode = "waveclear"; g.waveTimer = 0; g.budgetLeft = 0; g.aliens = {}
        g:update(DT, {})
        t.eq(g.mode, "draft"); t.eq(g.draft.kind, "trophy")
        t.eq(#g.draft.offers, 3)
        t.ok(not g:draftReroll(), "no reroll of a boss's trophies")
        t.ok(not g:draftSkip(), "no skip: one is taken")
        t.eq(g.mode, "draft")
        local card = g.draft.offers[2]
        g:draftPick(2)
        local id = Trophies.parse(card)
        t.eq(g.trophies[id], 1, "taken: " .. card)
        t.eq(g.run.trophies[1], card)
        t.ok(H.hasEvent(g, "trophy"), "its toast")
        t.ok(g.mode == "shop" or g.mode == "draft", "then on (the keystone pick, or the shop)")
        if g.shop and g.shop.spoils then
            for _, k in ipairs(g.shop.offers) do t.ok(Pool.def(k).keystone, "keystones only: " .. k) end
        end
    end,

    ["the final boss's trophy opens on DIVE DEEPER"] = function(t)
        local g = H.startAtWave(Game.LAST_WAVE)
        g.mode, g.run.result = "victory", "won"
        g.levelsBanked, g.bossPickDue = 0, false
        g.trophyPicks = { "squid" }                       -- (as the Dread Squid's defeat leaves it)
        t.ok(g:diveDeeper())
        t.eq(g.mode, "draft"); t.eq(g.draft.kind, "trophy")
        for _, card in ipairs(g.draft.offers) do t.eq(Pool.def(card).boss, "squid", card) end
        g:draftPick(1)
        t.ok(g.mode ~= "draft" or g.draft.kind ~= "trophy", "on to wave 13's picks")
    end,

    ["a run saved with a graft: the graft goes, one trophy pick a boss beaten, then its wave"] = function(t)
        local g = H.started(1, "spitfin")
        g.mode, g.wave = "playing", 9
        g.run.bosses = 2
        g.trophies = nil                                  -- (a run from before W60)
        g.graft = { id = "graft:spitfin:bell", path = "bell" }
        g.bell = { charges = 1 }
        g.run.grafts = { "graft:spitfin:bell" }
        local text = assert(RunSave.snapshot(g, "wave", "old"))
        local back = assert(RunSave.load(text, Game), "the old run loads")
        Game.resumeCheckpoint(back, "wave")
        t.eq(back.graft, nil, "the graft gone"); t.eq(back.bell, nil); t.eq(back.run.grafts, nil)
        t.eq(back.mode, "draft"); t.eq(back.draft.kind, "trophy")
        t.eq(Pool.def(back.draft.offers[1]).boss, "jelly", "the first boss's first")
        back:draftPick(1)
        t.eq(back.mode, "draft"); t.eq(back.draft.kind, "trophy")
        t.eq(Pool.def(back.draft.offers[1]).boss, "eel", "then the second's")
        back:draftPick(1)
        t.eq(back.mode, "playing", "then its wave")
        t.eq(back.wave, 9)
        t.eq(#back.run.trophies, 2)
        H.run(back, 0.5)
        t.ok(back.hp > 0)
    end,

    ["a run saved with trophies keeps them; one saved before any boss needs nothing"] = function(t)
        local g = grown({ "polyp", "plate" })
        g.mode, g.wave, g.run.bosses = "playing", 6, 1
        local back = assert(RunSave.load(assert(RunSave.snapshot(g, "wave", "now")), Game))
        Game.resumeCheckpoint(back, "wave")
        t.eq(back.mode, "playing")
        t.eq(back.trophies.polyp, 1); t.eq(back.trophies.plate, 1)
        t.eq(back.stats.chitinMax, g.stats.chitinMax, "the plate's chitin rebuilt")
        local fresh = H.started(1)
        fresh.mode, fresh.trophies = "playing", nil
        local b2 = assert(RunSave.load(assert(RunSave.snapshot(fresh, "wave", "old")), Game))
        Game.resumeCheckpoint(b2, "wave")
        t.eq(b2.mode, "playing", "no boss beaten: no pick")
    end,

    ["a trophy counts toward no family, and the keystone gate reads only the ranks"] = function(t)
        local g = H.started(1)
        local before = Traits.familyCounts(g)
        local ranks = {}
        for k, v in pairs(g.ranks or {}) do ranks[k] = v end
        for _, id in pairs({ "barb", "stomach", "eye", "arms", "plate" }) do Trophies.take(g, "trophy:" .. id) end
        Game.applyUpgrades(g)
        local after = Traits.familyCounts(g)
        for k, v in pairs(after) do t.eq(v, before[k] or 0, k) end
        for k, v in pairs(g.ranks or {}) do t.eq(v, ranks[k] or 0, "rank " .. k) end
        t.eq(require("families").list("trophy:barb")[1], nil, "no family of its own")
        g.run.bosses = 2
        for _, id in ipairs(Pool.ORDER) do
            local d = Pool.def(id)
            if d.keystone and d.family then
                t.eq(Pool.keystoneOpen(g, d), ((g.ranks or {})[d.family] or 0) >= Pool.KEYSTONE_RANK, id)
            end
        end
    end,

    -- ---------------------------------------------------------------------
    -- The Lantern Queen's

    -- (W65: a dash bite kills any fish, so on a fish the barb's stacks
    -- spread to the fish within 120 px of the kill, and one there already at
    -- 3 stacks takes a bite's damage; a champion and a part keep the 1.6x.)
    ["Nematocyst Barb: a dash bite poisons; on one at 3 stacks it bites 1.6x (a champion, a part); a kill spreads it"] = function(t)
        local g = grown({ "barb" })
        local x, y = center(g)
        local a = fish(g, 0, 0)
        local fresh, primed, far = fish(g, x + 100, y - 60), fish(g, x - 100, y - 60), fish(g, x + 400, y - 60)
        primed.venom, primed.venomStacks = 5, 3
        dashInto(g, a)
        t.ok(a.dead, "a fish: eaten")
        t.ok((fresh.venomStacks or 0) >= 3, "its 3 stacks spread to a fish within 120 px")
        t.near(g.run.damage.trophy, g.stats.damage * Traits.damageMul(g) * TrophyFx.N.barbKill, 1e-6,
            "one there already at 3 stacks: a bite's damage")
        t.ok((primed.venomStacks or 0) >= 3, "and the stacks too")
        t.eq(far.venomStacks, nil, "not farther")
        local plain = grown()
        local d0 = dashInto(plain, fish(plain, 0, 0))
        local c = grown({ "barb" })
        local b = fish(c, 0, 0)
        b.champion = "tyrant"
        local d1 = dashInto(c, b)
        t.near(d1, Game.BITE_DAMAGE * c.stats.damage * Traits.damageMul(c), 1e-6, "a fresh champion: a plain bite")
        t.ok((b.venomStacks or 0) >= 3, "and 3 stacks on it")
        b.venom, b.venomStacks = 5, 3
        H.run(c, 1.2)                                     -- (the dash's charge back)
        local d2 = dashInto(c, b)
        t.near(d2, 1.6 * d1, 1e-6, "at 3 stacks: 1.6x")
        t.near(d0, 5000, 1e-6, "(a plain fish: its whole health, eaten)")
        local h, _ = atBoss({ "barb" })
        local p = part(h)
        local base = biteOn(h, p)
        t.ok((p.venomStacks or 0) >= 3, "a part is poisoned")
        t.near(biteOn(h, p), 1.6 * base, 1e-6, "and bitten 1.6x")
    end,

    -- (W69, the owner, 2026-12-08: the text read as if a bite on a fish
    -- needed the 1.6x.)
    ["Nematocyst Barb: a fish near a kill under 3 stacks takes no damage; its text keeps the 1.6x to bosses and champions"] = function(t)
        local g = grown({ "barb" })
        local x, y = center(g)
        local near = fish(g, x + 100, y - 60)
        near.venom, near.venomStacks = 5, 2
        dashInto(g, fish(g, 0, 0))
        t.eq((g.run.damage and g.run.damage.trophy) or 0, 0, "2 stacks: no hit")
        t.ok(near.venomStacks >= 5, "only the stacks")
        for _, card in ipairs({ "trophy:barb", "trophy:barb:deep" }) do
            local text = Pool.text(card)
            t.ok(text:find("A boss or champion at 3: 1.6x bites", 1, true), text)
            t.ok(text:find("fish already at 3 take 3x", 1, true), text)
        end
    end,

    ["Charged Fringe: a graze zaps the nearest fish (or part) for 3x your damage, once each 0.5 s"] = function(t)
        local g = grown({ "fringe" })
        local x, y = center(g)
        local near, far = fish(g, x + 100, y - 50), fish(g, x + 300, y - 300)
        graze(g)
        t.near(near.maxHp - near.hp, g.stats.damage * Traits.damageMul(g) * 3, 1e-6, "3x your damage")
        t.eq(far.hp, far.maxHp, "the nearest only")
        local hp = near.hp
        graze(g)
        t.eq(near.hp, hp, "not again within 0.5 s")
        H.run(g, 0.55)
        graze(g)
        t.ok(near.hp < hp, "again after")
        local h = atBoss({ "fringe" })
        local p = part(h)
        local bx, by, bw, bh = Boss.box(h.boss, p)
        h.player.x, h.player.y = bx + bw / 2 - h.player.w / 2, by + bh + 40
        local php = p.hp
        graze(h)
        t.ok(p.hp < php, "a part in reach is zapped")
    end,

    ["Clear Mesoglea: 0.25 s more untouchable after a dash, once a second; a shot through it then grazes"] = function(t)
        local plain = grown()
        plain:update(DT, { moveY = -1, dash = true })
        local g = grown({ "mesoglea" })
        g:update(DT, { moveY = -1, dash = true })
        t.near(g.player.dashSafe - plain.player.dashSafe, 0.25, 1e-6, "0.25 s more")
        for _ = 1, 240 do if TrophyFx.glassy(g) then break end; g:update(DT, {}) end
        t.ok(TrophyFx.glassy(g), "glassy: the last 0.25 s after the dash")
        t.ok(g.player.dashTimer <= 0, "the dash done")
        local n0 = (g.run.grazes and g.run.grazes.n) or 0
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.run.grazes.n, n0 + 1, "a shot through it grazes")
        g.dashCharges = 2
        g:update(DT, { moveY = 1, dash = true })
        t.ok(g.player.glassFor == nil, "not again within the second")
    end,

    ["Polyp Bud: a graze, parry or slip heals 2, at most 24 a wave"] = function(t)
        local g = grown({ "polyp" })
        g.hp = 10
        graze(g)
        t.eq(g.hp, 12)
        for _ = 1, 30 do graze(g) end
        t.eq(g.hp, 10 + 24, "24 a wave at most")
        g.wave = g.wave + 1
        graze(g)
        t.eq(g.hp, 36, "a new wave: again")
        local h = atBoss({ "polyp" })
        h.hp = 10
        TrophyFx.parry(h)
        t.eq(h.hp, 12, "a parry at a boss heals")
    end,

    ["Flaring Rhopalia: three dash bites in 3 s flare you: +20% damage, dashes regrow faster"] = function(t)
        local g = grown({ "rhopalia" })
        local a = fish(g, 300, 200)
        local base = Traits.damageMul(g)
        for _ = 1, 2 do g.player.trophyDash = {}; TrophyFx.bite(g, a) end
        t.near(Traits.damageMul(g), base, 1e-9, "two: not yet")
        g.player.trophyDash = {}; TrophyFx.bite(g, a)
        t.near(Traits.damageMul(g), base * 1.2, 1e-9, "three: flared")
        t.ok(TrophyFx.regrowMul(g) > 1.2)
        H.run(g, 4.1)
        t.near(Traits.damageMul(g), base, 1e-9, "and it ends")
        local h = atBoss({ "rhopalia" })
        local p = part(h)
        local m0 = Traits.damageMul(h)
        for _ = 1, 3 do h.player.trophyDash = {}; biteOn(h, p) end
        t.near(Traits.damageMul(h), m0 * 1.2, 1e-9, "dash bites on a part flare it too")
    end,

    -- (W69: a bite kills any fish outright, so the flare counts kills.)
    ["Flaring Rhopalia: real dashes whose bites kill count, one a dash"] = function(t)
        local g = grown({ "rhopalia" })
        local x, y = center(g)
        local one = { fish(g, x, y - 60), fish(g, x - 20, y - 60), fish(g, x + 20, y - 60) }
        dashInto(g, one[1])
        for i, a in ipairs(one) do t.ok(a.dead, "eaten " .. i) end
        t.eq(#TrophyFx.state(g).bites, 1, "three fish, one dash: counted once")
        for k = 2, 3 do
            g.player.x, g.player.y = x - g.player.w / 2, y - g.player.h / 2
            local _, a = dashInto(g)
            t.ok(a.dead, "eaten on dash " .. k)
        end
        t.ok((TrophyFx.state(g).flareT or 0) > 0, "three dashes that killed: flared")
    end,

    -- ---------------------------------------------------------------------
    -- The Rift Gulper's

    ["Distending Stomach: a dash swallows shots, +3% damage each, at most 30%, 8 s"] = function(t)
        local g = grown({ "stomach" })
        local base = Traits.damageMul(g)
        local p = g.player
        g:update(DT, { moveY = -1, dash = true })
        for _ = 1, 12 do
            g.bullets[#g.bullets + 1] = { x = p.x, y = p.y, w = 9, h = 9, owner = "alien", vx = 0, vy = 0 }
            g:update(DT, {})
        end
        t.near(Traits.damageMul(g), base * 1.3, 1e-9, "10 at most: +30%")
        t.eq(H.count(g, "alien"), 0, "swallowed")
        H.run(g, 8.1)
        t.near(Traits.damageMul(g), base, 1e-9, "gone after 8 s")
        local h = atBoss({ "stomach" })
        local p2 = part(h)
        local m0 = Traits.damageMul(h)
        TrophyFx.swallow(h)
        t.near(Traits.damageMul(h), m0 * 1.03, 1e-9, "at a boss too: your damage on its parts")
    end,

    ["Elastic Gullet: once a wave, a hit that would leave you under a quarter misses; the next dash bite x5"] = function(t)
        local plain = grown()
        local c0 = fish(plain, 0, 0)
        c0.champion = "tyrant"
        local d0 = dashInto(plain, c0)
        local g = grown({ "gullet" })
        -- A quarter of the most (W70; 25 of 100 before): a shot's 15 off 28 would
        -- leave 13, over 12.5, and lands; off 27 it would leave 12, and misses.
        g.hp, g.chitin = 28, 0
        H.shootPlayer(g); g:update(DT, {})
        t.near(g.hp, 13, 1e-6, "left over a quarter: it lands")
        g.player.invulnerable = 0
        g.hp, g.chitin = 27, 0
        H.shootPlayer(g); g:update(DT, {})
        t.eq(g.hp, 27, "it missed")
        t.ok(g.player.invulnerable > 1, "and 1.5 s untouchable")
        g.player.invulnerable = 0
        H.shootPlayer(g); g:update(DT, {})
        t.ok(g.hp < 27, "once a wave")
        local eaten = fish(g, 0, 0)
        dashInto(g, eaten)
        t.ok(eaten.dead, "a fish: eaten, as any bite (W65)")
        H.run(g, 1.2)                                     -- (the dash's charge back)
        g.player.trophyDash = nil
        local champ = fish(g, 0, 0)
        champ.champion = "tyrant"
        local d1 = dashInto(g, champ)
        t.near(d1, 5 * d0, 1e-6, "kept for the next bite that does not kill: a champion's, x5")
        local h = atBoss({ "gullet" })
        h.hp, h.chitin = 20, 0
        h.player.invulnerable = 0
        TrophyFx.gullet(h, 30)
        local p = part(h)
        local base = biteOn(h, p) / 5
        h.player.trophyDash = {}
        t.near(biteOn(h, p), base, 1e-6, "on a part: x5 once")
    end,

    ["Loose Hinge: a second at top speed primes the next dash: 40% further, its bite x3"] = function(t)
        local function champ(g)
            local c = fish(g, 0, 0)
            c.champion = "tyrant"                         -- (W65: a fish is eaten whatever the bite)
            return c
        end
        local plain = grown()
        local d0 = dashInto(plain, champ(plain))
        local g = grown({ "hinge" })
        H.run(g, 1.1, { moveX = 1 })
        H.run(g, 1.1, { moveX = -1 })
        t.ok(g.trophyfx.hingeReady, "primed")
        local d1 = dashInto(g, champ(g))
        t.near(d1, 3 * d0, 1e-6, "x3")
        t.ok(not g.trophyfx.hingeReady, "spent")
        -- Further at the same speed: 40% longer in time too, and so untouchable.
        local q = grown({ "hinge" })
        H.run(q, 1.1, { moveX = 1 })
        local x0, y0 = center(q)
        q:update(DT, { moveY = -1, dash = true })
        t.near(q.player.dashLen, 1.4 * Game.DASH_TIME, 1e-9, "its time x1.4")
        t.ok(q.player.dashSafe >= 1.4 * Game.DASH_TIME - 1e-9, "untouchable through it")
        for _ = 1, 120 do if q.player.dashTimer <= 0 then break end; q:update(DT, {}) end
        local x1, y1 = center(q)
        local plainQ = grown()
        local a0, b0 = center(plainQ)
        plainQ:update(DT, { moveY = -1, dash = true })
        for _ = 1, 120 do if plainQ.player.dashTimer <= 0 then break end; plainQ:update(DT, {}) end
        local a1, b1 = center(plainQ)
        t.near((y0 - y1) / (b0 - b1), 1.4, 0.05, "40% further")
        local h = atBoss({ "hinge" })
        h.player.trophyDash = { hinge = true }
        local p = part(h)
        local b3 = biteOn(h, p)
        h.player.trophyDash = {}
        t.near(b3, 3 * biteOn(h, p), 1e-6, "on a part")
    end,

    ["Caudal Lure: a fish (or part) you bite takes 35% more from your attacks for 4 s"] = function(t)
        local g = grown({ "lure" })
        local a, other = fish(g, 300, 200), fish(g, 500, 200)
        g.player.trophyDash = {}
        TrophyFx.bite(g, a)
        t.near(shotOn(g, a, "spit"), 13.5, 1e-6, "your spit: +35%")
        t.near(shotOn(g, a, "shock_coil"), 13.5, 1e-6, "a shot type in the spit's place: +35%")
        t.near(shotOn(g, a, "arc_nerve"), 10, 1e-6, "not another card's")
        t.near(shotOn(g, a, "trophy"), 10, 1e-6, "not a trophy's own")
        t.near(shotOn(g, other, "spit"), 10, 1e-6, "another fish: no")
        H.run(g, 4.1)
        t.near(shotOn(g, a, "spit"), 10, 1e-6, "4 s, then gone")
        local k, near2 = fish(g, 300, 400), fish(g, 400, 400)
        g.player.trophyDash = {}
        TrophyFx.bite(g, k, true)
        t.near(shotOn(g, near2, "spit"), 13.5, 1e-6, "a bite that kills (W65): the fish nearest it, within 120 px")
        local h = atBoss({ "lure" })
        local p = part(h)
        local base = shotOn(h, p, "spit")
        h.player.trophyDash = {}
        TrophyFx.bite(h, p)
        t.near(shotOn(h, p, "spit"), base * 1.35, 1e-6, "a part")
    end,

    -- (W70: chitin no longer regrows on its own, so its quicker regrowth
    -- became a mend as each wave and boss fight begins.)
    ["Cranial Plate: +10 chitin; 10 broken chitin mends as a wave or boss fight begins, never mid-wave"] = function(t)
        local plain, g = grown(), grown({ "plate" })
        t.eq(g.stats.chitinMax, plain.stats.chitinMax + 10)
        g.chitin = 0
        g.player.invulnerable = 99
        H.run(g, 5, { moveX = 1 })
        t.eq(g.chitin, 0, "nothing regrows while it swims")
        Traits.onWaveStart(g)
        t.eq(g.chitin, 10, "a wave begins: 10 mends")
        g.chitin = g.stats.chitinMax - 3
        Traits.onWaveStart(g)
        t.eq(g.chitin, g.stats.chitinMax, "never past the most")
        plain.chitin = 0
        Traits.onWaveStart(plain)
        t.eq(plain.chitin, 0, "none without the plate")
        local h = atBoss({ "plate" })
        h.chitin = 0
        Game.startBoss(h, "jelly")
        t.eq(h.chitin, 10, "a boss fight begins: 10 mends")
    end,

    -- ---------------------------------------------------------------------
    -- The Dread Squid's

    ["Deep Eye: fixes on the toughest; +50% on it; its death gives a dash back (a fish, a part)"] = function(t)
        local g = grown({ "eye" })
        g.mode = "playing"
        local weak, tough = fish(g, 300, 200, 100), fish(g, 500, 200, 900)
        g:update(DT, {})
        t.eq(g.trophyfx.eye, tough, "the toughest")
        t.near(shotOn(g, tough, "spit"), 15, 1e-6, "+50%")
        t.near(shotOn(g, weak, "spit"), 10, 1e-6, "not another")
        local x = TrophyFx.aim(g)
        t.eq(x, tough.cx, "the aim looks at it")
        Game.spendDash(g)
        local charges = g.dashCharges
        tough.dead = true
        g:update(DT, {}); g:update(DT, {})                -- (the refund, then the regrowth's tick)
        t.eq(g.dashCharges, charges + 1, "its death: a whole dash back")
        local h = atBoss({ "eye" })
        h.mode = "playing"
        h:update(DT, {})
        local p = h.trophyfx.eye
        t.ok(p and p.bossPart, "a boss part when one is up")
        local other
        for _, q in ipairs(h.boss.list) do if q ~= p and not q.dead and not Boss.shielded(h.boss, q) then other = Game.partTarget(h.boss, q) end end
        if other then t.near(shotOn(h, p, "spit") / shotOn(h, other, "spit"), 1.5, 0.2, "+50% on the part") end
    end,

    ["Photophore Belt: each kill lights one (+4% damage, at most 10); a hit puts out half"] = function(t)
        local g = grown({ "belt" })
        local base = Traits.damageMul(g)
        for _ = 1, 12 do TrophyFx.onKill(g, {}) end
        t.near(Traits.damageMul(g), base * 1.4, 1e-9, "10 lit")
        H.shootPlayer(g); g:update(DT, {})
        t.eq(g.trophyfx.lit, 5, "a hit: half out")
        local h = atBoss({ "belt" })
        for _ = 1, 5 do TrophyFx.onKill(h, {}) end
        local before = Traits.damageMul(h)
        t.near(before, Traits.damageMul(atBoss()) * 1.2, 1e-9, "your damage on a part too")
    end,

    ["Lateral Line: tells 20% longer; grazes pay double"] = function(t)
        local g = grown({ "line" })
        t.near(TrophyFx.tellMul(g), 1.2, 1e-9)
        local plain = grown()
        local m0 = plain.meat or 0
        graze(plain)
        local paid0 = (plain.meat or 0) - m0
        local m1 = g.meat or 0
        graze(g)
        t.near((g.meat or 0) - m1, 2 * paid0, 1e-6, "a graze pays double")
        local h = atBoss({ "line" })
        h.boss.tellMul = TrophyFx.tellMul(h)
        local Kit = require("bosskit")
        local plainB = atBoss()
        t.near(Kit.tell(h.boss, "slam") / Kit.tell(plainB.boss, "slam"), 1.2, 1e-6, "a boss's tell")
    end,

    ["Embracing Arms: every 8th dash bite, every fish within 160 and one part are bitten"] = function(t)
        local g = grown({ "arms" })
        g.mode = "playing"
        local x, y = center(g)
        local a, near, far = fish(g, x, y - 60), fish(g, x + 120, y), fish(g, x + 400, y - 300)
        for _ = 1, 7 do g.player.trophyDash = {}; TrophyFx.bite(g, a) end
        g:update(DT, {})
        t.eq(near.hp, near.maxHp, "seven: not yet")
        g.player.trophyDash = {}; TrophyFx.bite(g, a)
        g:update(DT, {})
        t.ok(near.hp < near.maxHp, "the eighth: the arms close")
        t.ok(near.dead, "a fish in them eaten outright (W65)")
        t.eq(far.hp, far.maxHp, "out of reach")
        local h = atBoss({ "arms" })
        h.mode = "playing"
        local p = part(h)
        local bx, by, bw, bh = Boss.box(h.boss, p)
        h.player.x, h.player.y = bx + bw / 2 - h.player.w / 2, by + bh + 20
        local php = p.hp
        for _ = 1, 8 do h.player.trophyDash = {}; TrophyFx.bite(h, { cx = 0, cy = 0, hp = 1 }) end
        h:update(DT, {})
        t.ok(p.hp < php, "a part in reach is bitten")
    end,

    ["Jet Funnel: a hit that leaves no chitin: a whole dash back and 1 s untouchable, once every 10 s"] = function(t)
        for _, c in ipairs({ "spitfin", "harpoon_eel" }) do
            local g = grown({ "jet" }, c)
            g.chitin = 5
            Game.spendDash(g)
            local charges = g.dashCharges
            H.shootPlayer(g); g:update(DT, {}); g:update(DT, {})
            t.eq(g.dashCharges, charges + 1, c .. ": a whole dash back")
            t.ok(g.player.invulnerable > 0.9, "1 s untouchable")
            g.player.invulnerable = 0
            g.chitin = 5
            H.shootPlayer(g); g:update(DT, {})
            t.eq(g.trophyfx.procs.jet, 1, "not again within 10 s")
            -- (W73: a crack is any hit.) With the chitin gone, a hit on the
            -- health jets too, once the wait is over; one hit, one jet.
            g.player.invulnerable = 0
            g.chitin = 0
            g.trophyfx.clock = g.trophyfx.clock + 11
            H.shootPlayer(g); g:update(DT, {})
            t.eq(g.trophyfx.procs.jet, 2, c .. ": no chitin left: it still jets")
            -- A hit the chitin soaks whole leaves some: no jet.
            g.player.invulnerable = 0
            g.chitin = 20
            g.trophyfx.clock = g.trophyfx.clock + 11
            H.shootPlayer(g); g:update(DT, {})
            t.eq(g.trophyfx.procs.jet, 2, "chitin left: no jet")
        end
    end,

    ["every creature plays with every trophy without error"] = function(t)
        for _, c in ipairs(require("creatures").ORDER) do
            local all = {}
            for id in pairs(Trophies.DEFS) do all[#all + 1] = id end
            local g = H.started(2, c)
            for _, id in ipairs(all) do Trophies.take(g, "trophy:" .. id) end
            Game.applyUpgrades(g)
            g.player.invulnerable = 99
            H.run(g, 6)
            for _ = 1, 10 do g:update(DT, { moveY = -1, dash = true }); H.run(g, 0.3) end
        end
        t.ok(true)
    end,
}
