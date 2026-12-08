-- The item overhaul, phase 2 (research/item-overhaul.md 4.1 and 4.4; the
-- owner's answers in research/design-review.md, batches 11-13): every item
-- belongs to one family (a few bridge cards to two), and a family's rank,
-- how many of its cards the run has grown, adds a rule at 2, 4 and 6. The
-- ranks replace the old tag sets, whose bonuses became rank rules.
local Game = require("game")
local Traits = require("traits")
local Families = require("families")
local Pool = require("pool")
local Stats = require("stats")
local Creatures = require("creatures")
local Marks = require("marks")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function run(items, creature)
    local g = Game.new({ seed = 7 })
    if creature then g:setCreature(creature) end
    g:keypressed("return")
    for _, id in ipairs(items or {}) do H.give(g, id) end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 0
    g.fireCooldown = math.huge
    return g
end

local function fish(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 10, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    a.maxHp = a.hp
    g.aliens[#g.aliens + 1] = a
    return a
end

local function center(g)
    local p = g.player
    return p.x + p.w / 2, p.y + p.h / 2
end
local function kill(g, a)
    for i, o in ipairs(g.aliens) do if o == a then return Game.killAlienForTest(g, i) end end
end

-- Real cards of each family that work for the Spitfin, each in a different
-- part (body.lua: two in one part would replace each other). Ranks are at
-- 2, 3 and 4 (families.lua).
local OF = {
    ACID = { "caustic_spit", "acid_wake" },
    SHELL = { "quill_trail", "bone_shards" },
    SPORE = { "spore_puff", "brood_hide" },
    INK = { "ink_gland", "ghostwater" },
    INK4 = { "ink_gland", "ghostwater", "sepia_spit", "ink_veil" },
    ACID6 = { "acid_blood", "acid_bubbles", "acid_drool", "acid_rain", "acid_reflux", "acid_wake" },
    LIGHT6 = { "arc_nerve", "charged_fins", "charged_hide", "firefly_squid", "flare_gland", "flash_eye" },
    SPORE6 = { "bait_ball", "bloom_heart", "brood_feast", "brood_hide", "cordyceps_bite", "hive_eye" },
    SHELL4 = { "bastion_eye", "bone_feast", "bone_shards", "clam_heart" },
    INK6 = { "ink_gland", "ghostwater", "sepia_spit", "ink_veil", "ambush", "ink_gut" },
    LIGHT = { "lantern_bulb", "glow_decoy" },
    VENOM6 = { "venom_glands", "barbed_fins", "toxic_hide", "anemone", "nettle_burst", "death_bloom" },
    BLOOD6 = { "razor_fins", "rending_teeth", "wounded_prey", "leech_tendrils", "predator_scent", "blood_oath" },
}
local function first(list, n)
    local out = {}
    for i = 1, n do out[i] = list[i] end
    return out
end

return {
    ["every item belongs to one family, or to Gut; the counts are the design's"] = function(t)
        local count = {}
        for _, id in ipairs(Pool.ORDER) do
            local f = Families.of(id)
            t.ok(f, id .. " has a family")
            count[f] = (count[f] or 0) + 1
        end
        -- (The new card set: twelve a part, ten keystones; Twin Maws has no family.)
        local want = { VENOM = 14, ACID = 13, LIGHT = 13, SPORE = 15, INK = 15, BLOOD = 17, SHELL = 18, GUT = 1 }
        local Cards = require("cards")
        for _, id in ipairs(Cards.ORDER) do                  -- (the expansion's: two a family a part)
            local d = Cards.DEFS[id]
            if d.more or d.crestShop then want[d.family] = want[d.family] + 1 end   -- (and the shop's Crest: two a family)
        end
        for f, n in pairs(want) do t.eq(count[f], n, f) end
        for _, id in ipairs(Cards.ORDER) do
            local d = Cards.DEFS[id]
            if Cards.live(id) then
                t.eq(#Families.list(id), d.bridge and 2 or (d.family and 1 or 0), id .. ": its own families")
            end
        end
        t.eq(#Families.list("twin_cannons"), 0, "Twin Maws counts for none")
        for _, c in ipairs(Creatures.ORDER) do
            local nat = Families.NATIVE[c]
            t.ok(nat and #nat == 2, c .. " has two native families")
        end
    end,

    ["a family's count: a bridge counts for both, an Iridescent card twice"] = function(t)
        t.eq(Families.counts({ "pearl_gullet" }).SHELL, 1)
        t.eq(Families.counts({ "pearl_gullet" }).ACID, 1, "the bridge")
        t.eq(Families.counts({ "caustic_spit" }, { caustic_spit = "holo" }).ACID, 2, "Iridescent: twice")
        t.eq(Families.counts({ "caustic_spit" }, { caustic_spit = "foil" }).ACID, 1)
    end,

    ["two cards of a family reach rank 2, announced once"] = function(t)
        local g = run({ "caustic_spit" })
        t.ok(not Traits.rank(g, "ACID", 2), "one is not enough")
        H.give(g, "acid_wake")
        t.ok(Traits.rank(g, "ACID", 2), "two are")
        local ev = H.hasEvent(g, "rank")
        t.ok(ev and ev.family == "ACID" and ev.rank == 2 and Families.rankName(Families.RANKS[ev.family][ev.rank]) == "Corrosive Maw",
            "announced")
        for f, R in pairs(Families.RANKS) do
            for step, r in pairs(R) do
                t.ok(#Families.rankName(r) > 0 and #Families.rankText(r) > 0, f .. " " .. step .. " is named and says what it does")
                local k = "family." .. f:lower() .. ".rank." .. step
                t.ok(require("lang").has(k .. ".name") and require("lang").has(k .. ".text"), k)
            end
        end
    end,

    ["Corrosive Maw (Acid 2): a hit leaves an acid pool"] = function(t)
        local g = run(OF.ACID)
        local x, y = center(g)
        fish(g, x, y - 220, 50)
        g.fireCooldown = 0
        g:update(DT, {})
        g.fireCooldown = math.huge
        H.run(g, 0.4)
        local acid
        for _, p in ipairs(g.trait.pools) do if p.acid then acid = p end end
        t.ok(acid and acid.r == Traits.ACID_POOL_RADIUS, "a pool")
    end,

    -- The owner's pick, 2026-12-01 (a run that snowballed): one pool to a spot.
    ["Corrosive Maw: a hit in a burning pool keeps it burning instead of adding another"] = function(t)
        local g = run(OF.ACID)
        local x, y = center(g)
        local a = fish(g, x, y - 220, 50)
        local function pools()
            local n, last = 0, nil
            for _, p in ipairs(g.trait.pools) do if p.src == "rank:ACID" then n, last = n + 1, p end end
            return n, last
        end
        Traits.onHit(g, a)
        local n, p = pools()
        t.eq(n, 1, "a pool")
        p.t = 1
        Traits.onHit(g, a)
        t.eq(select(1, pools()), 1, "still one")
        t.eq(p.t, p.life, "kept burning: its time full again")
        local far = fish(g, x + 300, y - 220, 50)
        Traits.onHit(g, far)
        t.eq(select(1, pools()), 2, "a fish outside it: a pool of its own")
    end,

    -- A family's count is the gems on the cards grown, however they sit on
    -- the body (attunement, a gem more for a part whose cards share a family,
    -- was cut: the owner, 2026-12-05).
    ["two cards of a family in one part count their own two gems, no more"] = function(t)
        local Cards = require("cards")
        local pairs_ = 0
        for _, fam in ipairs(Families.ORDER) do
            local byPart, done = {}, false
            for _, id in ipairs(Cards.ORDER) do
                local d = Cards.DEFS[id]
                if d.family == fam and not d.bridge and not d.keystone and d.part ~= "CREST" and not done then
                    if byPart[d.part] then
                        local g = run({ byPart[d.part], id })
                        t.eq(Traits.familyCounts(g)[fam], 2, fam .. " in the " .. d.part)
                        t.eq(g.ranks[fam], 2, fam .. ": the rank from the gems")
                        local info = require("inspect").text(require("inspect").part(g, d.part))
                        t.ok(not info:lower():find("attune", 1, true), info)
                        done, pairs_ = true, pairs_ + 1
                    end
                    byPart[d.part] = id
                end
            end
        end
        t.eq(pairs_, #Families.ORDER, "a pair tried in every family")
    end,

    -- (Two of these in the Spine: once 4 gems from 3 cards, and 6 from 5.)
    ["rank 4, the second boss's keystone and rank 6 come from gems alone"] = function(t)
        local g = run({ "rebound", "spine_burst", "quill_trail" })
        g.run.bosses = 2
        local key = Pool.def("meat_shield")
        t.eq(g.ranks.SHELL, 3, "three gems")
        t.ok(not Traits.rank(g, "SHELL", 4), "no rank 4")
        t.ok(not Pool.keystoneOpen(g, key), "the second boss's keystone stays shut")
        H.give(g, "bone_shards")
        t.eq(g.ranks.SHELL, 4)
        t.ok(Traits.rank(g, "SHELL", 4) and Pool.keystoneOpen(g, key), "the fourth gem: both")
        H.give(g, "bastion_eye")
        t.ok(not Traits.rank(g, "SHELL", 6), "five gems: not rank 6")
        H.give(g, "bone_feast")
        t.eq(g.ranks.SHELL, 6)
        t.ok(Traits.rank(g, "SHELL", 6), "the sixth gem")
    end,

    ["a run saved with a gem more is counted from its cards when it comes back"] = function(t)
        local RunSave = require("runsave")
        local g = run({ "rebound", "spine_burst", "quill_trail" })
        local base = g.stats.shellMax
        -- As a build with attunement saved it: Shell at 4, so Coral Crown's
        -- shell more held, and full.
        g.ranks.SHELL = 4
        g.stats = Game.deriveStats(Game.upgradeMods(g), g)
        t.eq(g.stats.shellMax, base + 1, "the saved run held a shell more")
        g.shellCharges = g.stats.shellMax
        local snap = assert(RunSave.snapshot(g, "wave", "test"))
        local back = assert(RunSave.load(snap, Game))
        Game.resumeCheckpoint(back, "wave")
        t.eq(back.ranks.SHELL, 3, "counted from the cards")
        t.eq(back.stats.shellMax, base, "the rank's shell gone")
        t.ok(back.shellCharges <= back.stats.shellMax, "and the shell it held")
        t.ok(back.chitin <= back.stats.chitinMax); t.ok(back.hp <= back.stats.hpMax)
    end,

    ["Living Reef (Shell 2): +10 chitin, and a crack paralyses the fish around you"] = function(t)
        local g = run(OF.SHELL)
        t.eq(g.stats.chitinMax, Stats.BASE.chitinMax + require("health").LAYER, "the rank's own (+10)")
        local x, y = center(g)
        local near, far = fish(g, x + 100, y - 40, 10), fish(g, x + 400, y - 300, 10)
        H.shootPlayer(g)
        g:update(DT, {})
        t.ok(near.para and near.para > 0.9, "stunned")
        t.ok(not far.para, "out of reach")
    end,

    ["Spore Mother (Spore 2): every 8th kill releases hunting spores"] = function(t)
        local g = run(OF.SPORE)
        g.trait.sporeKills = Traits.SPORE_EVERY - 1
        Traits.onKill(g, { cx = 300, cy = 200 })
        local spores = 0
        for _, b in ipairs(g.bullets) do
            if b.owner == "player" and b.mods and b.mods.seek then spores = spores + 1 end
        end
        t.eq(spores, Traits.SPORE_COUNT)
    end,

    -- Crossfire (the owner's pick, 2026-12-01): Ink's mark and ladder.
    ["Crossfire: an inked fish's shot goes at the nearest other fish, as yours, not at you"] = function(t)
        local g = run({})
        local x, y = center(g)
        local a, b = fish(g, 400, 200, 50), fish(g, 520, 200, 50)
        Marks.ink(g, a, 3)
        Game.fireAlien(g, a.cx, a.cy, x, y, 300, nil, a.type, a)
        local shot = g.bullets[#g.bullets]
        t.ok(shot and shot.owner == "player" and shot.crossfire, "a crossfire glob, yours")
        t.ok(shot.vx > 0 and math.abs(shot.vy) < 1e-6, "at the other fish")
        t.ok(shot.plain, "a plain hit: it sets off nothing more")
        local n = 0
        for _ = 1, 10 do
            local before = #g.bullets
            Game.fireAlien(g, a.cx, a.cy, x, y, 300, nil, a.type, a)
            if #g.bullets > before then n = n + 1 end
        end
        t.ok(n < 10, "at most " .. Game.CROSSFIRE.rate .. " a second: the rest are lost (" .. n .. " more)")
        for _, s in ipairs(g.bullets) do t.ok(s.owner ~= "alien", "no shot at you") end
        Game.fireAlien(g, b.cx, b.cy, x, y, 300, nil, b.type, b)
        t.eq(g.bullets[#g.bullets].owner, "alien", "an un-inked fish fires at you as ever")
    end,

    -- Ink's ranks since the owner's rework (2026-12-04: research/ink-
    -- rework.md, local; ink.lua): Spilled Ink, Cover, Black Tide (were Deep
    -- Ink, Phantom and Spreading Ink).
    ["Spilled Ink (Ink 2): an inked fish that dies spills a cloud"] = function(t)
        local g = run(OF.INK)
        t.ok(Traits.rank(g, "INK", 2))
        local a, b = fish(g, 300, 200, 1), fish(g, 500, 200, 1)
        Marks.ink(g, a, 2)
        t.near(a.inkT, 2, 1e-9, "ink lasts as long as it's given (Deep Ink's 50% is gone)")
        kill(g, a)
        t.eq(#(g.inkClouds or {}), 1, "a cloud where it died")
        kill(g, b)
        t.eq(#g.inkClouds, 1, "none from a fish that wasn't inked")
        local one = run({ "ink_gland" })
        local c = fish(one, 300, 200, 1)
        Marks.ink(one, c, 2)
        kill(one, c)
        t.eq(#(one.inkClouds or {}), 0, "not below rank 2")
    end,

    ["Black Tide (Ink 6): every shot your ink takes inks the fish it hits"] = function(t)
        local g = run(OF.INK6)
        t.ok(Traits.rank(g, "INK", 6))
        local x, y = center(g)
        local a, b = fish(g, 400, 200, 500), fish(g, 520, 200, 500)
        Marks.ink(g, a, 3)
        Game.fireAlien(g, a.cx, a.cy, x, y, 300, nil, a.type, a)
        H.run(g, 0.4)
        t.ok(Marks.inked(b), "inked by the hit")
    end,

    -- The missing rungs (the owner's picks, 2026-12-01).
    ["Brittle (Acid 4): a fish at full corrode shatters on a hit: half that hit again around it; its stacks clear"] = function(t)
        local g = run(first(OF.ACID6, 4))
        t.ok(Traits.rank(g, "ACID", 4))
        local a, b = fish(g, 300, 200, 100), fish(g, 330, 200, 100)
        a.corrodeStacks, a.corrodeT = Marks.CORRODE_MAX, 3
        local hb = b.hp
        require("cardfx").rankHit(g, a, 10)
        t.eq(a.corrodeStacks, 0, "its stacks clear")
        t.near(hb - b.hp, 10 * Marks.CORRODE_EACH * Marks.CORRODE_MAX, 1e-6, "half the hit again, to the fish beside it")
        local c = fish(g, 500, 200, 100)
        c.corrodeStacks, c.corrodeT = 2, 3
        require("cardfx").rankHit(g, c, 10)
        t.eq(c.corrodeStacks, 2, "not before it is full")
    end,

    ["Corrosive Sea (Acid 6): acid pools last twice as long and corrode 1 more stack"] = function(t)
        local g = run(OF.ACID6)
        t.ok(Traits.rank(g, "ACID", 6))
        require("cardfx2").pool(g, 300, 200, 40, 2, 1, 0, "test")
        local pool = g.trait.pools[#g.trait.pools]
        t.near(pool.life, 4, 1e-9); t.eq(pool.corrode, 2)
    end,

    ["Conduct (Light 6): a hit on a paralysed fish paralyses the nearest fish"] = function(t)
        local g = run(OF.LIGHT6)
        t.ok(Traits.rank(g, "LIGHT", 6))
        local a, b, c = fish(g, 300, 200, 100), fish(g, 360, 200, 100), fish(g, 700, 200, 100)
        a.para = 1
        require("cardfx").rankHit(g, a, 1)
        t.ok((b.para or 0) > 0, "the nearest")
        t.ok((c.para or 0) == 0, "not a far one")
    end,

    ["Seeded (Spore 4): a turned fish that dies bursts into 3 spores"] = function(t)
        local g = run(first(OF.SPORE6, 4))
        t.ok(Traits.rank(g, "SPORE", 4))
        local a = fish(g, 300, 200, 1)
        a.frenzy = 2
        local before = #g.bullets
        require("cardfx").onKill(g, a)
        local spores = 0
        for i = before + 1, #g.bullets do if g.bullets[i].spore then spores = spores + 1 end end
        t.eq(spores, 3)
    end,

    ["Turncoat Tide (Spore 6): each wave, the first fish to arrive is turned"] = function(t)
        local g = run(OF.SPORE6)
        t.ok(Traits.rank(g, "SPORE", 6))
        Traits.onWaveStart(g)
        local a = fish(g, 300, 200, 10)
        Traits.tick(g, DT)
        t.ok(a.frenzy, "turned")
        local b = fish(g, 400, 200, 10)
        Traits.tick(g, DT)
        t.ok(not b.frenzy, "one a wave")
    end,

    ["Coral Crown (Shell 4): +1 shell grown; every 5th shell loaded heals, once a wave"] = function(t)
        local g = run(OF.SHELL4)
        t.ok(Traits.rank(g, "SHELL", 4))
        t.eq(g.stats.shellMax, Stats.BASE.shellMax + 1)
        g.hp = 10
        for _ = 1, 4 do Traits.onShellLoaded(g) end
        t.eq(g.hp, 10, "not yet")
        Traits.onShellLoaded(g)
        t.eq(g.hp, 10 + require("health").of(g, require("health").HEAL), "the 5th heals")
        for _ = 1, 5 do Traits.onShellLoaded(g) end
        t.eq(g.hp, 10 + require("health").of(g, require("health").HEAL), "once a wave")
        local w = run(OF.SHELL4)
        w.hp = w.stats.hpMax
        for _ = 1, 5 do Traits.onShellLoaded(w) end
        t.ok(not w.trait.crownUsed, "at full health it waits for a wound")
    end,

    ["Cover (Ink 4): each dash begins in a cloud; the first hit after leaving it deals 50% more"] = function(t)
        local Ink = require("ink")
        local g = run(OF.INK)
        Ink.onDash(g, 300, 300)
        t.eq(#(g.inkClouds or {}), 0, "no cloud at Ink 2")
        g = run(OF.INK4)
        t.ok(Traits.rank(g, "INK", 4))
        local life = H.life(g)
        H.shootPlayer(g)
        g:update(DT, {})
        t.ok(H.life(g) < life, "no hit passes through any more (Phantom is gone)")
        g.player.invulnerable = 0
        g.bullets = {}
        g:update(DT, { moveY = -1, dash = true })
        local cover = 0                                  -- (Ink Gland, one of the four, adds its own)
        for _, c in ipairs(g.inkClouds) do
            if math.abs(c.r - Ink.COVER.r * g.world.scale) < 1e-9 then cover = cover + 1 end
        end
        t.eq(cover, 1, "the dash began in Cover's cloud")
        t.ok(Ink.seenAt(g), "hidden in it")
        for _ = 1, 60 do g:update(DT, {}) end
        t.ok(g.inkCover, "out of it: the ambush is ready")
        local x, y = center(g)
        local a, b = fish(g, x, y - 200, 100), fish(g, x + 60, y - 200, 100)
        g.fireCooldown = math.huge
        local function hit(f)
            local hp = f.hp
            Traits.api().damageFish(g, f, 10)
            return hp - f.hp
        end
        local first, second = hit(a), hit(b)
        t.near(first / second, Ink.COVER.mul, 1e-9, "the first hit: 50% more; the next as ever")
        t.ok(not g.inkCover, "spent")
    end,

    ["Abyssal Lantern (Light 2): one more lure"] = function(t)
        t.eq(run(OF.LIGHT).stats.lureCount, run({ "lantern_bulb" }).stats.lureCount + 1)
    end,

    ["Paralysing Light (Light 4): paralysed fish take half again as much"] = function(t)
        local g = run({ "lantern_bulb", "glow_decoy", "shock_reflex", "arc_nerve" })
        t.ok(Traits.rank(g, "LIGHT", 4))
        local a, b = fish(g, 300, 200, 50), fish(g, 340, 200, 50)
        b.para = 1
        t.near(Traits.hitMul(g, b) / Traits.hitMul(g, a), Traits.STUNNING_LIGHT * (Traits.hitMul(run({ "shock_reflex" }), b)
            / Traits.hitMul(run({ "shock_reflex" }), a)), 1e-9, "x1.5 on top of the rest")
    end,

    ["Virulence (Venom 2): poison stacks 2 higher"] = function(t)
        local g = run(first(OF.VENOM6, 2))
        local plain = run({ "venom_glands" })
        local a, b = fish(g, 300, 200, 500), fish(plain, 300, 200, 500)
        for _ = 1, 20 do Game.poison(g, a); Game.poison(plain, b) end
        t.eq(b.venomStacks, Game.VENOM_STACKS)
        t.eq(a.venomStacks, Game.VENOM_STACKS + Traits.VIRULENCE)
    end,

    ["Contagion (Venom 4): a poisoned fish that dies passes half its poison on"] = function(t)
        local g = run(first(OF.VENOM6, 4))
        t.ok(Traits.rank(g, "VENOM", 4))
        local a, b = fish(g, 300, 200, 500), fish(g, 360, 200, 500)
        for _ = 1, 6 do Game.poison(g, a) end
        local before = b.venomStacks or 0
        Traits.onKill(g, a)
        t.ok((b.venomStacks or 0) >= before + 3, "half of 6 stacks")
    end,

    ["Plague Carrier (Venom 6): poison spreads on its own"] = function(t)
        local g = run(OF.VENOM6)
        t.ok(Traits.rank(g, "VENOM", 6))
        local a, b = fish(g, 300, 200, 50), fish(g, 340, 200, 50)
        Game.poison(g, a)
        H.run(g, Traits.PLAGUE_SET_EVERY + 0.1)
        t.ok(b.venom, "spread")
    end,

    ["Blood Frenzy (Blood 2): kill chains last longer; the card folded into the rank"] = function(t)
        local g, plain = run(first(OF.BLOOD6, 2)), run({ "razor_fins" })
        t.near(g.stats.chainWindow, plain.stats.chainWindow + Traits.BLOOD_FRENZY, 1e-9)
        t.eq(require("cards").DEFS.blood_frenzy, nil, "Blood Frenzy is the rank, not a card")
    end,

    ["Bloodrush (Blood 4): a lapsed chain falls to 3, not 0"] = function(t)
        local g = run(first(OF.BLOOD6, 4))
        g.chain, g.chainTimer = 6, DT / 2
        g:update(DT, {})
        t.eq(g.chain, 3)
        local p = run({})
        p.chain, p.chainTimer = 6, DT / 2
        p:update(DT, {})
        t.eq(p.chain, 0, "without the rank")
    end,

    ["Apex Jaws (Blood 6): bites hit bosses twice as hard, and a dash bite kills a wounded fish"] = function(t)
        local g = run(OF.BLOOD6)
        t.eq(Traits.bossBiteMul(g), 2)
        t.eq(Traits.bossBiteMul(run({})), 1)
        local a = fish(g, 0, 0, 100)
        a.hp = 70
        t.ok(Traits.executes(g, a), "wounded: below 3/4")
        a.hp = 80
        t.ok(not Traits.executes(g, a), "not yet")
        local plain = run({})
        a.hp = 10
        t.ok(not Traits.executes(plain, a), "not without the rank")
    end,

    ["Return to Sender (Shell 6): a swallowed shot is spat back at the nearest fish"] = function(t)
        -- (Six Shell cards, one a part.)
        local g = run({ "quill_trail", "bone_shards", "leech_barb", "rebound", "spined_hide", "reef_heart" }, "deepshell")
        t.ok(Traits.rank(g, "SHELL", 6))
        local x, y = center(g)
        local a = fish(g, x + 200, y, 50)
        g.bullets = {}
        Traits.onSwallow(g)
        local glob = g.bullets[1]
        t.ok(glob and glob.owner == "player" and glob.vx > 0 and math.abs(glob.vy) < 1e-6, "at the fish")
        local plain = run({ "quill_trail" }, "deepshell")
        fish(plain, x + 200, y, 50)
        plain.bullets = {}
        Traits.onSwallow(plain)
        t.eq(#plain.bullets, 0, "not without the rank")
    end,

    ["a card that ranks a family up says so on the pick"] = function(t)
        local g = run({ "caustic_spit" })
        local counts = Traits.familyCounts(g)
        local step = Families.nextStep(counts.ACID)
        t.eq(step, 2)
        t.ok(Families.RANKS.ACID[step], "the next Acid card reaches a rule")
    end,
}
