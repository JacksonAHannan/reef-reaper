-- The Harpoon Eel's snap (the owner, 2026-12-04: "Instead of a harpoon that
-- shoots out on a dash, have a cone extended out for a 'bite' on each dash,
-- keeping its identity as a dasher"; their picks: it replaces the harpoon
-- and the round burst, it finishes fish left under a quarter health, a Maw
-- past the first snaps once more, and its harpoon cards shape the snap).
-- game.lua dashBurst; its cards cardfx2.lua X.snapHit, X.snapDone. (It
-- replaced test_harpoon.lua: the harpoon left the game.)
local Game = require("game")
local Pool = require("pool")
local Traits = require("traits")
local Creatures = require("creatures")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT
local SNAP = Game.SNAP

-- An Eel run (or another creature's) with cards taken at tiers[id].
local function started(creature, items, tiers)
    local g = Game.new({ seed = 4 })
    g:setCreature(creature or "harpoon_eel")
    g:keypressed("return")
    for _, id in ipairs(items or {}) do Pool.take(g, id) end
    for id, n in pairs(tiers or {}) do
        for _ = 2, n do Pool.upgrade(g, id) end
    end
    Game.applyUpgrades(g)
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 99
    return g
end

local function centre(g)
    local p = g.player
    return p.x + p.w / 2, p.y + p.h / 2
end

local function fishAt(g, x, y, hp)
    local a = { type = "drone", hp = hp or 1000, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
        cx = x, cy = y, form = 1 }
    a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
    a.maxHp = a.hp
    g.aliens[#g.aliens + 1] = a
    return a
end

-- Where a dash straight up from here ends.
local function dashEnd(g)
    local x, y = centre(g)
    return x, y - g.stats.dashDistance
end

-- Dash straight up and run until it snaps; the snap's event (or nil).
local function dashUp(g)
    g:update(DT, { moveY = -1, dash = true })
    for _ = 1, math.ceil(Game.DASH_TIME / DT) + 3 do
        local e = H.hasEvent(g, "dashburst")
        if e then return e end
        g:update(DT, {})
    end
    return H.hasEvent(g, "dashburst")
end

local function snapDamage(g) return g.stats.damage * SNAP.damage end

return {
    ["each dash ends in a snap the way it was aimed: the fish ahead bitten, one beside not"] = function(t)
        local g = started()
        local ex, ey = dashEnd(g)
        local ahead = fishAt(g, ex, ey - 100)
        local beside = fishAt(g, ex + 120, ey + 30)
        local e = dashUp(g)
        t.ok(e, "it snapped")
        t.near(e.ang, -math.pi / 2, 1e-6, "up, as aimed")
        t.near(e.radius, g.stats.burstRadius * SNAP.reach, 1e-6, "its length")
        t.near(e.half, SNAP.half, 1e-9, "its width")
        t.near(ahead.maxHp - ahead.hp, snapDamage(g), 1e-6, "the fish ahead: the snap's bite")
        t.eq(beside.hp, beside.maxHp, "the one beside it: untouched")
        t.eq(#g.bullets, 0, "no harpoon")
    end,

    -- (The owner's pick, 2026-12-04: at the dash's end, a fish the dash ran
    -- through was left behind the cone.)
    ["the dash snaps the moment it reaches a fish, ahead from there, and once"] = function(t)
        local g = started()
        local x, y = centre(g)
        local first = fishAt(g, x, y - 90)                 -- (on the dash's path)
        local behind = fishAt(g, x, y - 90 - 110)          -- (in the cone from there; past the dash's end's reach? no: its own)
        g:update(DT, { moveY = -1, dash = true })
        local snaps, e = 0, nil
        for _ = 1, math.ceil(Game.DASH_TIME / DT) + 4 do
            local ev = H.hasEvent(g, "dashburst")
            if ev then snaps = snaps + 1; e = e or ev end
            g:update(DT, {})
        end
        t.eq(snaps, 1, "one snap a dash")
        t.ok(e and e.y > y - g.stats.dashDistance + 20, "where it reached the fish, short of the dash's end")
        t.ok(first.dead, "the fish it reached: bitten, a kill (W65)")
        t.ok(behind.hp < behind.maxHp, "the one beyond: in the cone")
    end,

    ["it finishes a fish it leaves under a quarter of its health"] = function(t)
        local g = started()
        local ex, ey = dashEnd(g)
        local d = snapDamage(g)
        local weak = fishAt(g, ex - 30, ey - 90, 100)
        weak.hp = d + 10                                   -- (10 of 100 left: under a quarter)
        local strong = fishAt(g, ex + 30, ey - 90, 100)
        strong.hp = d + 40                                 -- (40 left: not)
        dashUp(g)
        t.ok(weak.dead, "finished")
        t.ok(not strong.dead, "left")
        t.near(strong.hp, 40, 1e-6)
    end,

    -- (W74: an armoured elite too; since W65 a dash bite kills one.)
    ["it finishes an armoured elite it leaves under a quarter of its health"] = function(t)
        local g = started()
        local ex, ey = dashEnd(g)
        local d = snapDamage(g)
        local armoured = fishAt(g, ex, ey - 90, 100)
        armoured.elite, armoured.taken = "armoured", 0.5
        armoured.hp = d * 0.5 + 10                         -- (half damage taken: 10 of 100 left)
        dashUp(g)
        t.ok(armoured.dead, "finished")
    end,

    ["a gorging snap: a half-circle, longer and harder"] = function(t)
        local g = started()
        g.bombCharges = 1
        g:update(DT, { bomb = true })
        t.ok(g.gorgeReady)
        local ex, ey = dashEnd(g)
        local R = g.stats.burstRadius * SNAP.reach * Game.GORGE_RADIUS
        local side = fishAt(g, ex + R * 0.8, ey - 20)      -- (80 degrees off its aim, far)
        local e = dashUp(g)
        t.ok(e and e.gorge, "a gorging snap")
        t.near(e.radius, R, 1e-6)
        t.near(e.half, SNAP.gorgeHalf, 1e-9)
        t.near(side.maxHp - side.hp, snapDamage(g) * Game.GORGE_DAMAGE, 1e-6)
    end,

    -- (The owner, 2026-12-04: "Something weird is up with the maw extensions
    -- for the tiger bite. One is waaay bigger than the other, it almost takes
    -- up the whole screen": Thrashing Jaw II's echo ran 30% past a 334 px
    -- gorge, and Bone Crusher's and Gastric Jaw's circles took its length.)
    -- (Its echo was 30% wider until the gorge's width cap, 2026-12-05: now
    -- no wider than the gorge's half-circle.)
    ["a gorging bite's cards keep to it: Thrashing Jaw II's echo no wider, Bone Crusher where it lands"] = function(t)
        local g = started(nil, { "thrashing_jaw", "bone_crusher" }, { thrashing_jaw = 2 })
        g.bombCharges = 1
        g:update(DT, { bomb = true })
        local ex, ey = dashEnd(g)
        g:update(DT, { moveY = -1, dash = true })
        local bites = {}
        for _ = 1, math.ceil(0.8 / DT) do
            for _, e in ipairs(g.events) do if e.kind == "dashburst" then bites[#bites + 1] = e end end
            g:update(DT, {})
        end
        local R = g.stats.burstRadius * SNAP.reach * Game.GORGE_RADIUS
        t.near(Game.GORGE_RADIUS, 1.6, 1e-9, "the gorge 1.6x a bite")
        t.ok(#bites >= 3, "the gorge, a Maw's and Thrashing Jaw's")
        for _, e in ipairs(bites) do
            t.ok(e.gorge, "each a gorging bite")
            t.near(e.radius, R, 1e-6, "none longer than the gorge")
            t.near(e.half, SNAP.gorgeHalf, 1e-9, "none wider: Thrashing Jaw II's echo at the gorge's cap")
        end
        local pool
        for _, q in ipairs(g.trait.pools) do if q.src == "bone_crusher" then pool = q end end
        t.ok(pool, "Bone Crusher's bone")
        t.near(pool.r, g.stats.burstRadius * SNAP.gorgeArea * 0.8, 1e-6, "the old burst's size")
        t.ok(math.abs(pool.y - (ey - R * SNAP.areaAt)) < 4, "where the bite lands, not round the creature")
    end,

    ["a Maw past the first snaps once more, SNAP.mawGap s on"] = function(t)
        local g = started(nil, { "thrashing_jaw", "cold_light" })   -- (Maw cards that act only on a gorge)
        t.eq(g.snapMaws, 2)
        local ex, ey = dashEnd(g)
        local ahead = fishAt(g, ex, ey - 80)
        local e = dashUp(g)
        t.ok(e, "the first")
        local snaps = 1
        for _ = 1, math.ceil(0.3 / DT) do
            g:update(DT, {})
            if H.hasEvent(g, "dashburst") then snaps = snaps + 1 end
        end
        t.eq(snaps, 2, "two snaps for two Maws")
        t.near(ahead.maxHp - ahead.hp, 2 * snapDamage(g), 1e-6, "each at full damage")
    end,

    ["a cut-short dash still snaps, and other creatures never do"] = function(t)
        local g = started()
        g.dashCharges = 2
        g:update(DT, { moveY = -1, dash = true })
        H.run(g, Game.DASH_CHAIN + DT, {})
        g:update(DT, { moveX = 1, dash = true })           -- (cut in by a second dash)
        t.ok(H.hasEvent(g, "dashburst"), "the cut dash snapped")
        local s = started("spitfin")
        s:update(DT, { moveY = -1, dash = true })
        local any = false
        for _ = 1, math.ceil(Game.DASH_TIME / DT) + 3 do
            s:update(DT, {})
            any = any or H.hasEvent(s, "dashburst") ~= nil
        end
        t.ok(not any, "the Spitfin's dash has no snap")
    end,

    ["the Whaler's Explosive Snap: a fish it kills bursts on the fish around it"] = function(t)
        local g = started()
        g.perks = { harpoon_tip = true }
        local ex, ey = dashEnd(g)
        local R = g.stats.burstRadius * SNAP.reach
        local dying = fishAt(g, ex, ey - R + 10, 1)
        local next = fishAt(g, ex, ey - R - 40)            -- (past the snap, by the dying fish)
        dashUp(g)
        t.ok(dying.dead)
        t.near(next.maxHp - next.hp, snapDamage(g) * require("cardfx2").SNAP.tip.share, 1e-6, "its burst")
    end,

    -- (W74: since W65 the dash bite kills every fish it touches; those kills
    -- burst too, at a plain cone's damage.)
    ["Explosive Bite: a fish the dash bite itself kills bursts too"] = function(t)
        local function run(perk)
            local g = started()
            g.perks = perk and { harpoon_tip = true } or nil
            local x, y = centre(g)
            local bitten = fishAt(g, x, y - 90)              -- (on the dash's path: the dash bite kills it)
            local beside = fishAt(g, x + 45, y - 90)         -- (within the burst; out of the bite's box)
            g:update(DT, { moveY = -1, dash = true })
            for _ = 1, 6 do
                g:update(DT, {})
                if bitten.dead then break end
            end
            return g, bitten, beside
        end
        local g0, b0, s0 = run(false)
        t.ok(b0.dead, "the dash bite kills")
        local before = s0.maxHp - s0.hp
        local g, b, s = run(true)
        t.ok(b.dead)
        t.near((s.maxHp - s.hp) - before, Game.snapDamage(g) * require("cardfx2").SNAP.tip.share, 1e-6, "its burst")
    end,

    -- (W74: the Tiger has no globs; its own Skewer and Dissolving Spit.)
    ["Skewer, the Tiger's: the bite reaches 50% farther and splashes acid beside each fish it hits; III corrodes"] = function(t)
        local X = require("cardfx2")
        local g = started("harpoon_eel", { "skewer" })
        t.near(X.snapReach(g), 1.5, 1e-9, "50% farther")
        local ex, ey = dashEnd(g)
        local R = Game.snapSize(g, false)
        local hit = fishAt(g, ex, ey - R + 10)
        local beside = fishAt(g, ex, ey - R - 40)          -- (past the cone, 50 px from the fish it hits)
        local far = fishAt(g, ex + 200, ey - R - 40)        -- (out of both)
        dashUp(g)
        t.near(hit.maxHp - hit.hp, snapDamage(g), 1e-6, "the bite")
        t.near(beside.maxHp - beside.hp, snapDamage(g) * require("cardfx").skewerShare(g), 1e-6, "the splash: half")
        t.eq(far.hp, far.maxHp)
        t.eq(hit.corrodeStacks or 0, 0, "no corrode before III")
        local g3 = started("harpoon_eel", { "skewer" }, { skewer = 3 })
        ex, ey = dashEnd(g3)
        local a = fishAt(g3, ex, ey - 90)
        dashUp(g3)
        t.eq(a.corrodeStacks, 1, "III corrodes each fish it hits")
    end,

    -- W76: Barbed Teeth (the Workshop) raise the quarter, fish only.
    ["Barbed Teeth: the bite's cone finishes fish under 30, 35, then 40% health; champions keep the quarter"] = function(t)
        local X = require("cardfx2")
        for n = 0, 3 do
            local g = Game.new({ seed = 4, creature = "harpoon_eel" })
            g:setTrees({ harpoon_eel = { eel_barb = n } })
            g:keypressed("return")
            H.calm(g)
            g.aliens, g.bullets, g.pickups = {}, {}, {}
            g.player.invulnerable = 99
            local finish = 0.25 + 0.05 * n
            local ex, ey = dashEnd(g)
            local d = snapDamage(g)
            t.near(g.stats.damage * SNAP.damage, Game.snapDamage(g), 1e-9, "the bite hits no harder")
            local under = fishAt(g, ex - 30, ey - 90, 1000)
            under.hp = d + 1000 * finish - 1
            local over = fishAt(g, ex + 30, ey - 90, 1000)
            over.hp = d + 1000 * finish + 1
            dashUp(g)
            t.ok(under.dead, n .. " levels: finished just under " .. math.floor(finish * 100 + 0.5) .. "%")
            t.ok(not over.dead, n .. " levels: just over it lives")
            local champ = { type = "drone", champion = "tyrant", hp = 40, maxHp = 100 }
            t.eq(X.snapExecute(g, champ, SNAP.execute), SNAP.execute, "a champion keeps the quarter")
            t.eq(X.snapExecute(g, { type = "mothership" }, SNAP.execute), SNAP.execute, "fish only")
        end
    end,

    ["Dissolving Spit, the Tiger's: the bite finishes corroded fish under half health; III corrodes the nearest"] = function(t)
        local Marks = require("marks")
        local g = started("harpoon_eel", { "dissolving_spit" }, { dissolving_spit = 2 })
        local ex, ey = dashEnd(g)
        local d = snapDamage(g)
        local corroded = fishAt(g, ex - 30, ey - 90, 100)
        Marks.corrode(g, corroded, 3)
        corroded.hp = d * (1 + 0.1 * 3) + 40               -- (40 of 100 left after the corroded bite: under half)
        local clean = fishAt(g, ex + 30, ey - 90, 100)
        clean.hp = d + 40                                  -- (40 left: over a quarter)
        dashUp(g)
        t.ok(corroded.dead, "3 stacks at II: finished under half")
        t.ok(not clean.dead, "no acid: a quarter, as ever")
        local champ = { type = "drone", champion = "tyrant", hp = 40, maxHp = 100, corrodeStacks = 5, corrodeT = 3 }
        t.eq(require("cardfx2").snapExecute(g, champ, SNAP.execute), SNAP.execute, "a champion keeps the quarter")
        local g3 = started("harpoon_eel", { "dissolving_spit" }, { dissolving_spit = 3 })
        ex, ey = dashEnd(g3)
        local c = fishAt(g3, ex, ey - 90, 100)
        Marks.corrode(g3, c, 3)
        c.hp = d * (1 + 0.1 * 3) + 40
        local nextTo = fishAt(g3, ex + 120, ey - 90)       -- (out of the cone, 120 px off: the nearest to it)
        dashUp(g3)
        t.ok(c.dead)
        t.eq(nextTo.corrodeStacks, 2, "III: the nearest corrodes 2")
    end,

    -- (Its "bite" to the player, 2026-12-04, the owner: "Rename 'snap' to 'bite'".)
    ["the Eel's first pick of a run always offers a card shaping its bite"] = function(t)
        local function shapes(id)
            -- (its own text for the Eel, or its refund lines: cards.lua)
            local own = require("lang").has("card." .. id .. ".alt.harpoon_eel.1") or require("cards").REFUND_LINES.harpoon_eel[id]
            return own and Pool.text(id, "harpoon_eel", 1):lower():find("bite", 1, true) ~= nil
        end
        for seed = 1, 25 do
            local g = Game.new({ seed = seed })
            g:setCreature("harpoon_eel")
            g:keypressed("return")
            H.toDraft(g, nil, 0)
            local any = false
            for _, id in ipairs(g.shop.offers) do any = any or shapes(id) end
            t.ok(any, "seed " .. seed)
        end
        t.eq(Creatures.DEFS.harpoon_eel.firstPick, "bite")
        t.ok(not Creatures.DEFS.harpoon_eel.harpoon, "no harpoon")
    end,

    -- Its cards -----------------------------------------------------------------------
    ["Barbed Spines and Acid Lance III make it longer; Heavy Pearls wider"] = function(t)
        local X = require("cardfx2")
        t.near(X.snapReach(started(nil, { "pierce" })), 1.2, 1e-9)
        t.near(X.snapReach(started(nil, { "pierce" }, { pierce = 2 })), 1.4, 1e-9)
        t.near(X.snapReach(started(nil, { "acid_lance" }, { acid_lance = 3 })), 1.2, 1e-9)
        local g = started(nil, { "heavy_pearls" })
        local e = dashUp(g)
        t.near(e.half, SNAP.half * 1.5, 1e-9, "Heavy Pearls: 50% wider")
    end,

    ["Acid Lance corrodes and Reel Line drags the fish it bites"] = function(t)
        local g = started(nil, { "acid_lance", "reel_line" })
        local ex, ey = dashEnd(g)
        local a = fishAt(g, ex, ey - 120)
        dashUp(g)
        t.eq(a.corrodeStacks, 1, "corroded")
        local x, y = centre(g)
        t.ok(math.abs(a.cy - y) < 120 - 30, "dragged toward the Eel")
    end,

    ["Rebound: a snap that bites nothing gives part of a dash back"] = function(t)
        local g = started(nil, { "rebound" })
        local e = dashUp(g)
        t.ok(e)
        t.ok(H.hasEvent(g, "refund") or (g.dashRegen[1] or 99) < g.stats.dashCooldown, "a dash part back")
    end,

    ["Bloodhound Spit: a snap that kills bites the nearest wounded fish beyond it"] = function(t)
        local g = started(nil, { "bloodhound" })
        local ex, ey = dashEnd(g)
        fishAt(g, ex, ey - 60, 1)
        local far = fishAt(g, ex + 200, ey - 100)
        far.hp = far.maxHp * 0.5                           -- (wounded: under Traits.WOUNDED)
        local hp = far.hp
        dashUp(g)
        t.near(hp - far.hp, snapDamage(g), 1e-6, "bitten on")
    end,

    ["Ghostwater erases and Nacre Throat swallows the shots in its cone"] = function(t)
        local g = started(nil, { "nacre_throat" })
        local ex, ey = dashEnd(g)
        for k = 1, 3 do
            g.bullets[#g.bullets + 1] = { x = ex - 4 + k * 6, y = ey - 60 - k * 10, w = 9, h = 9, owner = "alien", vx = 0, vy = 0 }
        end
        dashUp(g)
        t.eq(H.count(g, "alien"), 0, "swallowed")
        t.ok(g.gorgeReady, "three prime a gorging dash")
        g = started(nil, { "ghostwater" })
        ex, ey = dashEnd(g)
        g.bullets[#g.bullets + 1] = { x = ex, y = ey - 80, w = 9, h = 9, owner = "alien", vx = 0, vy = 0 }
        g.bullets[#g.bullets + 1] = { x = ex, y = ey + 140, w = 9, h = 9, owner = "alien", vx = 0, vy = 0 }
        dashUp(g)
        t.eq(H.count(g, "alien"), 1, "the one in its cone erased, the one behind kept")
    end,

    ["Flash Bulbs: every 3rd snap paralyses the fish in its cone"] = function(t)
        local g = started(nil, { "flash_bulbs" })
        g.dashCharges, g.stats.dashCharges = 9, 9
        local flashed = 0
        for _ = 1, 3 do
            g.player.x, g.player.y = 600, 600
            local ex, ey = dashEnd(g)
            local a = fishAt(g, ex, ey - 80)
            dashUp(g)
            if (a.para or 0) > 0 then flashed = flashed + 1 end
            H.run(g, Game.DASH_CHAIN + 0.1, {})
        end
        t.eq(flashed, 1, "the 3rd")
    end,

    ["Budding Globs buds globs from its first fish; Spore Sacs adds a sac every 4th"] = function(t)
        local g = started(nil, { "budding_globs" })
        local ex, ey = dashEnd(g)
        fishAt(g, ex, ey - 80)
        dashUp(g)
        t.eq(H.count(g, "player"), 2, "2 buds")
        g = started(nil, { "spread" })
        local sacs = 0
        g.dashCharges, g.stats.dashCharges = 9, 9
        for _ = 1, 4 do
            g.player.x, g.player.y = 600, 600
            g.bullets = {}
            dashUp(g)
            for _, b in ipairs(g.bullets) do if b.sporeSac then sacs = sacs + 1 end end
            H.run(g, Game.DASH_CHAIN + 0.1, {})
        end
        t.eq(sacs, 1, "one in four")
    end,

    ["Venom Streamers trails the dash; Static Wake zaps the fish it passes"] = function(t)
        local g = started(nil, { "venom_streamers", "static_wake" })
        local x, y = centre(g)
        local passed = fishAt(g, x + 40, y - 100)          -- (beside its path: past the bite's 30 px, W65)
        g:setAimAssist(false)                             -- (straight up: the assist would bite it)
        dashUp(g)
        local trails = g.cardfx2 and g.cardfx2.trails or {}
        t.ok(#trails > 0, "a venom trail")
        t.ok(passed.hp < passed.maxHp, "zapped")
        t.ok(not passed.dead and (g.run.damage.static_wake or 0) > 0, "by the wake, not bitten")
    end,

    -- The owner's caps and damage (2026-12-05: "Jaw size needs to be capped.
    -- Also, poison doesn't seem super important on Tiger given that his jaws
    -- oneshot most enemies. Jaws should share glob base damage of spitfin").
    ["its bite hits for the Spitfin's glob base; a gorge x3; the execute at a quarter"] = function(t)
        t.eq(SNAP.damage, Creatures.DEFS.spitfin.volley, "the Spitfin's glob multiplier, read from it")
        t.near(SNAP.damage, 2.4, 1e-9)
        t.eq(Game.BURST_DAMAGE, SNAP.damage)
        t.eq(Game.GORGE_DAMAGE, 3, "the gorge x3")
        t.near(SNAP.execute, 0.25, 1e-9, "the execute: under a quarter")
        -- In play: a bite and a gorge on fish too tough to finish.
        local g = started()
        local ex, ey = dashEnd(g)
        local a = fishAt(g, ex, ey - 90)
        dashUp(g)
        t.near(a.maxHp - a.hp, g.stats.damage * 2.4, 1e-6, "a bite: x2.4")
        local s = started("spitfin")
        s.fireCooldown = 0
        s:update(DT, {})
        local glob
        for _, b in ipairs(s.bullets) do if b.owner == "player" then glob = b end end
        t.ok(glob, "the Spitfin spat")
        t.near(g.stats.damage * SNAP.damage, glob.damage, 1e-9, "the bite hits as hard as a Spitfin glob")
        g = started()
        g.bombCharges = 1
        g:update(DT, { bomb = true })
        ex, ey = dashEnd(g)
        a = fishAt(g, ex, ey - 90)
        dashUp(g)
        t.near(a.maxHp - a.hp, g.stats.damage * 2.4 * 3, 1e-6, "a gorge: x7.2")
        -- The execute: a fish left just under a quarter dies, one just over lives.
        g = started()
        ex, ey = dashEnd(g)
        local d = snapDamage(g)
        local under = fishAt(g, ex - 30, ey - 90, 100); under.hp = d + 24.9
        local over = fishAt(g, ex + 30, ey - 90, 100); over.hp = d + 25.1
        dashUp(g)
        t.ok(under.dead, "24.9% left: finished")
        t.ok(not over.dead, "25.1% left: lives")
    end,

    ["its bite's reach is capped at twice its base, every source stacked"] = function(t)
        local StatBuffs = require("statbuffs")
        local Stats = require("stats")
        local g = Game.new({ seed = 4 })
        g:setTrees({ harpoon_eel = { eel_line = 2 } })         -- Long Neck II: 32% farther
        g:setCreature("harpoon_eel")
        g:keypressed("return")
        Pool.take(g, "pierce"); Pool.upgrade(g, "pierce")      -- Barbed Spines II: 40% farther
        Pool.take(g, "acid_lance"); Pool.upgrade(g, "acid_lance"); Pool.upgrade(g, "acid_lance")   -- III: 20%
        for _ = 1, 5 do StatBuffs.take(g, "burst") end         -- Longer Bite x5: 50% farther
        Game.applyUpgrades(g)
        H.calm(g)
        g.aliens, g.bullets, g.pickups = {}, {}, {}
        g.player.invulnerable = 99
        local base = Stats.BASE.burstRadius * SNAP.reach
        t.near(base, 152, 1e-9, "the plain bite's base: 152 px")
        t.ok(g.stats.burstRadius * SNAP.reach * 1.4 * 1.2 > 2 * base, "uncapped, far past it")
        local r = Game.snapSize(g, false)
        t.near(r, 2 * base, 1e-9, "the plain bite: 304 px at most")
        local e = dashUp(g)
        t.near(e.radius, 2 * base, 1e-6, "as it bites")
        t.near(Game.snapSize(g, true), 2 * base * Game.GORGE_RADIUS, 1e-9, "the gorge: 486 px at most")
        t.near(2 * base * Game.GORGE_RADIUS, 486.4, 1e-9)
        t.near(Game.snapSize(g, true, 9999), 2 * base * Game.GORGE_RADIUS, 1e-9, "an echo's own reach: capped too")
        -- Under the cap, a source still counts in full.
        local one = Game.new({ seed = 4 }); one:setCreature("harpoon_eel"); one:keypressed("return")
        Pool.take(one, "pierce")
        Game.applyUpgrades(one)
        t.near(Game.snapSize(one, false), base * 1.2, 1e-9, "Barbed Spines alone: 20% farther")
    end,

    ["its bite's width is capped: 120 degrees across, a gorge never widens"] = function(t)
        local g = Game.new({ seed = 4 })
        g:setTrees({ harpoon_eel = { eel_eye = 2 } })          -- Hunter's Eye II: 44% wider
        g:setCreature("harpoon_eel")
        g:keypressed("return")
        Pool.take(g, "heavy_pearls"); Pool.upgrade(g, "heavy_pearls")   -- Heavy Pearls II: twice as wide
        Game.applyUpgrades(g)
        H.calm(g)
        g.aliens, g.bullets, g.pickups = {}, {}, {}
        g.player.invulnerable = 99
        local _, half = Game.snapSize(g, false)
        t.near(half, math.rad(60), 1e-9, "the plain bite: 60 degrees either side")
        local e = dashUp(g)
        t.near(e.half, math.rad(60), 1e-9, "as it bites")
        local _, gh = Game.snapSize(g, true)
        t.near(gh, SNAP.gorgeHalf, 1e-9, "the gorge: its base half-circle")
        t.near(SNAP.gorgeHalf, math.rad(90), 1e-9)
        local _, echo = Game.snapSize(g, true, nil, 1.3)
        t.near(echo, math.rad(90), 1e-9, "Thrashing Jaw II's echo: no wider")
        -- Under the cap, a source still counts in full.
        local one = Game.new({ seed = 4 }); one:setCreature("harpoon_eel"); one:keypressed("return")
        Pool.take(one, "heavy_pearls")
        Game.applyUpgrades(one)
        local _, h1 = Game.snapSize(one, false)
        t.near(h1, SNAP.half * 1.5, 1e-9, "Heavy Pearls I alone: 50% wider")
    end,

    -- The owner's follow-ups (2026-12-05) ------------------------------------------
    -- No dead picks at the cap: Longer Bite at the reach cap, Heavy Pearls at
    -- the width cap (Game.deadPick, by Game.snapSize's lasting size).
    ["at its reach cap the Tiger is offered no Longer Bite, and the Third Eye still shows four"] = function(t)
        local StatBuffs = require("statbuffs")
        local prov = Creatures.DEFS.harpoon_eel.provides           -- (burst, jaw)
        local function tiger(stacks, eye)
            local g = Game.new({ seed = 4, workshop = eye and { eye = 1 } or nil })
            g:setCreature("harpoon_eel")
            g:keypressed("return")
            Pool.take(g, "pierce"); Pool.upgrade(g, "pierce")      -- Barbed Spines II: 40% farther
            for _ = 1, stacks do StatBuffs.take(g, "burst") end    -- Longer Bite: 10% a stack
            Game.applyUpgrades(g)
            return g
        end
        local under, at = tiger(3), tiger(5)                       -- (276 px; 319 px, so 304)
        t.ok(not Game.deadPick(under, "burst"), "under the cap: it still reaches farther")
        t.ok(StatBuffs.allowed(under, "burst", prov, false, 1), "offered")
        t.ok(Game.deadPick(at, "burst"), "at the cap")
        t.ok(not StatBuffs.allowed(at, "burst", prov, false, 1), "not offered")
        local rng = RNG.new(2)
        for _ = 1, 300 do t.ok(StatBuffs.roll(rng, at, prov, false, 1) ~= "burst", "never rolled") end
        -- With the Third Eye a pick shows four, and a reroll four, without it.
        local g = tiger(5, true)
        H.calm(g)
        H.toDraft(g)
        t.eq(g.draft.kind, "stat")
        t.eq(#g.draft.offers, 4, "four")
        for _, k in ipairs(g.draft.offers) do t.ok(k ~= "burst", "no Longer Bite") end
        g:draftReroll()
        t.eq(#g.draft.offers, 4, "a reroll: four still")
        for _, k in ipairs(g.draft.offers) do t.ok(k ~= "burst", "no Longer Bite after the reroll") end
    end,

    ["at its width cap the Tiger is offered no Heavy Pearls, at any tier"] = function(t)
        local function tiger()
            local g = Game.new({ seed = 4 })
            g:setCreature("harpoon_eel")
            g:keypressed("return")
            return g
        end
        local prov = Creatures.DEFS.harpoon_eel.provides           -- (burst, jaw)
        local function offered(g)
            local rng, seen = RNG.new(3), false
            for _ = 1, 80 do
                for _, id in ipairs(Pool.offer(rng, g, 12, { provides = prov })) do
                    if id == "heavy_pearls" then seen = true end
                end
            end
            return seen
        end
        local g = tiger()
        t.ok(not Game.deadPick(g, "heavy_pearls"), "its 70 degrees: Heavy Pearls widens it")
        t.ok(offered(g), "offered")
        -- (No source of today's but Heavy Pearls takes it to the cap: Hunter's
        -- Eye II is 50 degrees a side of 60. A wider bite, as a new source would make it:)
        g.stats.snapWidth = 2
        local _, half = Game.snapSize(g, false)
        t.near(half, math.rad(60), 1e-9, "at the cap")
        t.ok(Game.deadPick(g, "heavy_pearls"), "Heavy Pearls would add nothing")
        t.ok(not offered(g), "not offered")
        -- (And not to another creature: it widens their globs.)
        local s = Game.new({ seed = 4 }); s:keypressed("return")
        s.stats.snapWidth = 2
        t.ok(not Game.deadPick(s, "heavy_pearls"), "the Spitfin's Heavy Pearls is its own")
    end,

    -- (Its echo was 30% wider at II until the gorge's width cap made that
    -- nothing: the owner's pick, 2026-12-05, two echoes instead.)
    ["Thrashing Jaw II: a gorging bite echoes twice, I once, III twice; the Moray's II one wider strike"] = function(t)
        local function gorgeBites(tier)
            local g = started(nil, { "thrashing_jaw" }, { thrashing_jaw = tier })
            g.bombCharges = 1
            g:update(DT, { bomb = true })
            g:update(DT, { moveY = -1, dash = true })
            local n = 0
            for _ = 1, math.ceil(1.0 / DT) do
                for _, e in ipairs(g.events) do if e.kind == "dashburst" and e.gorge then n = n + 1 end end
                g:update(DT, {})
            end
            return n
        end
        t.eq(gorgeBites(1), 2, "I: the gorge and one echo")
        t.eq(gorgeBites(2), 3, "II: the gorge and two echoes")
        t.eq(gorgeBites(3), 3, "III: three bites")
        t.ok(Pool.text("thrashing_jaw", "harpoon_eel", 2):find("three times", 1, true), "its Tiger line says so")
        -- The Moray's Jaw keeps II's wider second strike.
        local m = Game.new({ seed = 4 }); m:setCreature("moray"); m:keypressed("return")
        Pool.take(m, "thrashing_jaw"); Pool.upgrade(m, "thrashing_jaw")
        Traits.onJawStrike(m, 300, 300, 100, "jaw")
        local echoes = m.trait.echoes
        t.eq(#echoes, 1, "the Moray: one more strike")
        t.near(echoes[1].r, 130, 1e-9, "30% wider")
    end,

    -- (The owner, 2026-12-05: each card that gives dash back shows the
    -- Tiger its halved figure; cards.lua REFUND_LINES, from the same share
    -- as the rule, CardFx.refundShare.)
    ["the cards that give dash back show the Tiger its share of the dash"] = function(t)
        local Cards = require("cards")
        local CardFx = require("cardfx")
        local share = CardFx.refundShare({ creatureId = "harpoon_eel" })
        t.eq(share, Creatures.DEFS.harpoon_eel.refundShare, "the rule's share is the creature's")
        t.near(share, 0.5, 1e-9)
        local lines = Cards.REFUND_LINES.harpoon_eel
        for _, id in ipairs({ "escape_reflex", "hunters_lunge", "razor_fins", "slip_skin", "blood_oath",
            "pounding_heart", "killers_eye", "apex_predator", "shroud_spit", "snuffing_gut", "barracuda_fang",
            "tidal_heart", "rebound" }) do
            t.ok(lines[id], id .. " has the Tiger's lines")
            for k = 1, 3 do
                local L = lines[id][k]
                local own = Pool.text(id, "harpoon_eel", k)
                if L then
                    local fig = Cards.dashWords(L.dash * share, L.pct)
                    t.ok(own:find(fig, 1, true), id .. " " .. k .. ": " .. own .. " (" .. fig .. ")")
                end
                if id ~= "rebound" then t.eq(Pool.text(id, "spitfin", k), require("lang").t("card." .. id .. ".text." .. k), id .. ": the others' as written") end
            end
        end
        t.eq(Pool.text("escape_reflex", "harpoon_eel", 1), "A crack gives you back half a dash.")
        t.eq(Pool.text("escape_reflex", "harpoon_eel", 2), "A crack gives you back a dash.")
        t.ok(Pool.text("razor_fins", "harpoon_eel", 3):find("12.5% of a dash", 1, true))
        t.ok(Pool.text("rebound", "harpoon_eel", 1):find("15% of a dash", 1, true))
        t.ok(Pool.text("hunters_lunge", "harpoon_eel", 1):find("a sixth of a dash", 1, true))
        -- Made only for the figure, they do not make a card one that shapes its bite.
        t.ok(Cards.DEFS.hunters_lunge.refundOnly and Cards.DEFS.hunters_lunge.refundOnly.harpoon_eel)
        t.ok(not (Cards.DEFS.rebound.refundOnly and Cards.DEFS.rebound.refundOnly.harpoon_eel), "Rebound's are its own")
    end,
}
