-- Phase 3c: starting creatures, their pools, and the Harpoon Eel.
local Game = require("game")
local Creatures = require("creatures")
local Pool = require("pool")
local Stats = require("stats")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function eel(seed)
    local g = Game.new({ seed = seed or 1 })
    g:setCreature("harpoon_eel")
    g:keypressed("return")
    return g
end

local function drone(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 1, w = 33, h = 30, state = "cruise", cx = cx, cy = cy, vx = 0, vy = 0 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    g.aliens[#g.aliens + 1] = a
    return a
end

local function quiet(g)
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 0
    return g
end

return {
    ["every creature is complete and its art exists"] = function(t)
        local chunk = assert(loadfile((love.filesystem.getSource():gsub("[/\\]+$", ""):match("^(.*)[/\\][^/\\]+$") or ".") .. "/assets/sprites/manifest.lua"))
        local manifest = chunk()
        for _, id in ipairs(Creatures.ORDER) do
            local c = Creatures.DEFS[id]
            t.ok(c and require("lang").has("creature." .. id .. ".name") and require("lang").has("creature." .. id .. ".blurb"), id)
            -- Its own art, or a named stand-in until that art exists.
            local art = manifest[c.art] and c.art or c.fallbackArt
            t.ok(art and manifest[art] and manifest[art].anims.idle, id .. " art " .. tostring(c.art))
            t.ok(c.weapon == "glob" or c.weapon == "none", id .. " weapon")
            t.ok(c.jaw == nil or c.jaw == "launch" or c.jaw == "gorge", id .. " jaw")
        end
        -- The Jaw is the Moray's; the Eel keeps its gorge; the rest have none
        -- (the user's playtest notes, 2026-11-29).
        for id, jaw in pairs({ spitfin = false, harpoon_eel = "gorge", moray = "launch", glass_medusa = false,
                               deepshell = false, anglerfish = false }) do
            t.eq(Creatures.DEFS[id].jaw or false, jaw, id .. "'s Jaw")
        end
        t.eq(Creatures.cycle("spitfin", 1), "harpoon_eel")
        t.eq(Creatures.cycle("harpoon_eel", 1), "moray")
        t.eq(Creatures.cycle("moray", 1), "glass_medusa")
        t.eq(Creatures.cycle("glass_medusa", 1), "deepshell")
        t.eq(Creatures.cycle("deepshell", 1), "anglerfish")
        t.eq(Creatures.cycle("anglerfish", 1), "spitfin", "wraps round")
        t.eq(Creatures.cycle("spitfin", -1), "anglerfish")
    end,

    ["the creature is chosen between runs only"] = function(t)
        local g = Game.new({ seed = 1 })
        t.eq(g.creatureId, "spitfin", "the Spitfin by default")
        t.ok(g:setCreature("harpoon_eel"))
        g:keypressed("return")
        t.eq(g.creatureId, "harpoon_eel")
        t.ok(not g:setCreature("spitfin"), "not mid-run")
        t.ok(not g:setCreature("nonsense"))
    end,

    -- (Two charges until the owner, 2026-12-05: "Tiger is way too easy to
    -- become untouchable on"; one, as every creature starts with.)
    ["the Tiger starts with one dash charge and no guns"] = function(t)
        local g = quiet(eel())
        t.eq(g.stats.dashCharges, 1); t.eq(g.dashCharges, 1)
        t.eq(g.stats.dashCharges, Stats.BASE.dashCharges, "the same as every creature")
        g.fireCooldown = 0
        H.run(g, 1.0)
        t.eq(H.count(g, "player"), 0, "it never fires")
    end,

    -- The owner (2026-12-03): "Buff the deepshell's basic attacks". Its plain
    -- spit hits as hard as the Spitfin's (x2.4: one glob kills a Shallows
    -- fish) and fires 1.3x the Spitfin's gap (was 1.6x, at 1 damage); its
    -- shells are built from its base damage, so they are as they were.
    ["the Deepshell's spit hits x2.4 at 1.3x the Spitfin's gap, its shells unchanged"] = function(t)
        local function started(id)
            local g = Game.new({ seed = 1 })
            g:setCreature(id); g:keypressed("return")
            return quiet(g)
        end
        local function volley(g)
            g.bullets, g.fireCooldown = {}, 0
            g:update(DT, {})
            for _, b in ipairs(g.bullets) do if b.owner == "player" then return b end end
        end
        local sf, ds = started("spitfin"), started("deepshell")
        t.near(ds.stats.fireCooldown, sf.stats.fireCooldown * 1.3, 1e-9, "1.3x the Spitfin's gap")
        local a, b = volley(sf), volley(ds)
        t.ok(a and b, "both spit")
        t.near(b.damage, a.damage, 1e-9, "the Spitfin's hit")
        t.near(b.damage, ds.stats.damage * 2.4, 1e-9, "x2.4")
        t.ok(not b.shell, "a plain glob")
        ds.shellCharges = 1
        local sh = volley(ds)
        t.ok(sh and sh.shell, "a stored charge fires a shell")
        t.near(sh.damage, ds.stats.damage * Game.SHELL_DAMAGE * ds.stats.shellDamage, 1e-9, "the shell: not x2.4")
    end,

    -- Thicker Nacre (the owner's picks, 2026-12-03): +5% shell damage and
    -- +20% shell size a stack; the size is the hitbox (and the art, main.lua).
    ["Thicker Nacre: shells hit 5% harder and are 20% bigger a stack"] = function(t)
        local function shellOf(nacre)
            local g = Game.new({ seed = 1 })
            g:setCreature("deepshell"); g:keypressed("return")
            quiet(g)
            g.statBuffs = { nacre = nacre }
            Game.applyUpgrades(g)
            g.bullets, g.fireCooldown, g.shellCharges = {}, 0, 1
            g:update(DT, {})
            for _, b in ipairs(g.bullets) do if b.shell then return b end end
        end
        local a, b, c = shellOf(0), shellOf(1), shellOf(2)
        t.ok(a and b and c, "each fires a shell")
        t.near(b.damage, a.damage * 1.05, 1e-9, "one stack: +5%")
        t.near(c.damage, a.damage * 1.10, 1e-9, "two stacks: +10%")
        t.near(b.w, a.w * 1.2, 1e-9, "one stack: 20% wider")
        t.near(b.h, a.h * 1.2, 1e-9, "and 20% longer")
        t.near(c.w, a.w * 1.4, 1e-9, "two stacks: 40%")
        t.near(b.shellScale, 1.2, 1e-9, "drawn 20% bigger")
    end,

    -- The user (2026-11-29): the dash-only creature gets a longer dash and a
    -- more forgiving untouchable window. Every other creature keeps the
    -- approved base dash. (0.14 s more until the owner, 2026-12-05: "Tiger
    -- is way too easy to become untouchable on"; 0.05 s.)
    ["the Tiger dashes farther and stays untouchable 0.05 s longer"] = function(t)
        local function dashFrom(g)
            quiet(g)
            local p = g.player
            local x0 = p.x
            g:update(DT, { moveX = -1, dash = true })
            local t0, safeAt = 0, nil
            for _ = 1, math.ceil(0.6 / DT) do
                g:update(DT, {})
                t0 = t0 + DT
                if p.dashSafe <= 0 and not safeAt then safeAt = t0 end
            end
            return x0 - p.x, safeAt
        end
        local eelDist, eelSafe = dashFrom(eel())
        local spit = Game.new({ seed = 1 }); spit:setCreature("spitfin"); spit:keypressed("return")
        local baseDist, baseSafe = dashFrom(spit)
        t.near(baseDist, Stats.BASE.dashDistance, 1, "the Spitfin keeps the base dash")
        t.near(eelDist, Stats.BASE.dashDistance * 1.4, 1, "the Eel's dash runs 40% farther")
        t.near(baseSafe, Game.DASH_TIME + Stats.BASE.dashGrace, 2 * DT, "base: untouchable for the dash and its grace")
        t.near(eelSafe, Game.DASH_TIME + Stats.BASE.dashGrace + 0.05, 2 * DT, "the Tiger: 0.05 s more")
        local e = eel()
        t.near(e.stats.dashGrace, Stats.BASE.dashGrace + 0.05, 1e-9, "its grace: the base's and 0.05 s")
    end,

    -- (The owner, 2026-12-05: kill refunds pushed the Tiger to near 100%
    -- untouchable; every route that gives dash back gives it half:
    -- cardfx.lua CardFx.refundShare.)
    ["a dash refund is worth half to the Tiger and whole to another creature"] = function(t)
        local CardFx = require("cardfx")
        local Traits = require("traits")
        local X = require("cardfx2")
        local function spent(id)
            local g = Game.new({ seed = 1 }); g:setCreature(id); g:keypressed("return")
            quiet(g)
            local cd = g.stats.dashCooldown
            g.dashCharges, g.dashRegen = g.stats.dashCharges - 1, { cd }
            return g, cd
        end
        for id, share in pairs({ harpoon_eel = 0.5, spitfin = 1, moray = 1 }) do
            -- A card's share of a dash (Razor Fins III, Lunge, Rebound, Killer's
            -- Eye, Apex Predator, a boss's close dodge).
            local g, cd = spent(id)
            CardFx.refundDash(g, 0.5, 0, 0)
            t.near(g.dashRegen[1], cd * (1 - 0.5 * share), 1e-9, id .. ": half a dash refunded")
            -- A boss's parry or close dodge (game.lua Game.dodgeRefund).
            g, cd = spent(id)
            Game.dodgeRefund(g, 0, 0)
            t.near(g.dashRegen[1], cd * (1 - Game.BOSS.DASH_REFUND * share), 1e-9, id .. ": a close dodge")
            -- A whole charge (Barracuda Fang: traits.lua Traits.refundDash).
            g, cd = spent(id)
            local charges = g.dashCharges
            Traits.refundDash(g, 0, 0)
            if share < 1 then
                t.eq(g.dashCharges, charges, id .. ": no whole charge")
                t.near(g.dashRegen[1], cd * (1 - share), 1e-9, id .. ": half a cooldown off its wait instead")
            else
                t.eq(g.dashCharges, charges + 1, id .. ": a whole charge")
                t.eq(#g.dashRegen, 0, id .. ": its wait gone")
            end
            -- A whole dash (Escape Reflex, Tidal Heart: cardfx2.lua X.wholeDash).
            g, cd = spent(id)
            X.wholeDash(g, 0, 0)
            t.near(g.dashRegen[1], (share < 1) and cd * (1 - share) or 0, 1e-9, id .. ": a whole dash")
        end
        t.eq(CardFx.refundShare({ creatureId = "harpoon_eel" }), 0.5)
    end,

    -- The user (2026-11-29): double-dashing had a delay (the second press
    -- waited for the first dash to finish, or was lost if made early). Now,
    -- it cuts in once the first dash is Game.DASH_CHAIN old.
    ["a second dash cuts into the first at 0.05 s, and the cut dash still ends"] = function(t)
        local g = quiet(eel())
        H.giveItem(g, "quill_trail")                     -- (a Fins card: a dash more, 2026-12-02)
        g:update(DT, { moveX = -1, dash = true })
        t.eq(g.dashCharges, g.stats.dashCharges - 1, "the first dash spent one")
        local input = { moveX = 1, dash = true }          -- pressed straight away: held, not lost
        local secondAt, burstAtCut
        for i = 1, 60 do
            g:update(DT, input)
            input = { moveX = 1 }
            if not secondAt and H.hasEvent(g, "dash") then
                secondAt, burstAtCut = i * DT, H.hasEvent(g, "dashburst") ~= nil
            end
        end
        t.ok(secondAt, "the early press fired")
        t.near(secondAt, Game.DASH_CHAIN, 1e-9, "at 0.05 s, not after the whole dash")
        t.ok(burstAtCut, "the cut-short dash still bursts")
        t.eq(g.dashCharges, g.stats.dashCharges - 2, "two charges spent")
        t.eq(#g.arsenal.quills, 2 * 4, "Quill Trail: both dashes dropped their quills")
        -- One charge: a press mid-dash waits for the cooldown, as before.
        local s = Game.new({ seed = 1 }); s:setCreature("spitfin"); s:keypressed("return"); quiet(s)
        s:update(DT, { moveX = -1, dash = true })
        local again = false
        for _ = 1, math.ceil(Game.DASH_TIME / DT) do
            s:update(DT, { moveX = 1, dash = true })
            again = again or H.hasEvent(s, "dash") ~= nil
        end
        t.ok(not again, "with no charge left there is nothing to chain")
    end,

    -- The user (2026-11-29): each dash starts regrowing as it begins, and
    -- spent charges regrow side by side instead of one after another.
    -- (2026-12-02, the owner: "start the cooldown after the last dash each
    -- time": the charges regrow together on one timer each dash restarts.)
    ["spent dash charges all come back one cooldown after the last dash"] = function(t)
        local g = quiet(eel())
        H.giveItem(g, "quill_trail")                     -- (a Fins card: a second dash; the Tiger has one of its own)
        quiet(g)
        t.eq(g.stats.dashCharges, 2)
        local cd = g.stats.dashCooldown
        g:update(DT, { moveX = -1, dash = true })
        t.eq(#g.dashRegen, 1, "the first dash's charge starts regrowing at once")
        local elapsed = DT
        local input = { moveX = 1, dash = true }
        while g.dashCharges > 0 do                              -- the second, chained in
            g:update(DT, input); input = { moveX = 1 }; elapsed = elapsed + DT
        end
        local second = elapsed
        t.eq(#g.dashRegen, 2, "both regrowing")
        while g.dashCharges < 1 do g:update(DT, {}); elapsed = elapsed + DT end
        t.near(elapsed, second + cd - DT, 2 * DT, "none back until a cooldown after the last dash")
        t.eq(g.dashCharges, 2, "and then both at once")
        t.eq(#g.dashRegen, 0)
        t.eq(g.dashCooldown, 0)
    end,

    ["every eel dash ends in a burst"] = function(t)
        local g = quiet(eel())
        local p = g.player
        local endX = p.x + p.w / 2 - g.stats.dashDistance
        local cy = p.y + p.h / 2
        local nearEnd = drone(g, endX, cy - 70, 2)                -- off the path, inside the burst
        local farAway = drone(g, endX - 300, cy - 70, 2)
        g:update(DT, { moveX = -1, dash = true })
        local burst
        for _ = 1, math.ceil(Game.DASH_TIME / DT) + 2 do
            g:update(DT, {})
            burst = burst or H.hasEvent(g, "dashburst")
        end
        t.ok(burst, "a burst at the end of the dash")
        t.ok(not burst.gorge)
        t.ok(not H.contains(g.aliens, nearEnd), "a 2 HP fish inside the burst dies")
        t.ok(H.contains(g.aliens, farAway), "one outside it does not")
    end,

    ["the eel's Jaw primes a gorge: a much bigger snap"] = function(t)
        local g = quiet(eel())
        g.bombCharges = 1
        g:update(DT, { bomb = true })
        t.ok(g.gorgeReady, "primed"); t.eq(g.bombCharges, 0)
        t.ok(H.hasEvent(g, "gorge"))
        g:update(DT, { bomb = true })
        t.eq(g.bombCharges, 0, "a second press does nothing")
        local p = g.player
        local endX = p.x + p.w / 2 - g.stats.dashDistance
        local wide = drone(g, endX, p.y + p.h / 2 - g.stats.burstRadius * 1.8, 5)
        g:update(DT, { moveX = -1, dash = true })
        local burst
        for _ = 1, math.ceil(Game.DASH_TIME / DT) + 2 do
            g:update(DT, {})
            burst = burst or H.hasEvent(g, "dashburst")
        end
        t.ok(burst and burst.gorge, "a gorging snap")
        t.near(burst.radius, g.stats.burstRadius * Game.SNAP.reach * Game.GORGE_RADIUS, 1e-9)
        t.ok(not H.contains(g.aliens, wide), "it reaches far and hits hard")
        t.ok(not g.gorgeReady, "spent")
    end,

    ["a gorge charge saves the eel in the rescue window"] = function(t)
        local g = quiet(eel())
        H.lastHit(g); g.bombCharges = 1
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "rescue")
        g:update(DT, { bomb = true })
        t.eq(g.mode, "playing")
        local burst = H.hasEvent(g, "dashburst")
        t.ok(burst and burst.gorge, "an immediate gorge burst")
        t.ok(g.player.invulnerable >= 0.9)
        t.eq(g.bombCharges, 0)
    end,

    ["the eel is never offered items that need guns"] = function(t)
        local g = eel()
        local rng = RNG.new(3)
        local provides = Creatures.DEFS.harpoon_eel.provides
        for _ = 1, 400 do
            for _, id in ipairs(Pool.offer(rng, g, 2, { provides = provides })) do
                local def = Pool.def(id)
                t.ok(def.needs ~= "glob", "offered " .. id)
            end
        end
    end,

    ["no set of items regrows a dash faster than the floor"] = function(t)
        -- (Ported to the stat buffs at the phase D cleanup: Stronger Tail stacks.)
        local g = eel()
        local StatBuffs = require("statbuffs")
        for _ = 1, 60 do StatBuffs.take(g, "tail", 1) end
        Game.applyUpgrades(g)
        t.near(g.stats.dashCooldown, Game.DASH_COOLDOWN_FLOOR, 1e-12)
    end,

    -- The Moray: the Jaw is its main weapon.
    ["the moray has no spit, and its Jaw (much weaker at first) bites wide"] = function(t)
        local g = Game.new({ seed = 3 })
        g:setCreature("moray")
        g:keypressed("return")
        local B = Stats.BASE
        t.eq(Creatures.get("moray").weapon, "none", "no spit (the owner, 2026-12-01)")
        -- Much weaker at first since the user's playtest notes (2026-11-29):
        -- 20 kills a charge (was 15), one charge to start (was 3).
        t.near(g.stats.bombKills, B.bombKills * 2 / 3, 1e-12, "a Jaw charge from 20 kills, not 30")
        t.near(g.stats.jawRadius, B.jawRadius * 0.8, 1e-12, "a smaller bite (the owner, 2026-11-30; was 25% wider)")
        t.near(g.stats.jawRegen, 2 / Creatures.FIRE_RATE, 1e-12, "a Jaw charge every 1.8 s on its own (the owner, 2026-12-01: every 2 s, was 4; the +10% base rate, 2026-12-06)")
        t.eq(g.bombCharges, 1, "it starts the run with one Jaw charge")
        t.eq(Creatures.get("moray").jaw, "launch")
        t.ok(not Creatures.get("moray").provides.glob, "no glob cards")
        local Cards = require("cards")
        for _, id in ipairs({ "acid_jet", "shock_coil", "spine_burst" }) do
            t.ok(not Cards.forCreature(id, "moray"), "no spit to replace: " .. id)
        end
        H.run(g, 1.0)
        t.eq(#g.bullets, 0, "it spits nothing")
    end,

    -- The owner's pick, 2026-12-01: its Jaw marks a ring round its strike.
    ["the Moray's Jaw marks the fish round its strike that it does not swallow"] = function(t)
        local g = quiet(Game.new({ seed = 3 }))
        g:setCreature("moray")
        g:keypressed("return")
        quiet(g)
        H.give(g, "venom_glands")
        quiet(g)
        local p = g.player
        local x, y = p.x + p.w / 2, p.y - 300
        local r = g.stats.jawRadius
        local inside = drone(g, x, y, 50)
        local ring = drone(g, x + r * 1.3, y, 50)
        local far = drone(g, x + r * 2.2, y, 50)
        g.bombCharges = 1
        g.aimX, g.aimY = 0, -1
        g:update(DT, { bomb = true, aimX = 0, aimY = -1 })
        for _ = 1, 40 do
            g:update(DT, { aimX = 0, aimY = -1 })
            if not g.jaw then break end
        end
        t.ok(inside.dead, "the bite swallows")
        t.ok(not ring.dead and (ring.venomStacks or 0) > 0, "the ring is marked (Venom Glands)")
        t.ok((far.venomStacks or 0) == 0, "beyond it, nothing")
    end,

    -- The owner (2026-12-01): its damage, spit rate and speed go to the Jaw.
    ["the moray's damage, spit rate and speed buffs go to its Jaw"] = function(t)
        local StatBuffs = require("statbuffs")
        local g = Game.new({ seed = 3 })
        g:setCreature("moray")
        g:keypressed("return")
        local regen, speed = g.stats.jawRegen, g.stats.jawSpeed
        t.near(speed, Game.JAW_SPEED, 1e-9)
        t.eq(StatBuffs.name(StatBuffs.def("quicker", g)), "Jaw Regrowth")
        t.ok(StatBuffs.allowed(g, "quicker", Creatures.get("moray").provides), "offered, with no spit")
        -- Swifter Jaw (its speed its flight and its return) is retired (the
        -- owner's pick, 2026-12-03: it measured nothing); a stack taken still
        -- counts.
        t.eq(StatBuffs.name(StatBuffs.def("swifter", g)), "Swifter Jaw")
        t.ok(not StatBuffs.allowed(g, "swifter", Creatures.get("moray").provides), "Swifter Jaw retired")
        -- (Venomous and Acidic ride its Jaw's ring of marks, each once the
        -- family's card is grown: W77.)
        t.ok(not StatBuffs.allowed(g, "venomous", Creatures.get("moray").provides), "no Venom card: no Venomous")
        t.ok(not StatBuffs.allowed(g, "acidic", Creatures.get("moray").provides), "no Acid card: no Acidic")
        local carded = { creatureId = "moray", items = { venom_glands = 1, caustic_spit = 1 } }
        t.ok(StatBuffs.allowed(carded, "venomous", Creatures.get("moray").provides), "with one, Venomous")
        t.ok(StatBuffs.allowed(carded, "acidic", Creatures.get("moray").provides), "with one, Acidic")
        local s = Game.statsWithBuff(g, "quicker")
        t.near(s.jawRegen, regen / 1.10, 1e-9, "the Jaw regrows 10% sooner")
        s = Game.statsWithBuff(g, "swifter")
        t.near(s.jawSpeed, speed * 1.12, 1e-9, "and flies 12% faster")
        s = Game.statsWithBuff(g, "sharper")
        t.near(s.damage, 1.1, 1e-9, "and hits 10% harder (on a boss: game.lua jawDevour)")
        -- Wider Jaw: the Moray's own (the owner, 2026-12-01).
        t.ok(StatBuffs.allowed(g, "wider", Creatures.get("moray").provides), "Wider Jaw, the Moray's")
        t.near(Game.statsWithBuff(g, "wider").jawRadius, g.stats.jawRadius * (1 + StatBuffs.JAW_WIDER), 1e-9,
            "the bite 10% wider")
        -- (the Spitfin's own are its spit's)
        local f = Game.new({ seed = 3 })
        f:keypressed("return")
        t.ok(not StatBuffs.allowed(f, "wider", Creatures.get("spitfin").provides), "no Wider Jaw for the Spitfin")
        t.eq(StatBuffs.name(StatBuffs.def("quicker", f)), "Quicker Spit")
        t.near(Game.statsWithBuff(f, "quicker").jawRegen, f.stats.jawRegen, 1e-12)
    end,

    ["a moray grows a Jaw charge from 20 kills"] = function(t)
        local g = quiet(Game.new({ seed = 3 }))
        g:setCreature("moray")
        g:keypressed("return")
        quiet(g)
        g.bombCharges, g.bombCharge = 0, 0
        for _ = 1, 20 do
            drone(g, 480, 200, 0.01)
            g.bullets = { { x = 476, y = 190, w = 9, h = 18, owner = "player", vx = 0, vy = 0, damage = 1, pierce = 0 } }
            g:update(DT, {})
        end
        t.eq(g.bombCharges, 1, "20 kills grow one charge")
    end,

    -- The user (2026-11-29): the Jaw is the Moray's signature, so it also
    -- regrows on its own, without a single kill: a charge every 30 s (6 s at
    -- first; the balance pass found that won 72% of bot runs).
    ["no Jaw regrows on its own at first; with jawRegen it does"] = function(t)
        local function idle(creature, items)
            local g = Game.new({ seed = 3 })
            g:setCreature(creature)
            g:keypressed("return")
            for id, n in pairs(items or {}) do H.give(g, id, n) end
            quiet(g)
            g.fireCooldown = math.huge
            g.bombCharges, g.bombCharge = 0, 0
            return g
        end
        -- No creature but the Moray regrows a Jaw on its own (the Spitfin
        -- has none; the Eel's Gorge comes from kills): its regrowth came back
        -- at every 4 s (the owner, 2026-11-30). The mechanism: jawRegen.
        local base = idle("harpoon_eel")
        t.eq(base.stats.jawRegen, 0, "no timed regrowth for the Eel")
        H.run(base, 40)
        t.eq(base.bombCharges, 0, "40 s idle: nothing")
        local moray = idle("moray")
        H.run(moray, 2.1)
        t.eq(moray.bombCharges, 1, "the Moray: a charge in 2 s, no kills")
        local g = idle("moray")
        local R = 30
        g.stats.jawRegen = R
        H.run(g, R - 0.1)
        t.eq(g.bombCharges, 0, "not yet just before it")
        H.run(g, 0.2)
        t.eq(g.bombCharges, 1, "a charge at the regrowth time, with no kills")
        H.run(g, 2 * R + 0.1)
        t.eq(g.bombCharges, 3, "and on to a full Jaw")
        H.run(g, R + 1)
        t.eq(g.bombCharges, 3, "never past the cap")
        local s = idle("spitfin")
        s.stats.jawRegen = R
        H.run(s, R + 1)
        t.eq(s.bombCharges, 0, "the Spitfin has no Jaw at all")
    end,

    -- The Jaw is the Moray's (the user's playtest notes, 2026-11-29): the
    -- others grow no charges, launch nothing and have no rescue; the Eel keeps
    -- its gorge; the Jaw items are offered only to a creature with a Jaw.
    ["only the Moray launches a Jaw; the others grow no charges and have no rescue"] = function(t)
        for _, id in ipairs({ "spitfin", "glass_medusa", "deepshell", "anglerfish" }) do
            local g = Game.new({ seed = 3 })
            g:setCreature(id)
            g:keypressed("return")
            quiet(g)
            t.eq(g.bombCharges, 0, id .. " starts with none")
            for _ = 1, 40 do
                drone(g, 480, 200, 0.01)
                g.bullets = { { x = 476, y = 190, w = 9, h = 18, owner = "player", vx = 0, vy = 0, damage = 1, pierce = 0 } }
                g:update(DT, {})
            end
            t.eq(g.bombCharges, 0, id .. ": 40 kills grow no charge")
            g.bombCharges = 1                              -- even if one were held
            g:update(DT, { bomb = true })
            t.eq(g.jaw, nil, id .. " launches no Jaw")
        end
        local m = Game.new({ seed = 3 })
        m:setCreature("moray")
        m:keypressed("return")
        quiet(m)
        m:update(DT, { bomb = true })
        t.ok(m.jaw, "the Moray launches its Jaw")
        local rng = RNG.new(2)
        local jawItems = { thrashing_jaw = true, cold_light = true, jaw_volley = true, bone_crusher = true,
                           twin_jaw = true, adrenal_core = true }
        for _ = 1, 600 do
            for _, id in ipairs(Pool.offer(rng, Game.new({ seed = 1 }), 3, { provides = Creatures.DEFS.spitfin.provides })) do
                t.ok(not jawItems[id], "the Spitfin was offered " .. id)
            end
        end
        local seen = {}
        for _ = 1, 3000 do
            local eel = Game.new({ seed = 1 })
            eel:setCreature("harpoon_eel")                  -- (a new card is offered by the run's creature)
            for _, id in ipairs(Pool.offer(rng, eel, 3, { provides = Creatures.DEFS.harpoon_eel.provides })) do
                seen[id] = true
            end
        end
        t.ok(seen.thrashing_jaw and seen.cold_light, "the Eel (its gorge) is offered the charge items")
        t.ok(not seen.twin_jaw, "but not Twin Jaw, which widens a launched Jaw")
    end,

    -- The owner, 2026-12-06: "we just need to buff the base of all the
    -- creatures a little bit": every creature starts with a second chitin
    -- layer (a new player died on the second hit in wave 2).
    -- The same decision's second part: +10% fire rate, each creature's own
    -- attack. A rate buff is a cooldown cut (x1/1.1), as the Quicker Spit buff.
    ["every creature's own attack is 10% quicker at the start, before any card or Workshop"] = function(t)
        local function start(id)
            local g = Game.new({ seed = 1 })
            g:setCreature(id)
            g:keypressed("return")
            return g.stats
        end
        local B, R = Stats.BASE, Creatures.FIRE_RATE
        t.near(R, 1.1, 1e-12)
        t.near(start("spitfin").fireCooldown, B.fireCooldown / 1.1, 1e-12, "the Spitfin's spit")
        t.near(start("glass_medusa").fireCooldown, B.fireCooldown / 1.1, 1e-12, "the Glass Medusa's globs")
        t.near(start("deepshell").fireCooldown, B.fireCooldown * 1.3 / 1.1, 1e-12, "the Deepshell's spit (its x1.3 gap kept)")
        t.near(start("moray").jawRegen, 2 / 1.1, 1e-12, "the Moray's Jaw regrowth follows the spit's rate")
        t.near(start("anglerfish").lureSpin, B.lureSpin * 1.1, 1e-12, "the Anglerfish's pulse")
        local tiger = start("harpoon_eel")
        t.near(tiger.dashCooldown, B.dashCooldown / 1.1, 1e-12, "the Tiger's dash (its bite) regrows 10% sooner")
        for _, id in ipairs({ "spitfin", "moray", "glass_medusa", "deepshell", "anglerfish" }) do
            t.near(start(id).dashCooldown, B.dashCooldown, 1e-12, id .. "'s dash is as before")
        end
    end,

    -- The third part: +10% swim speed (340 -> 374 px/s), every creature.
    ["every creature swims 10% faster at the start, before any card or Workshop"] = function(t)
        t.near(Stats.BASE.moveSpeed, 340 * 1.1, 1e-9)
        for _, id in ipairs(Creatures.ORDER) do
            local g = Game.new({ seed = 1 })
            g:setCreature(id)
            g:keypressed("return")
            t.near(g.stats.moveSpeed, 374, 1e-9, id .. " swim speed")
        end
    end,

    ["every creature starts a run with 50 health and 20 chitin, before any card or Workshop"] = function(t)
        t.eq(Stats.BASE.hpMax, 50); t.eq(Stats.BASE.chitinMax, 20)
        for _, id in ipairs(Creatures.ORDER) do
            local g = Game.new({ seed = 1 })
            g:setCreature(id)
            g:keypressed("return")
            t.eq(g.stats.hpMax, 50, id .. " health"); t.eq(g.stats.chitinMax, 20, id .. " chitin")
            t.eq(g.hp, 50, id .. " starts whole"); t.eq(g.chitin, 20); t.eq(g.spare, 0)
        end
    end,

}
