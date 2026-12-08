-- Reef Reaper -- the new cards' behaviours (the card set, phase D: cards.lua,
-- marks.lua; research/card-set.md, local). Pure Lua: no LOVE calls.
--
-- Every hook reads live cards only (cards.lua LIVE), so a part's behaviours
-- wake when it goes live; until then the old cards (traits.lua, arsenal.lua,
-- items.lua, upgrades.lua) stay in charge. Hooks, called by game.lua:
--   onKill(state, a, bite)      a fish killed (after the old cards' onKill)
--   onHit(state, a, dmg, src)  every hit of your attack on a fish: globs,
--       shells ("attack"), shot types ("shot"), each tick of the
--       Anglerfish's glow ("aura"), the Tiger's bite ("burst"). The
--       draft's "one on-hit hook for every attack" (card-set.md 13.5); the old
--       Traits.onHit stays on globs and shot types only.
-- game.lua's helpers come through traits.lua's binding (Traits.api).

local Cards = require("cards")
local Marks = require("marks")

local CardFx = {}

local function api() return require("traits").api() end

-- A live card's tier in the run: 0 when not grown, or not live.
function CardFx.tier(state, id)
    if not Cards.live(id) then return 0 end
    return (state.items and state.items[id]) or 0
end
local tier = CardFx.tier

-- The Maw's numbers (card-set.md section 3), by tier. Estimates.
CardFx.T = {
    venom   = { time = { 4, 6, 6 }, spillAt = 8, spill = 2, spillR = 60 },
    caustic = { time = { 4, 6, 6 }, splashR = 50, splash = 0.5 },
    numbing = { chance = { 0.10, 0.15, 0.15 }, time = 1, arcR = 120, arc = 0.5 },
    mindrot = { chance = { 0.15, 0.20, 0.20 } },      -- (a chance a hit: the owner's pick, 2026-12-02)
    sepia   = { time = { 1.5, 2.5, 2.5 } },
    -- The Jaw cards (the Moray's Jaw; the Eel's gorge, kind "gorge").
    cold    = { freeze = { 1, 1.5, 1.5 }, arcs = 4, arc = 1.0, arcR = 400 },
    volley  = { n = { 6, 9, 9 } },
    gastric = { stacks = { 3, 5, 5 }, reach = 2, pool = 3, dps = 1.0 },
    bone    = { time = { 2, 3, 3 } },
    thrash  = { chain = 2 },
    -- Nacre Throat: shots swallowed for a shell (each creature's own).
    nacre   = { every = { 3, 2, 2 }, shellHit = { 1.2, 1.4, 1.4 }, wide = 2 },
}

-- A spore (card-set.md 1.1): a small glob that hunts the nearest fish, at
-- SPORE_DAMAGE x your damage.
CardFx.SPORE_DAMAGE, CardFx.SPORE_SPEED = 0.8, 0.7

-- n spores out of (x, y) in a ring, credited to src; hatch: a spore's kill
-- hatches one more (which never hatches again); hatchling: a spore's kill
-- hatches a hatchling (Spore Puff III: arsenal.lua). Returns the first spore.
-- Made under its own source, so the Spine's cards never take a spore for
-- the spit (cardfx2.lua decorate passes by a glob with a source). A spore
-- made with none was decorated as the spit: Seeking Spit III made it a
-- seeker, whose miss hatched another at the top edge, flying up and out at
-- once, and so on without end (W89; the owner, 2026-12-08: "a weird green
-- effect lingering at the top of the screen").
function CardFx.spores(state, x, y, n, src, hatch, hatchling)
    local A = api()
    local speed = state.stats.bulletSpeed * CardFx.SPORE_SPEED
    local prevSrc, first = state.dmgSrc, nil
    state.dmgSrc = src or "spore"
    for k = 1, n do
        local ang = (k / n) * 2 * math.pi
        local g = A.addGlob(state, x, y, math.sin(ang) * speed, -math.cos(ang) * speed, "spread", CardFx.SPORE_DAMAGE)
        first = first or g
        g.src = src
        -- (a spore is the brood's, not your attack: none of the attack's
        -- pierce, Skewer's through every fish among it; the lab, 2026-12-02,
        -- found Fruiting Body's spores carrying Skewer through whole schools)
        g.pierce, g.hits = 0, nil
        g.mods = g.mods or {}
        g.mods.seek, g.mods.eggs = require("traits").SPORE_SEEK, nil
        g.hatch = hatch or nil
        g.hatchling = hatchling or nil
        g.spore = true
    end
    state.dmgSrc = prevSrc
    A.emit(state, "sporemother", x, y)
    return first
end

-- Damage dealt for card id (credited to it on the damage screen).
local function as(state, id, fn)
    local prev = state.dmgSrc
    state.dmgSrc = id
    fn()
    state.dmgSrc = prev
end

local function near(state, a, r, fn)
    local A = api()
    for _, o in ipairs(state.aliens) do
        if o ~= a and not o.dead and A.isSolid(o) then
            local dx, dy = o.cx - a.cx, o.cy - a.cy
            if dx * dx + dy * dy <= r * r then fn(o) end
        end
    end
end

-- Every hit of your attack on fish a, for dmg (src: see above). The Maw's
-- marks.
-- The family ranks that answer a hit of your attack, from any source (the
-- spit, a burst, the glow, the Jaw's ring; the owner's picks, 2026-12-01):
-- Brittle (Acid 4): a fish at full corrode shatters: half the hit again
-- to it and the fish within BRITTLE_R, and its stacks clear. Conduct (Light
-- 6): a hit on a paralysed fish paralyses the nearest fish CONDUCT_PARA s.
CardFx.BRITTLE_R, CardFx.CONDUCT_R, CardFx.CONDUCT_PARA = 50, 180, 0.5
function CardFx.rankHit(state, a, dmg)
    local Traits, A = require("traits"), api()
    if Traits.rank(state, "ACID", 4) and (a.corrodeT or 0) > 0 then
        local full = Marks.CORRODE_MAX + require("cardfx2").corrodeExtra(state)
        if (a.corrodeStacks or 0) >= full then
            local whole = require("crestfx").banner(state, "ACID", 4)    -- (the Acid Banner: the whole hit, wider)
            local burst = whole and dmg or (dmg * Marks.CORRODE_EACH * a.corrodeStacks)
            local R = whole and require("crestfx").B.brittleR or CardFx.BRITTLE_R
            a.corrodeStacks, a.corrodeT = 0, 0
            local prev = state.plain
            state.plain = true                                 -- (its burst sets off nothing more)
            as(state, "rank:ACID", function() A.hurtAround(state, a.cx, a.cy, R, burst) end)
            state.plain = prev
            A.emit(state, "caustic", a.cx, a.cy, { radius = R })
        end
    end
    if not a.dead and (a.para or 0) > 0 and Traits.rank(state, "LIGHT", 6) then
        local times = require("crestfx").num(state, "LIGHT", 6, "conduct", 1)   -- (the Light Banner: 2)
        for _ = 1, times do
            local best, bd = nil, CardFx.CONDUCT_R * CardFx.CONDUCT_R
            for _, o in ipairs(state.aliens) do
                if o ~= a and not o.dead and A.isSolid(o) and (o.para or 0) <= 0 then
                    local d = (o.cx - a.cx) ^ 2 + (o.cy - a.cy) ^ 2
                    if d < bd then best, bd = o, d end
                end
            end
            if not (best and Marks.paralyse(state, best, CardFx.CONDUCT_PARA)) then break end
            A.emit(state, "arc", a.cx, a.cy, { tx = best.cx, ty = best.cy })
        end
    end
end

function CardFx.onHit(state, a, dmg, src, glob)
    require("cardfx2").onHit(state, a, dmg, src, glob)          -- the expansion's (first: "poisoned" is before this hit)
    require("fuse").onHit(state, a, glob)                       -- the fusions
    if glob and glob.hatch and a and a.dead then
        CardFx.spores(state, a.cx, a.cy, 1, glob.src, false)      -- a spore's kill hatches one more
    end
    if glob and glob.hatchling and a and a.dead then require("arsenal").addHatchling(state, a.cx, a.cy) end
    if glob and glob.corrode and a and not a.dead then Marks.corrode(state, a, glob.corrode) end   -- Remora III
    if glob and glob.inkHit and a and not a.dead then Marks.ink(state, a, glob.inkHit) end      -- Undertow III
    if src == "attack" and a and not a.dead and tier(state, "skewer") >= 3 then Marks.corrode(state, a, 1) end   -- Skewer III
    CardFx.finsHit(state, a, src, glob)
    CardFx.eyesHit(state, a, src)
    if glob and glob.sporeSac and a then CardFx.sacBurst(state, glob, a.cx, a.cy) end   -- Spore Sacs: its sac bursts
    if a then CardFx.runBack(state, a) end                       -- Far Sight III: the ink runs on
    if not a or a.dead then return end
    CardFx.rankHit(state, a, dmg or state.stats.damage)          -- Brittle, Conduct (the family ranks)
    if a.dead then return end
    CardFx.spineHit(state, a, dmg or state.stats.damage, src, glob)
    local T, A = CardFx.T, api()
    dmg = dmg or state.stats.damage
    -- Venom Glands: a poison stack a hit (the Medusa's sting adds its own:
    -- two in all), lasting 6 s from II; III spills 2 onto fish near a fish
    -- that reaches 8.
    local n = tier(state, "venom_glands")
    if n > 0 then
        Marks.poison(state, a, 1)
        a.venom = math.max(a.venom or 0, T.venom.time[n])
        if n >= 3 and (a.venomStacks or 0) >= T.venom.spillAt and not a.spilled then
            a.spilled = true
            near(state, a, T.venom.spillR, function(o) Marks.poison(state, o, T.venom.spill) end)
        end
    end
    -- Caustic Spit: a corrode stack a hit (4 s, 6 s from II); III: a hit on a
    -- fish already at 5 stacks splashes half its damage within 50 px.
    n = tier(state, "caustic_spit")
    if n > 0 then
        local full = (a.corrodeStacks or 0) >= Marks.CORRODE_MAX
        Marks.corrode(state, a, 1, T.caustic.time[n])
        if n >= 3 and full then
            as(state, "caustic_spit", function()
                A.hurtAround(state, a.cx, a.cy, T.caustic.splashR, dmg * T.caustic.splash, a)
            end)
            A.emit(state, "caustic", a.cx, a.cy, { radius = T.caustic.splashR })
        end
    end
    -- Numbing Spit: a chance to paralyse for 1 s; III: a hit on a fish
    -- already paralysed arcs to the nearest fish for half.
    n = tier(state, "numbing_spit")
    if n > 0 then
        local held = (a.para or 0) > 0
        if state.rng:random() < T.numbing.chance[n] then Marks.paralyse(state, a, T.numbing.time) end
        if n >= 3 and held then
            local o = A.nearestFish(state, a.cx, a.cy, T.numbing.arcR, { [a] = true })
            if o then
                as(state, "numbing_spit", function() A.damageFish(state, o, dmg * T.numbing.arc) end)
                A.emit(state, "arc", a.cx, a.cy, { tx = o.cx, ty = o.cy })
            end
        end
    end
    -- Mindrot: a chance a hit (15%, 20% from II) turns the fish on its school.
    n = tier(state, "mindrot")
    if n > 0 and not a.frenzy and state.rng:random() < T.mindrot.chance[n] then
        if Marks.turn(state, a) and n >= 2 and state.creatureId == "glass_medusa" then
            a.huntKills = 2                         -- the Medusa's II: it hunts until it kills 2
        end
    end
    -- Sepia Spit: hits ink fish (they fire on their own school) for 1.5 s, 2.5 s from
    -- II; III: a fish you ink, by any ink, fires at once (marks.lua, ink.lua
    -- panic; the owner's rework, 2026-12-04: it swam at half speed).
    n = tier(state, "sepia_spit")
    if n > 0 then Marks.ink(state, a, T.sepia.time[n]) end
end

-- The spit fired a volley (game.lua firePlayerVolley): the expansion's.
function CardFx.volley(state, mx, my, ax, ay, speed, vm)
    require("cardfx2").volley(state, mx, my, ax, ay, speed, vm)
end

-- How far a crack wipes shots, times the usual (game.lua hurtPlayer).
function CardFx.crackReach(state)
    return math.max((tier(state, "evasive") > 0) and 2 or 1, require("cardfx2").crackReach(state))
end

-- Stat modifiers from live cards (stats.lua format; game.lua applyUpgrades).
function CardFx.mods(state)
    local out = {}
    -- Acid Lance III (the expansion): your attack passes through 1 more fish.
    if tier(state, "acid_lance") >= 3 then
        out[#out + 1] = { stat = "globPierce", add = 1 }
    end
    -- Nacre Throat, the Deepshell's: its shells hit 20% harder (40% from II).
    -- Barbed Spines: globs pass through more fish (the Eel's snap reaches
    -- farther instead: cardfx2.lua snapReach).
    local p = tier(state, "pierce")
    if p > 0 and state.creatureId ~= "harpoon_eel" then
        out[#out + 1] = { stat = "globPierce", add = CardFx.S.pierce.glob[p] }
    end
    local n = tier(state, "nacre_throat")
    if n > 0 and state.creatureId == "deepshell" then
        out[#out + 1] = { stat = "shellDamage", mul = CardFx.T.nacre.shellHit[n] }
    end
    -- Ink Sac: you stay untouchable longer after a crack.
    local es = tier(state, "evasive")
    if es > 0 then out[#out + 1] = { stat = "invulnTime", add = CardFx.H.inksac.safe[es] } end
    -- Nautilus Eye II: 10 more max health (W73: was 10 more chitin).
    if tier(state, "nautilus_eye") >= 2 then out[#out + 1] = { stat = "hpMax", add = CardFx.E.nautilus.hp } end
    -- Skewer: your attack passes through every fish.
    if tier(state, "skewer") > 0 then
        out[#out + 1] = { stat = "globPierce", add = 1000 }
    end
    -- Lantern Bulb: two glowing lures (three from II).
    n = tier(state, "lantern_bulb")
    if n > 0 then out[#out + 1] = { stat = "lureCount", add = CardFx.G.lures.n[n] } end
    return require("cardfx2").mods(state, out)                 -- Turtle Shell (the expansion's Crest)
end

-- Nacre Throat (card-set.md M7): shots swallowed. The spitters load a shell
-- every 3 (2 from II); the Deepshell a shell each, as its own swallow does;
-- the Eel primes a gorging dash every 3 (2); the Anglerfish's next pulse
-- grows twice as wide every 3 (2).
function CardFx.swallowed(state, x, y, count)
    local n = tier(state, "nacre_throat")
    if n <= 0 then return end
    local A = api()
    for _ = 1, count or 1 do
        A.emit(state, "ghost", x, y)
        if state.creatureId == "deepshell" then
            A.addShell(state, x, y)
        else
            state.nacreCount = (state.nacreCount or 0) + 1
            if state.nacreCount >= CardFx.T.nacre.every[n] then
                state.nacreCount = 0
                require("cardfx2").loadShell(state, x, y)    -- (a gorge, a wide pulse, a shell)
            end
        end
    end
end

local function overlap(e, g)
    return e.x < g.x + g.w and e.x + e.w > g.x and e.y < g.y + g.h and e.y + e.h > g.y
end

-- Each tick, after the old shot pass: what swallows shots. A spitter's globs;
-- from III, a spitter's shells too. (The Tiger's bite swallows instead:
-- cardfx2.lua snapDone.)
function CardFx.swallowPass(state)
    local n = tier(state, "nacre_throat")
    if (n <= 0 and tier(state, "rebound") < 3) or state.creatureId == "anglerfish" then return end   -- (its glow swallows as it pulses)
    local bullets = state.bullets
    local eaters
    for _, b in ipairs(bullets) do
        if b.owner == "player" and not b.spent and (n > 0 or b.bounced) then
            local eats
            if state.creatureId == "harpoon_eel" then eats = false
            elseif b.shell then eats = n >= 3
            else eats = true end
            if b.bounced and tier(state, "rebound") >= 3 then eats = true end
            if eats then
                eaters = eaters or {}
                eaters[#eaters + 1] = b
            end
        end
    end
    if not eaters then return end
    local kept = 0
    for i = 1, #bullets do
        local e = bullets[i]
        local gone = false
        if e.owner == "alien" then
            for _, g in ipairs(eaters) do
                if overlap(e, g) and not (g.bounced and g.ateOne and tier(state, "nacre_throat") <= 0) then
                    gone = true
                    if g.bounced then g.ateOne = true end   -- (Rebound III: the next shot)
                    CardFx.swallowed(state, e.x + e.w / 2, e.y + e.h / 2)
                    break
                end
            end
        end
        if not gone then
            kept = kept + 1
            bullets[kept] = e
        end
    end
    for i = #bullets, kept + 1, -1 do bullets[i] = nil end
end

-- The Anglerfish's pulse at (x, y), reach r: Nacre Throat's swallow of the
-- shot nearest in the glow, and the wide pulse. Returns the reach's multiplier
-- for this pulse. (A wide pulse any card primed goes out with or without
-- Nacre Throat, W74: Pearl Heart's and the like stayed primed for good.)
function CardFx.pulse(state, x, y, r)
    if state.creatureId ~= "anglerfish" then return 1 end
    local n = tier(state, "nacre_throat")
    local mul = 1
    local bullets = state.bullets
    if state.widePulse then
        state.widePulse = nil
        mul = CardFx.T.nacre.wide
        if n >= 3 then                                    -- III: a wide pulse swallows every shot inside it
            local R = r * mul
            for i = #bullets, 1, -1 do
                local e = bullets[i]
                if e.owner == "alien" then
                    local dx, dy = e.x + e.w / 2 - x, e.y + e.h / 2 - y
                    if dx * dx + dy * dy <= R * R then
                        table.remove(bullets, i)
                        CardFx.swallowed(state, x + dx, y + dy)
                    end
                end
            end
            return mul
        end
    end
    if n <= 0 then return mul end
    local best, bestD = nil, r * r
    for i, e in ipairs(bullets) do
        if e.owner == "alien" then
            local dx, dy = e.x + e.w / 2 - x, e.y + e.h / 2 - y
            local d = dx * dx + dy * dy
            if d <= bestD then best, bestD = i, d end
        end
    end
    if best then
        local e = table.remove(bullets, best)
        CardFx.swallowed(state, e.x + e.w / 2, e.y + e.h / 2)
    end
    return mul
end

-- The Eel's gorging burst wiped count shots at (x, y): Nacre Throat III
-- counts them as swallowed.
function CardFx.gorgeWiped(state, count, x, y)
    if count > 0 and tier(state, "nacre_throat") >= 3 and state.creatureId == "harpoon_eel" then
        CardFx.swallowed(state, x, y, count)
    end
end

-- ---------------------------------------------------------------------------
-- The Spine: the shape of your attack (card-set.md section 4). The shot types
-- (Acid Jet, Shock Coil, Spine Burst) keep their engine (shots.lua; their
-- numbers pinned below while the Spine is live); the Anglerfish's cards shape
-- its glow instead: a beam, a rolling ring, edge arcs, edge spores, a shove,
-- nettles.
-- ---------------------------------------------------------------------------
CardFx.S = {
    -- (III: 3 more fish, was every fish, 2026-12-08, W74: passing through
    -- every fish is the Skewer keystone's.)
    pierce  = { glob = { 1, 2, 3 }, eel = { 2, 3, 1000 } },
    arc     = { jumps = { 1, 2, 2 }, range = 100, share = 0.5, para = 0.5 },
    -- Spore Sacs (the owner's pick, 2026-12-04, once the Maws made the fan):
    -- every 4th volley (3rd at III) a slow sac that bursts on its first hit
    -- into hunting spores.
    sac     = { every = { 4, 4, 3 }, spores = { 4, 6, 6 }, speed = 0.6 },
    coil    = { para = 1, chance = 0.25 },       -- Shock Coil III: a chance a ring's hit paralyses (as Static Spit III)
    stick   = { time = 2, r = 10, share = 0.55 },-- Spine Burst III: spines that miss stick
    nettle  = { r = { 40, 60, 60 }, linger = 1.5, every = 0.5, carry = { 3, 5, 5 } },
    tidal   = { push = { 40, 80, 80 }, ink = 1.5 },
    sporing = { n = { 1, 2, 2 } },
    beam    = { reach = 3, width = 0.45 },       -- the Anglerfish's Acid Jet: 3x its reach, a band
    ring    = { reach = { 2, 2.5, 2.5 }, speed = 520, band = 26 },
    reel    = { back = { 0.5, 0.8, 1.0 } },
}

local function held(state, id) return tier(state, id) > 0 end
local function angler(state) return state.creatureId == "anglerfish" end

-- The spit's shape before the cards shape it (from upgrades.lua, D11): one
-- maw spitting straight up. barrels are the x offsets of the maws, fan the
-- angles of the angled globs (radians from straight up), globDamage each
-- glob's share, look the art.
CardFx.FAN_STEP = math.rad(10)    -- angle between neighbouring fanned globs
CardFx.BARREL_GAP = 14            -- px between two Maws' globs side by side
CardFx.SKEWER_SPLASH = 0.5        -- Skewer: splash damage, as a share of the glob's damage
CardFx.SKEWER_RADIUS = 60         -- px around each fish a Skewer glob hits
function CardFx.baseWeapon()
    return { barrels = { 0 }, fan = {}, pierce = 0, globDamage = 1, look = "basic" }
end

-- A spitter's weapon shape (game.lua applyUpgrades): a glob a Maw (the
-- owner, 2026-12-04: "two maws = old double shot, three maws = old fan
-- shot"; body.lua Body.maws), each at full damage (their pick). An even
-- count spits two side by side, an odd one from the middle; the rest fan
-- out in pairs: 1 one glob, 2 the double, 3 the 3-way fan, 4 the double
-- and a pair either side.
function CardFx.weapon(state, w)
    if w and tier(state, "skewer") > 0 then w.skewer = true end        -- Skewer (the Crest): the splash
    local n = require("body").maws(state)
    local even = n % 2 == 0
    w.barrels = even and { -CardFx.BARREL_GAP / 2, CardFx.BARREL_GAP / 2 } or { 0 }
    w.fan = {}
    for k = 1, math.floor((n - (even and 2 or 1)) / 2) do
        w.fan[#w.fan + 1] = -k * CardFx.FAN_STEP
        w.fan[#w.fan + 1] = k * CardFx.FAN_STEP
    end
end

-- Spore Sacs: count a volley (or the Eel's snap) and, every few, add a
-- slow sac from (x, y) along (ax, ay) that bursts on its first hit into
-- spores (CardFx.sacBurst). mul: its damage, as a glob's. Returns the sac.
function CardFx.sac(state, x, y, ax, ay, speed, mul)
    local n = tier(state, "spread")
    if n <= 0 then return nil end
    local S = CardFx.S.sac
    state.sacCount = (state.sacCount or 0) + 1
    if state.sacCount % S.every[n] ~= 0 then return nil end
    local g = api().addGlob(state, x, y, ax * speed * S.speed, ay * speed * S.speed, "heavy", mul or 1)
    g.sporeSac = S.spores[n]
    g.pierce, g.hits = 0, nil                                     -- (it bursts on its first hit)
    return g
end
-- A sac's first hit, at (x, y): its spores burst out to hunt.
function CardFx.sacBurst(state, glob, x, y)
    local n = glob and glob.sporeSac
    if not n then return end
    glob.sporeSac = nil
    CardFx.spores(state, x, y, n, "spread")
end

-- Arcs from fish a: up to jumps fish, one after another, each for share of
-- dmg; III paralyses the last.
local function arcs(state, a, dmg, jumps, para)
    local A, S = api(), CardFx.S.arc
    local from, skip, last = a, { [a] = true }, nil
    for _ = 1, jumps do
        local o = A.nearestFish(state, from.cx, from.cy, S.range, skip)
        if not o then break end
        skip[o] = true
        as(state, "arc_nerve", function() A.damageFish(state, o, dmg * S.share) end)
        A.emit(state, "arc", from.cx, from.cy, { tx = o.cx, ty = o.cy })
        last, from = o, o
    end
    if para and last and not last.dead then Marks.paralyse(state, last, S.para) end
end

-- The Spine's part of a hit (from CardFx.onHit).
function CardFx.spineHit(state, a, dmg, src, glob)
    local S = CardFx.S
    local n = tier(state, "pierce")                 -- Barbed Spines III: a hit corrodes
    if n >= 3 and src == "attack" then Marks.corrode(state, a, 1) end
    n = tier(state, "arc_nerve")                    -- Arc Nerve (the Anglerfish's arcs from its pulse)
    if n > 0 and src ~= "aura" then arcs(state, a, dmg, S.arc.jumps[n], n >= 3) end
    if src == "shot" then
        local Shots = require("shots")
        local id, t = Shots.held(state)
        if id == "acid_jet" and t >= 3 then Marks.corrode(state, a, 1) end           -- Acid Jet III
        -- Shock Coil III: a chance a ring's hit paralyses (the owner's pick,
        -- 2026-12-03: two rings in a row on one fish rarely came).
        if id == "shock_coil" and t >= 3 and state.rng:random() < S.coil.chance then
            Marks.paralyse(state, a, S.coil.para)
        end
    end
    n = tier(state, "nettle_burst")                 -- Nettle Burst (the Anglerfish's: fish leaving its glow)
    if n > 0 and not angler(state) then
        local r = S.nettle.r[n]
        Marks.poison(state, a, 1)
        near(state, a, r, function(o) Marks.poison(state, o, 1) end)
        if n >= 3 then
            local cf = CardFx.state(state)
            cf.nettles[#cf.nettles + 1] = { x = a.cx, y = a.cy, r = r, t = S.nettle.linger, tick = S.nettle.every }
        end
    end
    if glob and glob.mods and glob.mods.reel and glob.mods.reel.back and tier(state, "reel_line") >= 3
       and not glob.mods.reel.drag and a.type ~= "mothership" and not a.boss then
        glob.mods.reel.drag = a                     -- Reel Line III: the first fish it meets comes home with it
    end
end

-- The cards' own state in a run.
function CardFx.state(state)
    local cf = state.cardfx
    if not cf then
        cf = { nettles = {}, spines = {}, rings = {}, inGlow = {} }
        state.cardfx = cf
    end
    return cf
end

-- A glob of yours left the water (game.lua's shot pass): Spine Burst III's
-- spines that hit nothing stick where they left, cutting fish 2 s.
function CardFx.globGone(state, b)
    require("cardfx2").globGone(state, b)                       -- the expansion's Spine
    if b.spine and not next(b.hits or {}) and tier(state, "spine_burst") >= 3 then
        local W = state.world
        local cf = CardFx.state(state)
        cf.spines[#cf.spines + 1] = { x = math.max(0, math.min(W.w, b.x + b.w / 2)),
            y = math.max(W.top, math.min(W.bottom, b.y + b.h / 2)), t = CardFx.S.stick.time,
            damage = (b.damage or state.stats.damage), hit = {} }
    end
end

-- The clear's end (W67): the cards' things in the water go before the picks.
function CardFx.settle(state)
    local cf = state.cardfx
    if cf then cf.nettles, cf.spines, cf.rings, cf.husks, cf.ghost = {}, {}, {}, nil, nil end
    require("cardfx2").settle(state)
end

-- Each tick: nettles, stuck spines, the Anglerfish's rolling rings and the
-- nettles its glow leaves on fish.
function CardFx.tick(state, dt)
    require("cardfx2").tick(state, dt)                         -- the expansion's
    require("trophyfx").tick(state, dt)                        -- the boss trophies (their clocks)
    require("statbuffs").tick(state, dt)                       -- Pearling
    CardFx.finsTick(state, dt)
    CardFx.gillsTick(state, dt)
    CardFx.eyesTick(state, dt)
    CardFx.bellyTick(state, dt)
    CardFx.hideTick(state, dt)
    CardFx.heartTick(state, dt)
    local cf = state.cardfx
    if not cf then return end
    local A, S = api(), CardFx.S
    for i = #cf.nettles, 1, -1 do
        local f = cf.nettles[i]
        f.t, f.tick = f.t - dt, f.tick - dt
        if f.tick <= 0 then
            f.tick = S.nettle.every
            for _, o in ipairs(state.aliens) do
                if not o.dead and A.isSolid(o) then
                    local dx, dy = o.cx - f.x, o.cy - f.y
                    if dx * dx + dy * dy <= f.r * f.r then Marks.poison(state, o, 1) end
                end
            end
        end
        if f.t <= 0 then table.remove(cf.nettles, i) end
    end
    for i = #cf.spines, 1, -1 do
        local sp = cf.spines[i]
        sp.t = sp.t - dt
        for _, o in ipairs(state.aliens) do
            if not o.dead and not sp.hit[o] and A.isSolid(o) then
                local dx, dy = o.cx - sp.x, o.cy - sp.y
                local reach = S.stick.r + math.max(o.w, o.h) / 2
                if dx * dx + dy * dy <= reach * reach then
                    sp.hit[o] = true
                    as(state, "spine_burst", function() A.damageFish(state, o, sp.damage) end)
                end
            end
        end
        if sp.t <= 0 then table.remove(cf.spines, i) end
    end
    for i = #cf.rings, 1, -1 do
        local g = cf.rings[i]
        g.r = g.r + S.ring.speed * dt
        for _, o in ipairs(state.aliens) do
            if not o.dead and not g.hit[o] and A.isSolid(o) then
                local dx, dy = o.cx - g.x, o.cy - g.y
                local d = math.sqrt(dx * dx + dy * dy)
                if d <= g.r + math.max(o.w, o.h) / 2 and d >= g.r - S.ring.band then
                    g.hit[o] = true
                    if g.para and state.rng:random() < S.coil.chance then   -- Shock Coil III (the Anglerfish's rings)
                        Marks.paralyse(state, o, S.coil.para)
                    end
                    CardFx.bait(state, o, g.hold or 0.5)         -- Bright Bait: the ring is the pulse
                    as(state, "shock_coil", function() A.damageFish(state, o, g.damage) end)
                    CardFx.onHit(state, o, g.damage, "aura")
                end
            end
        end
        if g.r >= g.max then table.remove(cf.rings, i) end
    end
    for _, o in ipairs(state.aliens) do
        if o.nettleT and not o.dead then
            o.nettleT = o.nettleT - dt
            o.nettleTick = (o.nettleTick or 1) - dt
            if o.nettleTick <= 0 then
                o.nettleTick = 1
                Marks.poison(state, o, 1)
            end
            if o.nettleT <= 0 then o.nettleT, o.nettleTick = nil, nil end
        end
    end
end

-- The Anglerfish's glow takes a Spine card's shape: "beam" (Acid Jet),
-- "ring" (Shock Coil), or nil for the circle.
function CardFx.auraShape(state)
    if not angler(state) then return nil end
    if held(state, "acid_jet") then return "beam" end
    if held(state, "shock_coil") then return "ring" end
    return nil
end

-- Whether fish a is in the glow's shape at (x, y), reach r (the circle's
-- test is game.lua's).
function CardFx.inBeam(state, a, x, y, r)
    local ax, ay = state.aimX or 0, state.aimY or -1
    local len = r * CardFx.S.beam.reach
    local dx, dy = a.cx - x, a.cy - y
    local along = dx * ax + dy * ay
    local across = math.abs(dx * ay - dy * ax)
    return along >= -r * 0.2 and along <= len and across <= r * CardFx.S.beam.width + math.max(a.w, a.h) / 2
end

-- Bright Bait (the Workshop, W76): for t s, fish a swims stats.baitSlow
-- slower than it would (swarm.lua), on top of the glow's own slow.
function CardFx.bait(state, a, t)
    local k = state.stats.baitSlow or 0
    if k <= 0 then return end
    a.baitSpeed, a.baitT = 1 - k, math.max(a.baitT or 0, t)
end

-- A pulse's ring (the Anglerfish's Shock Coil): it rolls out from (x, y).
function CardFx.ringPulse(state, x, y, r, burn)
    local n = tier(state, "shock_coil")
    local cf = CardFx.state(state)
    cf.rings[#cf.rings + 1] = { x = x, y = y, r = 0, max = r * CardFx.S.ring.reach[n], damage = burn,
        para = n >= 3, hit = {}, hold = (state.auraT or 0) + 0.05 }   -- (hold: Bright Bait's, to the next pulse)
end

-- After the Anglerfish's pulse at (x, y), reach r: edge arcs, edge spores,
-- the shove, and nettles on fish that left the glow.
function CardFx.afterPulse(state, x, y, r, burn)
    if not angler(state) then return end
    local A, S = api(), CardFx.S
    local inside = {}
    for _, o in ipairs(state.aliens) do
        if not o.dead and A.isSolid(o) then
            local dx, dy = o.cx - x, o.cy - y
            local reach = r + math.max(o.w, o.h) / 2
            if dx * dx + dy * dy <= reach * reach then inside[o] = true end
        end
    end
    local n = tier(state, "arc_nerve")              -- arcs from the edge to the nearest fish outside
    if n > 0 then
        local last
        for _ = 1, S.arc.jumps[n] do
            local o = A.nearestFish(state, x, y, r + 400, inside)
            if not o then break end
            inside[o] = true
            local d = math.sqrt((o.cx - x) ^ 2 + (o.cy - y) ^ 2)
            as(state, "arc_nerve", function() A.damageFish(state, o, burn * S.arc.share) end)
            A.emit(state, "arc", x + (o.cx - x) / d * r, y + (o.cy - y) / d * r, { tx = o.cx, ty = o.cy })
            last = o
        end
        if n >= 3 and last and not last.dead then Marks.paralyse(state, last, S.arc.para) end
    end
    n = tier(state, "sporing_glow")                 -- spores from the edge
    if n > 0 then
        local o = A.nearestFish(state, x, y, 2000, nil)
        local ang = o and math.atan2(o.cy - y, o.cx - x) or -math.pi / 2
        for k = 1, S.sporing.n[n] do
            local a2 = ang + (k - (S.sporing.n[n] + 1) / 2) * 0.5
            CardFx.spores(state, x + math.cos(a2) * r, y + math.sin(a2) * r, 1, "sporing_glow")
        end
    end
    n = tier(state, "tidal_glow")                   -- the shove
    if n > 0 then
        for o in pairs(inside) do
            if not o.dead and o.type ~= "mothership" then
                local dx, dy = o.cx - x, o.cy - y
                local d = math.max(1, math.sqrt(dx * dx + dy * dy))
                o.cx, o.cy = o.cx + dx / d * S.tidal.push[n], o.cy + dy / d * S.tidal.push[n]
                o.x, o.y = o.cx - o.w / 2, o.cy - o.h / 2
                if n >= 3 then Marks.ink(state, o, S.tidal.ink) end
            end
        end
    end
    n = tier(state, "nettle_burst")                 -- nettles on fish that left the glow
    local cf = CardFx.state(state)
    if n > 0 then
        for o in pairs(cf.inGlow) do
            if not inside[o] and not o.dead then o.nettleT, o.nettleTick = S.nettle.carry[n], 1 end
        end
    end
    cf.inGlow = inside
end

-- Fish a was killed (bite: by a dash bite).
function CardFx.onKill(state, a, bite)
    require("fuse").onKill(state, a, bite)                      -- the fusions
    require("trophyfx").onKill(state, a)                        -- the boss trophies (the Photophore Belt)
    require("statbuffs").onKill(state, a)                       -- Spore-Laden
    -- Mindrot III: a turned fish that dies bursts into 2 spores.
    if tier(state, "mindrot") >= 3 and a.frenzy then CardFx.spores(state, a.cx, a.cy, 2, "mindrot") end
    -- Seeded (Spore 4): a turned fish that dies bursts into 3 spores.
    if a.frenzy and require("traits").rank(state, "SPORE", 4) then
        CardFx.spores(state, a.cx, a.cy, require("crestfx").num(state, "SPORE", 4, "seeded", 3), "rank:SPORE")
    end
    -- Rending Teeth III: a bleeding fish that dies adds 2 more to your chain.
    if tier(state, "rending_teeth") >= 3 and a.bleed then state.chain = (state.chain or 0) + 2 end
    -- Thrashing Jaw III: fish the Jaw's strikes (a gorge's bursts) kill add
    -- 2 more each.
    if tier(state, "thrashing_jaw") >= 3
       and (state.dmgSrc == "jaw" or (state.dmgSrc == "burst" and state.burstGorge)) then
        state.chain = (state.chain or 0) + CardFx.T.thrash.chain
    end
    CardFx.finsKill(state, a, bite)
    CardFx.gillsKill(state, a)
    CardFx.eyesKill(state, a)
    CardFx.bellyKill(state, a, bite)
    CardFx.hideKill(state, a, bite)
    CardFx.heartKill(state, a)
    CardFx.crestKill(state, a)
    require("cardfx2").onKill(state, a, bite)                  -- the expansion's
end

-- The Jaw struck at (x, y) with radius r (kind "jaw", or "gorge": a gorging
-- burst). Not for Thrashing Jaw's echoes.
function CardFx.onJawStrike(state, x, y, r, kind)
    local T, A = CardFx.T, api()
    -- Gastric Jaw: fish out to twice the reach corrode 3 stacks (5 from II);
    -- III leaves an acid pool for 3 s.
    local n = tier(state, "gastric_jaw")
    if n > 0 then
        local reach = r * T.gastric.reach
        for _, o in ipairs(state.aliens) do
            if not o.dead and A.isSolid(o) then
                local dx, dy = o.cx - x, o.cy - y
                if dx * dx + dy * dy <= reach * reach then Marks.corrode(state, o, T.gastric.stacks[n]) end
            end
        end
        if n >= 3 and state.trait and state.trait.pools then
            local p = state.trait.pools
            p[#p + 1] = { x = x, y = y, r = r, t = T.gastric.pool, life = T.gastric.pool, dps = T.gastric.dps,
                acid = true, kind = "acid", src = "gastric_jaw" }
        end
        A.emit(state, "caustic", x, y, { radius = reach })
    end
    -- Jaw Volley: 6 spores (9 from II); III: a spore's kill hatches another.
    n = tier(state, "jaw_volley")
    if n > 0 then CardFx.spores(state, x, y, T.volley.n[n], "jaw_volley", n >= 3) end
    -- Cold Light III: the strike arcs to the 4 nearest fish.
    n = tier(state, "cold_light")
    if n >= 3 then
        local skip = {}
        for _ = 1, T.cold.arcs do
            local o = A.nearestFish(state, x, y, T.cold.arcR, skip)
            if not o then break end
            skip[o] = true
            as(state, "cold_light", function()
                A.damageFish(state, o, T.cold.arc * state.stats.damage * A.damageMul(state))
            end)
            A.emit(state, "arc", x, y, { tx = o.cx, ty = o.cy })
        end
    end
end

-- The Fins (card-set.md section 5): what your dash does or leaves. Every
-- card works for every creature; the Eel's burst counts as part of its
-- dash. Numbers by tier; estimates.
CardFx.F = {
    barbed    = { stacks = { 3, 5, 5 }, leap = 2, leapR = 300 },
    wake      = { time = { 2, 3, 3 }, r = 20, every = 40, dps = 0.5 },
    decoy     = { delay = 1, para = { 1, 1.5, 1.5 }, flashes = { 1, 1, 2 }, r = 110 },
    charged   = { rest = 2, r = { 100, 140, 140 }, para = 1, arcs = 3, arcR = 300, arc = 0.5 },
    puff      = { n = { 3, 5, 5 } },
    roe       = { r = { 60, 80, 80 }, dmg = 1, spores = 3, life = 6 },
    ink       = { r = { 120, 170, 170 }, time = 2 },
    slip      = { back = { 0.5, 0.75, 0.75 }, r = 120, ink = 2, cloud = 60, cloudLife = 2 },
    razor     = { reach = { 40, 55, 55 }, back = 0.25 },
    barracuda = { bites = { 3, 2, 2 }, chain = 2 },
    pearl     = { hit = { 1, 1.3, 1.3 }, deepshell = { 1.3, 1.6, 1.6 }, every = 36, r = 16, time = 2 },
    quill     = { n = { 4, 6, 6 }, swallowR = 14 },
}

-- The share of a dash refund a creature gets: the Tiger's are worth half
-- (the owner, 2026-12-05: "Tiger is way too easy to become untouchable
-- on"). Every route that gives dash back takes it: this, traits.lua
-- Traits.refundDash (Barracuda Fang), cardfx2.lua X.wholeDash (Escape
-- Reflex, Tidal Heart). The share is the creature's (creatures.lua
-- refundShare), which its cards' lines read too (cards.lua REFUND_LINES).
function CardFx.refundShare(state)
    local c = state.creatureId and require("creatures").DEFS[state.creatureId]
    return (c and c.refundShare) or 1
end

-- Give back frac of a dash: the regrowing charge nearest done jumps ahead
-- (as a boss bite's half dash does: game.lua dashBite). (The Tiger's: half.)
-- quiet: no "refund" event (a graze has its own cue: game.lua Game.grazed).
function CardFx.refundDash(state, frac, x, y, quiet)
    local regen = state.dashRegen
    if not regen or #regen == 0 then return end
    frac = frac * CardFx.refundShare(state)
    -- (the charges regrow together: the shared wait is shorter for all)
    for k, left in ipairs(regen) do regen[k] = math.max(0, left - state.stats.dashCooldown * frac) end
    if not quiet then api().emit(state, "refund", x, y) end
end

local function eachWithin(state, x, y, r, fn)
    local A = api()
    for _, o in ipairs(state.aliens) do
        if not o.dead and A.isSolid(o) then
            local dx, dy = o.cx - x, o.cy - y
            if dx * dx + dy * dy <= r * r then fn(o) end
        end
    end
end

-- The spread (W65, the owner, 2026-12-07: a dash bite kills any fish
-- outright, so "bite cards that mark the bitten fish spread onto fish near
-- the kill"): a rider that marked the bitten fish (poison, corrode, bleed,
-- a lure, a turn, a bite's extra hit) marks every fish within SPREAD px of
-- the kill instead. A champion or a boss part lives through the bite and
-- takes the mark itself.
CardFx.SPREAD = 120
-- The fish a bite's mark lands on: a, when it lives through the bite (kills
-- false); else every solid, living fish within r (SPREAD) of it, a aside.
function CardFx.biteTargets(state, a, kills, r)
    if not kills then return { a } end
    local out = {}
    near(state, a, r or CardFx.SPREAD, function(o) out[#out + 1] = o end)
    return out
end

-- Barbed Fins: a fish your dash bites (or the Eel's dash bursts) gains
-- poison; III's leaps to the 2 fish nearest it. kills: the bite kills a
-- outright (game.lua dashBite, W65): the marks spread (CardFx.biteTargets).
local barbedBit
function CardFx.dashBit(state, a, kills)
    require("cardfx2").dashBit(state, a, kills)                 -- the expansion's Fins
    barbedBit(state, a, kills)
end

-- Your dash bit boss part a (game.lua biteBoss; the Eel's burst on a part:
-- partOnHit), before the bite: the riders, what of them a boss can take (the
-- owner's pick, 2026-12-07): their damage, venom, corrode and bleed. The
-- expansion's Fins and Vengeful Hide run as on a fish (cardfx2.lua dashBit:
-- its executes, Killing Beat and Apex Predator, refuse a part; Spawning Run
-- III turns no part); Barbed Fins poisons the part (III leaps to fish).
function CardFx.partBit(state, a)
    require("cardfx2").dashBit(state, a)
    if not a.dead then barbedBit(state, a) end
end

barbedBit = function(state, a, kills)
    local n = tier(state, "barbed_fins")
    if n == 0 then return end
    local F = CardFx.F.barbed
    local skip = { [a] = true }
    for _, o in ipairs(CardFx.biteTargets(state, a, kills)) do
        Marks.poison(state, o, F.stacks[n])
        skip[o] = true
    end
    if n >= 3 then                                            -- (and on, past a kill's spread)
        for _ = 1, F.leap do
            local o = api().nearestFish(state, a.cx, a.cy, F.leapR, skip)
            if not o then break end
            skip[o] = true
            Marks.poison(state, o, F.stacks[n])
        end
    end
end

-- Razor Fins: how far past the creature its dash bites (0 without it).
function CardFx.razorReach(state)
    local n = tier(state, "razor_fins")
    return n > 0 and CardFx.F.razor.reach[n] or 0
end

-- Pearl Gullet: the shells' hit (the Deepshell reads its own numbers).
function CardFx.pearlHit(state)
    local n = Cards.tier(state.items, "pearl_gullet")
    if n == 0 then return 1 end
    local P = CardFx.F.pearl
    return (state.creatureId == "deepshell" and P.deepshell or P.hit)[n]
end

-- A dash began at (x, y) (traits.lua onDash, after the arsenal's): Glow
-- Decoy's decoy, Roe Drop's sac (both kept by the arsenal: arsenal.lua),
-- Spore Puff's spores, Ink Gland III's ink; Charged Fins checks the rest.
function CardFx.onDash(state, x, y)
    require("cardfx2").onDash(state, x, y)                      -- the expansion's Fins
    local F = CardFx.F
    local cf = CardFx.state(state)
    cf.slipped, cf.cued = false, false
    cf.ambushBoss = true                                       -- (Ambush on a boss: the first hit after a dash)
    -- Charged Fins: a dash made 2 s after the last is rested; it flashes
    -- where it ends.
    local now = state.run and state.run.time or 0
    cf.charged = tier(state, "charged_fins") > 0 and (not cf.lastDash or now - cf.lastDash >= F.charged.rest)
    cf.lastDash = now
    local S = state.arsenal
    local n = tier(state, "glow_decoy")
    if n > 0 and S then
        S.decoys[#S.decoys + 1] = { x = x, y = y, t = F.decoy.delay, t0 = F.decoy.delay, r = F.decoy.r,
            para = F.decoy.para[n], flashes = F.decoy.flashes[n], lure = true }
    end
    n = tier(state, "roe_drop")
    if n > 0 and S then
        S.mines[#S.mines + 1] = { x = x, y = y, life = F.roe.life, r = F.roe.r[n], dmg = F.roe.dmg,
            src = "roe_drop", roe = true, spores = n >= 3 and F.roe.spores or nil }
    end
    n = tier(state, "spore_puff")
    if n > 0 then CardFx.spores(state, x, y, F.puff.n[n], "spore_puff", false, n >= 3) end
end

-- A dash ended at (x, y), from (fx, fy) (arsenal.lua onDashEnd): Acid
-- Wake's acid along it; a rested dash's flash (Charged Fins).
function CardFx.dashEnd(state, fx, fy, x, y)
    require("cardfx2").dashEnd(state, fx, fy, x, y)            -- the expansion's Fins
    require("fuse").dashEnd(state, fx, fy, x, y)               -- Razor Wake (a fusion)
    local gn = tier(state, "ink_gland")                         -- Ink Gland: a cloud where the dash ends too
    if gn > 0 then
        local G = require("ink").GLAND
        require("ink").cloud(state, x, y, G.r[gn], G.life, gn >= 3 and CardFx.F.ink.time or nil)
    end
    local F, A = CardFx.F, api()
    local cf = CardFx.state(state)
    local n = tier(state, "acid_wake")
    local pools = state.trait and state.trait.pools
    if n > 0 and pools then
        local dx, dy = x - fx, y - fy
        local k = math.floor(math.sqrt(dx * dx + dy * dy) / F.wake.every) + 1
        for i = 0, k - 1 do
            local u = k == 1 and 1 or i / (k - 1)
            pools[#pools + 1] = { x = fx + dx * u, y = fy + dy * u, r = F.wake.r, t = F.wake.time[n],
                life = F.wake.time[n], dps = n >= 3 and F.wake.dps or 0, corrode = 1, acid = true,
                kind = "acid", src = "acid_wake" }
        end
    end
    n = tier(state, "charged_fins")
    if cf.charged and n > 0 then
        cf.charged = false
        local r, skip = F.charged.r[n], {}
        eachWithin(state, x, y, r, function(o) skip[o] = true; Marks.paralyse(state, o, F.charged.para) end)
        A.emit(state, "arsenalburst", x, y, { radius = r, burst = "flash" })
        if n >= 3 then
            for _ = 1, F.charged.arcs do
                local o = A.nearestFish(state, x, y, F.charged.arcR, skip)
                if not o then break end
                skip[o] = true
                Marks.paralyse(state, o, F.charged.para)
                as(state, "charged_fins", function()
                    A.damageFish(state, o, F.charged.arc * state.stats.damage * A.damageMul(state))
                end)
                A.emit(state, "arc", x, y, { tx = o.cx, ty = o.cy })
            end
        end
    end
end

-- Slip Skin: once a dash, a dash through an enemy shot (a slip) gives part
-- of a dash back; III inks fish nearby. (game.lua stepWorld, while dashing.)
function CardFx.slip(state)
    local n = tier(state, "slip_skin")
    local cf = state.cardfx
    if (n == 0 and tier(state, "slipstream") == 0) or (cf and cf.slipped) then return end
    local p, F = state.player, CardFx.F.slip
    for _, b in ipairs(state.bullets) do
        if b.owner == "alien" and overlap(p, b) then
            CardFx.state(state).slipped = true
            local x, y = p.x + p.w / 2, p.y + p.h / 2
            CardFx.slipstream(state)                   -- Slipstream (the Eyes)
            if n > 0 then CardFx.refundDash(state, F.back[n], x, y) end
            if n >= 3 then
                eachWithin(state, x, y, F.r, function(o) Marks.ink(state, o, F.ink) end)
                require("ink").cloud(state, x, y, F.cloud, F.cloudLife)   -- (the owner's Ink rework: a cloud)
            end
            return
        end
    end
end

-- Every hit (CardFx.onHit): the Eel's dash burst carries Barbed Fins; the
-- Deepshell's Pearl Gullet shells corrode what they pass through.
function CardFx.finsHit(state, a, src, glob)
    if not a then return end
    if src == "burst" then CardFx.dashBit(state, a) end
    if glob and glob.shell and state.creatureId == "deepshell" and tier(state, "pearl_gullet") > 0 then
        Marks.corrode(state, a, 1)
    end
end

-- A fish killed (CardFx.onKill): Razor Fins III and Barracuda Fang III on
-- dash-bite kills.
function CardFx.finsKill(state, a, bite)
    if not bite then return end
    if tier(state, "razor_fins") >= 3 then CardFx.refundDash(state, CardFx.F.razor.back, a.cx, a.cy) end
    if tier(state, "barracuda_fang") >= 3 then state.chain = (state.chain or 0) + CardFx.F.barracuda.chain end
end

-- Each tick: Pearl Gullet III's shells leave a line of acid; Charged Fins'
-- cue once the dash is rested again.
function CardFx.finsTick(state, dt)
    local P = CardFx.F.pearl
    local pools = state.trait and state.trait.pools
    if pools and tier(state, "pearl_gullet") >= 3 then
        for _, b in ipairs(state.bullets) do
            if b.shell and b.owner == "player" then
                local x, y = b.x + b.w / 2, b.y + b.h / 2
                if not b.lineX or (x - b.lineX) ^ 2 + (y - b.lineY) ^ 2 >= P.every * P.every then
                    b.lineX, b.lineY = x, y
                    pools[#pools + 1] = { x = x, y = y, r = P.r, t = P.time, life = P.time, dps = 0, corrode = 1,
                        acid = true, kind = "acid", src = "pearl_gullet" }
                end
            end
        end
    end
    local cf = state.cardfx
    if cf and cf.lastDash and not cf.cued and tier(state, "charged_fins") > 0 then
        if (state.run and state.run.time or 0) - cf.lastDash >= CardFx.F.charged.rest then
            cf.cued = true
            local x, y = api().playerCenter(state)
            api().emit(state, "refund", x, y)              -- (a stand-in cue: the rested dash)
        end
    end
end

-- The Gills (card-set.md section 6): what circles or surrounds you. Every
-- card works for every creature; orbiters keep R3 (at most 1.0 a bite, a
-- slow re-bite on each fish). Numbers by tier; estimates.
CardFx.G = {
    cells   = { r = { 60, 80, 80 }, every = 1, spillR = 200 },
    halo    = { n = { 1, 2, 2 }, at = 4, para = 1 },
    remora  = { every = { 0.8, 0.6, 0.6 }, corrode = 2 },
    bubbles = { n = { 3, 4, 4 }, r = 64, spin = 2.6, hit = 10, stacks = 2, regrow = 2, splash = 40 },
    lures   = { n = { 2, 3, 3 } },
    bait    = { n = { 3, 4, 4 }, reach = 120, every = 1, time = 0.4 },
    pilot   = { every = { 3, 2, 2 }, crackR = 150 },
    shards  = { n = { 2, 3, 3 }, splinter = 0.75, range = 400 },
    veil    = { r = { 100, 140, 140 }, slow = 0.5, ink = 0.5 },
    twin    = { every = { 3, 2, 2 }, near = 80, side = 56, back = 16, hit = 12, burstR = 100, ink = 2, reform = 2 },
    tendril = { n = { 1, 1, 1 }, bleedDps = 0.4 },
    pack    = { every = { 3, 2, 2 } },
}

-- Shadow Twin: where a fish's shot aimed at you goes instead (one in three,
-- one in two from II): at the ink double. (game.lua fireAlien.)
function CardFx.aimAt(state, tx, ty)
    tx, ty = require("cardfx2").aimAt(state, tx, ty)             -- Smoke Body (the expansion's Crest)
    local gh = state.cardfx and state.cardfx.ghost
    if gh and tx then                                   -- Cuttle Ghost (the Hide): every aimed shot
        local px, py = api().playerCenter(state)
        if (tx - px) ^ 2 + (ty - py) ^ 2 <= CardFx.G.twin.near ^ 2 then return gh.x, gh.y end
    end
    local n = tier(state, "shadow_twin")
    local cf = state.cardfx
    local tw = cf and cf.twin
    if n == 0 or not tx or not tw or tw.gone then return tx, ty end
    local G = CardFx.G.twin
    local px, py = api().playerCenter(state)
    if (tx - px) ^ 2 + (ty - py) ^ 2 > G.near * G.near then return tx, ty end
    cf.twinShots = (cf.twinShots or 0) + 1
    if cf.twinShots % G.every[n] == 0 then return tw.x, tw.y end
    return tx, ty
end

-- You cracked (a shield layer lost: CardFx.crackCards): Pilot Fish III
-- swallows every shot within 150 px of it, each loading a shell.
function CardFx.pilotCrack(state)
    if tier(state, "pilot_fish") < 3 then return end
    local pf = state.familiars and state.familiars.pilot
    if not pf then return end
    local A = api()
    local n = A.clearShots(state, pf.x, pf.y, CardFx.G.pilot.crackR) or 0
    for _ = 1, math.min(n, 6) do A.addShell(state, pf.x, pf.y) end
    A.emit(state, "pilotblock", pf.x, pf.y)
end

-- A fish killed (CardFx.onKill): Stinging Cells III spills a poisoned
-- fish's stacks onto the nearest; Lantern Bulb III's lure kills burst into
-- a spore.
function CardFx.gillsKill(state, a)
    local G = CardFx.G
    local n = tier(state, "stinging_cells")
    if n >= 3 and (a.venomStacks or 0) > 0 then
        local px, py = api().playerCenter(state)
        local r = G.cells.r[n]
        if (a.cx - px) ^ 2 + (a.cy - py) ^ 2 <= r * r then
            local o = api().nearestFish(state, a.cx, a.cy, G.cells.spillR, { [a] = true })
            if o then Marks.poison(state, o, a.venomStacks) end
        end
    end
    if tier(state, "lantern_bulb") >= 3 and state.lureKill then
        CardFx.spores(state, a.cx, a.cy, 1, "lantern_bulb")
    end
end

-- Each tick: Stinging Cells' stacks, the Acid Bubbles, the Ink Veil, the
-- Shadow Twin.
function CardFx.gillsTick(state, dt)
    local G, A = CardFx.G, api()
    local cf = CardFx.state(state)
    local px, py = A.playerCenter(state)
    -- Stinging Cells: a poison stack a second on fish around you.
    local n = tier(state, "stinging_cells")
    if n > 0 then
        cf.cellsT = (cf.cellsT or 0) + dt
        if cf.cellsT >= G.cells.every then
            cf.cellsT = cf.cellsT - G.cells.every
            eachWithin(state, px, py, G.cells.r[n], function(o) Marks.poison(state, o, 1) end)
        end
    end
    -- Acid Bubbles: each pops on a fish (corroding it) and regrows.
    n = tier(state, "acid_bubbles")
    if n > 0 then
        local B, S = G.bubbles, state.arsenal
        cf.bubbles = cf.bubbles or {}
        cf.bubbleSpin = (cf.bubbleSpin or 0) + dt * B.spin
        local count = B.n[n]
        for j = 1, count do
            local bub = cf.bubbles[j] or { t = 0 }
            cf.bubbles[j] = bub
            bub.t = math.max(0, bub.t - dt)
            local ang = cf.bubbleSpin + 2 * math.pi * (j - 1) / count
            bub.x, bub.y = px + math.cos(ang) * B.r, py + math.sin(ang) * B.r
            if bub.t <= 0 then
                for _, o in ipairs(state.aliens) do
                    if not o.dead and A.isSolid(o) then
                        local reach = B.hit + math.max(o.w, o.h) / 2
                        if (o.cx - bub.x) ^ 2 + (o.cy - bub.y) ^ 2 <= reach * reach then
                            Marks.corrode(state, o, B.stacks)
                            if n >= 3 then
                                eachWithin(state, o.cx, o.cy, B.splash, function(q)
                                    if q ~= o then Marks.corrode(state, q, B.stacks) end
                                end)
                            end
                            A.emit(state, "caustic", bub.x, bub.y, { radius = n >= 3 and B.splash or 16, bubble = true })
                            bub.t = B.regrow
                            break
                        end
                    end
                end
                if bub.t <= 0 and S and S.orbit then
                    S.orbit[#S.orbit + 1] = { x = bub.x, y = bub.y, kind = "bubble", ang = ang }
                end
            end
        end
        for j = #cf.bubbles, count + 1, -1 do cf.bubbles[j] = nil end
    else
        cf.bubbles = nil
    end
    -- Ink Veil: an enemy shot crossing the ring slows to half, once.
    n = tier(state, "ink_veil")
    if n > 0 then
        local r = G.veil.r[n]
        cf.veil = r
        for _, b in ipairs(state.bullets) do
            if b.owner == "alien" and not b.veiled then
                local dx, dy = b.x + b.w / 2 - px, b.y + b.h / 2 - py
                if dx * dx + dy * dy <= r * r then
                    b.veiled = true
                    b.vx, b.vy = (b.vx or 0) * G.veil.slow, (b.vy or 0) * G.veil.slow
                end
            end
        end
        if n >= 3 then eachWithin(state, px, py, r, function(o) Marks.ink(state, o, G.veil.ink) end) end
    else
        cf.veil = nil
    end
    -- Shadow Twin: an ink double a step behind (the side away from your
    -- swim); III's bursts when a shot hits it, inking fish, and reforms.
    n = tier(state, "shadow_twin")
    if n > 0 then
        local W = G.twin
        local tw = cf.twin or { x = px - W.side, y = py + W.back, side = -1 }
        cf.twin = tw
        local vx = state.preyVX or 0
        if vx > 20 then tw.side = -1 elseif vx < -20 then tw.side = 1 end
        local k = math.min(1, dt * 6)
        tw.x = tw.x + (px + tw.side * W.side - tw.x) * k
        tw.y = tw.y + (py + W.back - tw.y) * k
        if tw.gone then
            tw.gone = tw.gone - dt
            if tw.gone <= 0 then tw.gone = nil end
        elseif n >= 3 then
            local bullets = state.bullets
            for i = #bullets, 1, -1 do
                local b = bullets[i]
                if b.owner == "alien" and (b.x + b.w / 2 - tw.x) ^ 2 + (b.y + b.h / 2 - tw.y) ^ 2 <= W.hit * W.hit then
                    table.remove(bullets, i)
                    eachWithin(state, tw.x, tw.y, W.burstR, function(o) Marks.ink(state, o, W.ink) end)
                    A.emit(state, "ink", tw.x, tw.y, { radius = W.burstR, twin = true })
                    tw.gone = W.reform
                    break
                end
            end
        end
    else
        cf.twin = nil
    end
end

-- The Eyes (card-set.md section 7): payoffs and stances. A payoff (one a
-- family) multiplies; a stance adds to the general sum (the damage law).
-- Per-stack ramps are 10% a stack (the owner's answer 11). Estimates.
CardFx.E = {
    stonefish = { per = 0.10, cap = 2, passR = 300 },     -- cap: stacks past the usual, from II
    fever     = { per = 0.10, max = { 8, 10, 10 } },       -- poisoned fish counted
    bane      = { mul = { 1.2, 1.4, 1.4 } },
    shock     = { mul = { 1.2, 1.4, 1.4 }, more = 0.5, most = 3 },
    pred      = { chance = { 0.10, 0.15, 0.15 }, arcR = 300 },
    brood     = { mul = { 1.2, 1.4, 1.4 }, every = 1 },
    ambush    = { mul = { 1.2, 1.4, 1.4 }, ink = 1 },
    slip      = { n = { 3, 5, 5 }, mul = 1.3 },
    wounded   = { mul = { 1.2, 1.4, 1.4 }, chain = 0.5 },
    heart     = { n = { 5, 8, 8 } },
    nautilus  = { per = 0.10, above = 50, hp = 10, shell = 10 },   -- (W73: 10% each 10 most health above 50; was each 10 chitin left)
    still     = { dmg = { 1.2, 1.4, 1.4 }, rate = { 1.2, 1.3, 1.3 }, guard = 6 },
}

-- Brood: the damage your spores, hatchlings, little fish and lice deal
-- (Brood Eye). A spore glob says so itself (game.lua sets state.hitGlob).
CardFx.BROOD_SRC = { hatchlings = true, bait_ball = true, carrion_lice = true }
local function broodHit(state)
    local g = state.hitGlob
    return (g and g.spore) or (not g and CardFx.BROOD_SRC[state.dmgSrc]) or false
end

-- Whether the run can cause what a card requires (cards.lua requires:
-- poison, paralyse, corrode, brood): the creature's own (provides), or a
-- live card grown whose text causes it and does not itself need it.
local CAUSE_WORDS = { poison = { "poison" }, paralyse = { "paralys" }, corrode = { "corrod", "acid" },
    brood = { "spore", "hatchling", "little fish", "lice" } }
local PROVIDES_KEY = { poison = "venom", paralyse = "freeze" }
local CAUSE_BUFF = { poison = "venomous", corrode = "acidic",        -- (stat buffs that cause it: statbuffs.lua)
    paralyse = "crackling", brood = "sporeladen" }
function CardFx.canCause(state, what, provides)
    if not what then return true end
    local key = PROVIDES_KEY[what]
    if key and provides and provides[key] then return true end
    local buff = CAUSE_BUFF[what]
    if buff and ((state.statBuffs or {})[buff] or 0) > 0 then return true end   -- (Venomous, Acidic, Crackling, Spore-Laden)
    if what == "poison" and require("statbuffs").poisonChance(state) > 0 then return true end   -- (the common Venom cards' chance)
    for id, n in pairs(state.items or {}) do
        local d = Cards.live(id) and Cards.DEFS[id]
        if d and n > 0 and d.requires ~= what then
            local text = require("pool").text(id, state.creatureId, math.min(n, 3), true):lower()
            for _, w in ipairs(CAUSE_WORDS[what] or {}) do
                if text:find(w, 1, true) then return true end
            end
        end
    end
    return false
end

-- What fish a makes your hit on it worth, from the new Eyes payoffs
-- (traits.lua hitMul): Stonefish Gaze, Brood Eye. Brood Eye III and
-- Wounded Prey III remember the hit for the fish's death.
function CardFx.hitMul(state, a)
    local E, m = CardFx.E, CardFx.stillingHit(state, a)     -- (Stilling Light: the Crest)
    if a.maxHp and (a.hp < a.maxHp * require("traits").WOUNDED or a.bleed) then a.wasWounded = true end
    if tier(state, "stonefish_gaze") > 0 and a.venom then m = m * (1 + E.stonefish.per * (a.venomStacks or 1)) end
    local n = tier(state, "brood_eye")
    if n > 0 then
        a.broodHit = broodHit(state) and true or nil
        if a.broodHit then m = m * E.brood.mul[n] end
    end
    return m * require("cardfx2").hitMul(state, a)            -- the expansion's payoffs
end

-- How much you hit harder now, from the new Eyes (traits.lua damageMul):
-- Nautilus Eye, 10% for each 10 most health above 50 (III: a loaded shell
-- counts as 10). W73, the owner's pick, 2026-12-08: "damage per 10 max
-- health above 50" (it read the chitin left, which stays broken since W70).
function CardFx.damageMul(state)
    local n = tier(state, "nautilus_eye")
    if n == 0 then return 1 end
    local E = CardFx.E.nautilus
    local over = math.max(0, require("health").hpMax(state) - E.above)
    if n >= 3 then over = over + E.shell * require("cardfx2").shellsLoaded(state) end   -- (W74: a primed gorge or pulse counts)
    return 1 + E.per * math.floor((over + 1e-6) / 10)
end

-- The general sum's share from the new Eyes stances (arsenal.lua
-- attackBonus): Fever Sight, 10% a poisoned fish (counted each tick).
function CardFx.attackBonus(state)
    local more = require("cardfx2").attackBonus(state)         -- the expansion's stances
    local n = tier(state, "fever_sight")
    if n == 0 then return more end
    local cf = state.cardfx
    return more + CardFx.E.fever.per * math.min(CardFx.E.fever.max[n], cf and cf.fevered or 0)
end

-- Stonefish Gaze II: your poison stacks 2 higher (game.lua's cap).
function CardFx.venomCap(state)
    return require("cardfx2").venomCap(state)                     -- Blight (the expansion's Crest)
        + (tier(state, "stonefish_gaze") >= 2 and CardFx.E.stonefish.cap or 0)
        + (tier(state, "pestilence") >= 2 and CardFx.K.pestilence.cap or 0)      -- Pestilence II (the Crest)
end

-- Predator's Eye III: a triple hit arcs to the nearest fish (next tick: not
-- inside the hit that made it).
function CardFx.critArc(state, a)
    if tier(state, "predators_eye") < 3 then return end
    local cf = CardFx.state(state)
    cf.critArcs = cf.critArcs or {}
    cf.critArcs[#cf.critArcs + 1] = a
end

-- Your dash bit a boss: Heart of the Eaten III fills its charges.
function CardFx.bossBite(state)
    if tier(state, "heart_of_the_eaten") >= 3 and state.trait then
        state.trait.heart = CardFx.E.heart.n[3]
    end
end

-- What a boss part takes from its corrode (game.lua hitBoss): Giant's Bane
-- III's, a stack a hit, and Acidic's (statbuffs.lua; game.lua markPart).
function CardFx.partHit(state, part)
    local m = Marks.corrodeMul(part)
    if tier(state, "giants_bane") >= 3 then Marks.corrode(state, part, 1) end
    return m
end

-- Whether boss b is stunned (its channel broken, a parry: bosskit.lua). A
-- boss is never paralysed; the payoffs on paralysed fish read a stunned boss.
local function stunned(b) return (b.stunned or 0) > 0 end
CardFx.bossStunned = stunned

-- The "hits on X take more" payoffs on boss part a (game.lua hitBoss, a hit
-- that is not quiet; the owner's pick, 2026-12-07: they count a boss part).
-- Each condition, read for a part:
--   Predator's Eye    the triple hit rolls as on a fish; III's arc runs from
--                     the part to the nearest fish
--   Wounded Prey      the part or the whole boss below 75% health, or the
--                     part bleeding
--   Killer's Eye      the part or the whole boss below a third
--   Shock Reflex      the boss stunned (a boss is never paralysed)
--   Paralysing Light  (Light 4) the boss stunned
--   Stilling Light    the first hit on a stunned boss, once a stun
--   Ambush            your first hit on the boss after each dash
--   Stonefish Gaze    the part's venom stacks
--   Far Sight         the part 300 px or more from you
--   Brood Eye         a hit by your brood, as on a fish
-- (Giant's Bane and corrode: Traits.bossHitMul, CardFx.partHit.)
function CardFx.partHitMul(state, b, a)
    if not state.items then return 1 end
    local AT, E, X = require("arsenal").T, CardFx.E, require("cardfx2")
    local XE = X.EYES
    local m = 1
    local held = stunned(b)
    local whole = require("boss").healthFraction(b)
    local n = tier(state, "shock_reflex")
    if n > 0 and held then m = m * AT.shock_reflex.mul[n] end
    if held then m = m * require("traits").paraTaken(state) end                  -- Paralysing Light (Light 4)
    n = tier(state, "stilling_light")
    if n > 0 and held and not b.stilled then
        b.stilled = true
        m = m * CardFx.K.stilling.mul[n]
    elseif not held then
        b.stilled = nil
    end
    n = tier(state, "wounded_prey")
    if (a.hp < a.max * require("traits").WOUNDED) or whole < require("traits").WOUNDED or a.bleed then a.wasWounded = true end
    if n > 0 and (a.hp < a.max * AT.wounded_prey.below or whole < AT.wounded_prey.below or a.bleed) then
        m = m * AT.wounded_prey.mul[n]
        a.wasWounded = true
    end
    n = tier(state, "killers_eye")
    if n > 0 and (a.hp < a.max * XE.killer.below or whole < XE.killer.below) then
        m = m * XE.killer.mul[n]
        a.killerMarked = true
    end
    n = tier(state, "ambush")
    local cf = CardFx.state(state)
    if n > 0 and cf.ambushBoss then
        cf.ambushBoss = false
        m = m * AT.ambush.mul[n]
    end
    if tier(state, "stonefish_gaze") > 0 and a.venom then m = m * (1 + E.stonefish.per * (a.venomStacks or 1)) end
    n = tier(state, "far_sight")
    if n > 0 and state.player then
        local px, py = api().playerCenter(state)
        if (a.cx - px) ^ 2 + (a.cy - py) ^ 2 >= XE.far.dist * XE.far.dist then m = m * XE.far.mul[n] end
    end
    n = tier(state, "brood_eye")
    if n > 0 then
        a.broodHit = broodHit(state) and true or nil
        if a.broodHit then m = m * E.brood.mul[n] end
    end
    n = tier(state, "predators_eye")
    if n > 0 and state.rng:random() < AT.predators_eye.chance[n] then
        m = m * AT.predators_eye.mul
        api().emit(state, "crit", a.cx, a.cy)
        CardFx.critArc(state, a)                                                  -- III arcs (to a fish)
    end
    return m
end

-- The cards' own marks on boss part a when your attack hits it (game.lua
-- markPart; the owner's pick, 2026-12-07: venom, corrode and bleed stick to a
-- part; paralysis, ink, turn and slow stay off). The rest of CardFx.onHit
-- (arcs, splashes, counters, spreads) stays with fish. src and glob: as
-- CardFx.onHit's.
function CardFx.partOnHit(state, a, dmg, src, glob)
    if not state.items or a.dead then return end
    local T = CardFx.T
    if src == "burst" then CardFx.partBit(state, a) end                    -- the Eel's burst is its dash (finsHit)
    if a.dead then return end
    if glob and glob.corrode then Marks.corrode(state, a, glob.corrode) end   -- Remora III
    if src == "attack" and tier(state, "skewer") >= 3 then Marks.corrode(state, a, 1) end   -- Skewer III
    if src == "attack" and tier(state, "pierce") >= 3 then Marks.corrode(state, a, 1) end   -- Barbed Spines III
    if glob and glob.shell and state.creatureId == "deepshell" and tier(state, "pearl_gullet") > 0 then
        Marks.corrode(state, a, 1)                                         -- Pearl Gullet
    end
    local n = tier(state, "venom_glands")
    if n > 0 then
        Marks.poison(state, a, 1)
        a.venom = math.max(a.venom or 0, T.venom.time[n])
    end
    n = tier(state, "caustic_spit")
    if n > 0 then Marks.corrode(state, a, 1, T.caustic.time[n]) end
    n = tier(state, "nettle_burst")
    if n > 0 and state.creatureId ~= "anglerfish" then Marks.poison(state, a, 1) end
    n = tier(state, "fever_sight")
    if n >= 3 and (CardFx.state(state).fevered or 0) >= CardFx.E.fever.max[n] then Marks.poison(state, a, 1) end
    if glob and glob.shell and state.duos and state.duos.pearl_lance then Marks.corrode(state, a, 1) end   -- Pearl Lance
    require("cardfx2").partOnHit(state, a, dmg, src, glob)                 -- the expansion's
end

-- Still Water III: while you keep still, the next shot to hit you is
-- swallowed (6 s between). True when it was (game.lua hurtPlayer).
function CardFx.guard(state)
    if require("cardfx2").guard(state) then return true end    -- Sea Turtle (the expansion's Gills)
    if tier(state, "still_water") < 3 then return false end
    local t = state.trait
    local Tr = require("traits")
    if not (t and (t.still or 0) >= Tr.STILL_AFTER) then return false end
    local cf = CardFx.state(state)
    local now = state.run and state.run.time or 0
    if cf.guardAt and now < cf.guardAt then return false end
    cf.guardAt = now + CardFx.E.still.guard
    local x, y = api().playerCenter(state)
    api().emit(state, "absorb", x, y, { charges = state.shellCharges or 0 })
    return true
end

-- Every hit (CardFx.onHit): Shock Reflex III holds a paralysed fish longer;
-- Ambush III inks on a first hit; Fever Sight III poisons at its cap.
function CardFx.eyesHit(state, a, src)
    if not a or a.dead then return end
    local E = CardFx.E
    if tier(state, "shock_reflex") >= 3 and (a.para or 0) > 0 then
        a.para = math.min(E.shock.most, a.para + E.shock.more)
    end
    if tier(state, "ambush") >= 3 and a.ambushFirst then
        a.ambushFirst = nil
        Marks.ink(state, a, E.ambush.ink)
    end
    local n = tier(state, "fever_sight")
    if n >= 3 and state.cardfx and (state.cardfx.fevered or 0) >= E.fever.max[n] then Marks.poison(state, a, 1) end
end

-- A fish killed (CardFx.onKill): Stonefish Gaze III passes its stacks on;
-- Brood Eye III's brood kill hatches a spore (once a second); Wounded Prey
-- III keeps the chain alive longer.
function CardFx.eyesKill(state, a)
    local E, A = CardFx.E, api()
    if tier(state, "stonefish_gaze") >= 3 and (a.venomStacks or 0) > 0 then
        local o = A.nearestFish(state, a.cx, a.cy, E.stonefish.passR, { [a] = true })
        if o then Marks.poison(state, o, a.venomStacks) end
    end
    if tier(state, "brood_eye") >= 3 and a.broodHit then
        local cf = CardFx.state(state)
        local now = state.run and state.run.time or 0
        if not cf.broodAt or now - cf.broodAt >= E.brood.every then
            cf.broodAt = now
            CardFx.spores(state, a.cx, a.cy, 1, "brood_eye")
        end
    end
    if tier(state, "wounded_prey") >= 3 and a.wasWounded then
        state.chainTimer = (state.chainTimer or 0) + E.wounded.chain
    end
end

-- Each tick: Fever Sight's count; Predator's Eye III's arcs; the corrode
-- on boss parts (Giant's Bane III) wearing off.
function CardFx.eyesTick(state, dt)
    local cf = CardFx.state(state)
    if tier(state, "fever_sight") > 0 then
        local n = 0
        for _, o in ipairs(state.aliens) do if o.venom and not o.dead then n = n + 1 end end
        -- A poisoned boss part counts as one fish a venom stack (the owner's
        -- pick, 2026-12-07: a part counts as N fish).
        for _, part in ipairs((state.boss and state.boss.list) or {}) do
            if part.venom and not part.dead then n = n + (part.venomStacks or 1) end
        end
        cf.fevered = n
    end
    if cf.critArcs and #cf.critArcs > 0 then
        local A, list = api(), cf.critArcs
        cf.critArcs = {}
        for _, a in ipairs(list) do
            local o = A.nearestFish(state, a.cx, a.cy, CardFx.E.pred.arcR, { [a] = true })
            if o then
                as(state, "predators_eye", function()
                    A.damageFish(state, o, state.stats.damage * A.damageMul(state))
                end)
                A.emit(state, "arc", a.cx, a.cy, { tx = o.cx, ty = o.cy })
            end
        end
    end
    local b = state.boss
    if b and b.parts then
        for _, part in pairs(b.parts) do
            if (part.corrodeT or 0) > 0 then
                part.corrodeT = part.corrodeT - dt
                if part.corrodeT <= 0 then part.corrodeT, part.corrodeStacks = nil, nil end
            end
        end
    end
end

-- A slip (a dash through an enemy shot: CardFx.slip): Slipstream's charges.
function CardFx.slipstream(state)
    local n = tier(state, "slipstream")
    if n == 0 then return end
    local S = state.arsenal
    if S then S.slip, S.slipT = CardFx.E.slip.n[n], math.huge end
end

-- The Belly (card-set.md section 8): what kills and eating do. On-kill
-- area keeps R2 (at most 1.0 a hit at tier I). Estimates.
CardFx.B = {
    tide     = { r = { 70, 105, 105 }, stacks = 2, long = 8 },      -- long: III's poison time (twice the usual 4 s)
    bloom    = { r = { 110, 130, 130 }, dmg = { 1, 1, 1 }, stacks = 4 },
    bloat    = { time = { 2, 3, 3 }, r = 40, dps = 0.5 },
    storm    = { every = { 12, 9, 9 }, r = 150, para = 1, dmg = 1, arcs = 4, arcR = 400 },
    cysts    = { chance = { 0.15, 0.2, 0.2 }, spores = 3 },
    lice     = { n = { 2, 3, 3 } },
    gut      = { after = 1, r = { 100, 140, 140 }, ink = 2, cloud = 50, cloudLife = 2 },
    bladder  = { every = { 20, 15, 15 }, safe = 1, r = 140, ink = 2, cloud = 70, cloudLife = 3 },
    scent    = { chain = { 5, 4, 4 }, dmg = { 1, 1, 1 }, bleed = 0.4 },
    frenzy   = { meat = { 1, 2, 2 }, step = 0.03, cap = 0.30, time = 2 },
    shrapnel = { n = { 3, 4, 4 } },
    leech    = { meat = { 40, 30, 30 } },
}

-- A fish killed (CardFx.onKill): the Belly's own.
function CardFx.bellyKill(state, a, bite)
    local B, A = CardFx.B, api()
    local cf = CardFx.state(state)
    local now = state.run and state.run.time or 0
    -- Red Tide Vial: a poisoned fish's death poisons those near it, 2 stacks
    -- (III's last twice as long).
    local n = tier(state, "red_tide_vial")
    if n > 0 and a.venom then
        eachWithin(state, a.cx, a.cy, B.tide.r[n], function(o)
            Marks.poison(state, o, B.tide.stacks)
            if n >= 3 then o.venom = math.max(o.venom or 0, B.tide.long) end
        end)
    end
    -- Acid Bloat: a corroded fish leaves an acid pool.
    n = tier(state, "acid_bloat")
    local pools = state.trait and state.trait.pools
    if n > 0 and (a.corrodeT or 0) > 0 and pools then
        pools[#pools + 1] = { x = a.cx, y = a.cy, r = B.bloat.r, t = B.bloat.time[n], life = B.bloat.time[n],
            dps = n >= 3 and B.bloat.dps or 0, corrode = 1, acid = true, kind = "acid", src = "acid_bloat" }
    end
    -- Storm Gut: every 12th kill (9th from II), a storm (next tick).
    n = tier(state, "storm_gut")
    if n > 0 then
        cf.stormKills = (cf.stormKills or 0) + 1
        if cf.stormKills >= B.storm.every[n] then cf.stormKills, cf.stormDue = 0, true end
    end
    -- Rupture Cysts: a kill may rupture (traits.lua bursts it next tick; it
    -- can chain).
    n = tier(state, "rupture_cysts")
    if n > 0 and state.trait and state.rng:random() < B.cysts.chance[n] then
        local r = state.trait.ruptures
        r[#r + 1] = { x = a.cx, y = a.cy }
    end
    -- Carrion Lice III: a louse's kill hatches a spore (whose own kills
    -- release no lice: no runaway chain).
    if tier(state, "carrion_lice") >= 3 and state.liceKill then
        local before = #state.bullets
        CardFx.spores(state, a.cx, a.cy, 1, "carrion_lice")
        for i = before + 1, #state.bullets do state.bullets[i].fromLice = true end
    end
    -- Ink Gut: a kill within 1 s of a dash inks the fish near it (III wipes
    -- shots too).
    n = tier(state, "ink_gut")
    if n > 0 and cf.lastDash and now - cf.lastDash <= B.gut.after then
        eachWithin(state, a.cx, a.cy, B.gut.r[n], function(o) Marks.ink(state, o, B.gut.ink) end)
        if n >= 3 then require("ink").cloud(state, a.cx, a.cy, B.gut.cloud, B.gut.cloudLife) end   -- (was a wipe)
        A.emit(state, "ink", a.cx, a.cy, { radius = B.gut.r[n] })
    end
    -- Ink Bladder: every 20 kills (15 from II) you vanish in ink.
    n = tier(state, "ink_bladder")
    if n > 0 then
        cf.bladderKills = (cf.bladderKills or 0) + 1
        if cf.bladderKills >= B.bladder.every[n] then
            cf.bladderKills = 0
            local p = state.player
            local px, py = A.playerCenter(state)
            p.invulnerable = math.max(p.invulnerable or 0, B.bladder.safe)
            require("ink").cloud(state, px, py, B.bladder.cloud, B.bladder.cloudLife)   -- (was a wipe)
            if n >= 3 then eachWithin(state, px, py, B.bladder.r, function(o) Marks.ink(state, o, B.bladder.ink) end) end
            if state.arsenal then state.arsenal.cloak = B.bladder.safe end     -- (drawn as the ink cloak)
            A.emit(state, "cloak", px, py, { radius = B.bladder.r })
        end
    end
    -- Blood Meal: a wounded fish you kill drops more meat.
    n = tier(state, "feeding_frenzy")
    if n > 0 and a.wasWounded then
        for _ = 1, B.frenzy.meat[n] do A.spawnMeat(state, a.cx, a.cy, a.type) end
    end
end

-- Far Sight III (the owner's rework of Ink, 2026-12-04: "ink runs to the
-- back" as a card's upgrade): a hit that inked fish a runs its ink on to
-- the RUN.n fish behind it, farther from you, within RUN.r of it and RUN.cone
-- of your line to it: fish you did not hit, which live to fire on their
-- school. (Run on, they set off nothing more: not hits.)
CardFx.RUN = { n = 2, r = 120, cone = math.rad(30) }
function CardFx.runBack(state, a)
    if tier(state, "far_sight") < 3 or (a.inkT or 0) <= 0 then return end
    if a.inkAt ~= ((state.run and state.run.time) or 0) then return end      -- (inked by this hit)
    local R, px, py = CardFx.RUN, api().playerCenter(state)
    local dx, dy = a.cx - px, a.cy - py
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 1 then return end
    local ux, uy = dx / d, dy / d
    local picks = {}
    for _, o in ipairs(state.aliens) do
        if o ~= a and not o.dead and (o.inkT or 0) <= 0 then
            local ox, oy = o.cx - a.cx, o.cy - a.cy
            local od = math.sqrt(ox * ox + oy * oy)
            if od > 0 and od <= R.r and (ox * ux + oy * uy) / od >= math.cos(R.cone) then
                picks[#picks + 1] = { o = o, d = od }
            end
        end
    end
    table.sort(picks, function(p, q) return p.d < q.d end)
    for i = 1, math.min(R.n, #picks) do Marks.ink(state, picks[i].o, a.inkT) end
    if #picks > 0 then api().emit(state, "ink", a.cx, a.cy, { radius = R.r }) end
end

-- Shots wiped at (x, y) within r, next tick: a kill can come in the middle
-- of game.lua's loop over the shots, and taking shots out of the list then
-- breaks it (the crash sweep found it: Ink Gut III, Ink Bladder).
function CardFx.clearLater(state, x, y, r)
    local cf = CardFx.state(state)
    cf.clears = cf.clears or {}
    cf.clears[#cf.clears + 1] = { x = x, y = y, r = r }
end

-- Meat was eaten (traits.lua onEat): Blood Meal III's tempo, 3% a
-- piece for 2 s, to 30%.
function CardFx.onEat(state, n)
    require("cardfx2").onEat(state, n)                          -- the expansion's Belly
    if tier(state, "feeding_frenzy") < 3 or not state.trait then return end
    local F, t = CardFx.B.frenzy, state.trait
    t.hunger = math.min(F.cap, (t.hunger or 0) + F.step * n)
    t.hungerT = F.time
end

-- Each tick: Storm Gut's storm, when one is due.
function CardFx.bellyTick(state, dt)
    local cf = state.cardfx
    if cf and cf.clears and #cf.clears > 0 then
        local list = cf.clears
        cf.clears = {}
        for _, c in ipairs(list) do api().clearShots(state, c.x, c.y, c.r) end
    end
    if not (cf and cf.stormDue) then return end
    cf.stormDue = false
    local n = tier(state, "storm_gut")
    if n == 0 then return end
    local B, A = CardFx.B.storm, api()
    local px, py = A.playerCenter(state)
    local hit, skip = state.stats.damage * B.dmg * A.damageMul(state), {}
    eachWithin(state, px, py, B.r, function(o) skip[o] = true; Marks.paralyse(state, o, B.para) end)
    as(state, "storm_gut", function()
        A.hurtAround(state, px, py, B.r, hit)
        if n >= 3 then
            for _ = 1, B.arcs do
                local o = A.nearestFish(state, px, py, B.arcR, skip)
                if not o then break end
                skip[o] = true
                Marks.paralyse(state, o, B.para)
                A.damageFish(state, o, hit)
                A.emit(state, "arc", px, py, { tx = o.cx, ty = o.cy })
            end
        end
    end)
    A.emit(state, "arsenalburst", px, py, { radius = B.r, burst = "flash" })
end

-- The Hide (card-set.md section 9): what happens when chitin cracks. Every
-- family's crack; every card works for every creature. Estimates.
CardFx.H = {
    toxic   = { r = 200, stacks = { 4, 6, 6 }, again = 2 },
    fevered = { mul = { 2, 2, 2 }, bare = 3, time = { 4, 6, 6 } },
    caustic = { r = 200, stacks = { 3, 5, 5 }, poolR = 60, pool = 4 },
    static  = { r = 220, para = { 1.5, 2, 2 }, again = 2 },
    brood   = { n = { 3, 4, 4 }, more = 3, again = 2 },
    husk    = { delay = 1, n = { 6, 9, 9 }, again = 2 },
    inksac  = { safe = { 1, 1.5, 1.5 }, inkR = 250, ink = 2, cloud = 80, cloudLife = 3 },
    ghost   = { time = { 2, 3, 3 }, burstR = 120, ink = 2 },
    stand   = { mul = { 1.2, 1.4, 1.4 }, tempo = { 1.2, 1.3, 1.3 }, kills = 20 },
    oath    = { r = { 200, 300, 300 }, below = 0.74, refund = 3 },
    spined  = { n = { 8, 12, 12 }, again = 1 },
    bulwark = { share = { 1 / 3, 1 / 3, 0.5 }, least = { 0, 10, 10 } },   -- (W73: of the broken chitin at a clear, at least; was a heal 20/14 s after a crack)
}

-- fn, t seconds from now (a crack's second pulse, its later hatch).
local function later(state, t, fn)
    local cf = CardFx.state(state)
    cf.later = cf.later or {}
    cf.later[#cf.later + 1] = { t = t, fn = fn }
end

-- Fevered Hide: how many stacks one poisoning adds, and for how long
-- (game.lua Game.poison): doubled below full health (W52: it was while a
-- chitin layer was missing), tripled at III below half (it was with none
-- left); II and III's last 6 s.
local function missing(state) return require("health").wounded(state) end
function CardFx.poisonStacks(state)
    local n = tier(state, "fevered_hide")
    if n == 0 or not missing(state) then return 1 end
    if n >= 3 and require("health").low(state) then return CardFx.H.fevered.bare end
    return CardFx.H.fevered.mul[n]
end
function CardFx.poisonTime(state, base)
    local more = require("cardfx2").poisonLonger(state)        -- Lurking Eye III (the expansion)
    local n = tier(state, "fevered_hide")
    if n == 0 or not missing(state) then return base + more end
    return math.max(base, CardFx.H.fevered.time[n]) + more
end

-- Blood Oath: a crack (any hit, W73) keeps your kill chain (game.lua hurtPlayer).
function CardFx.keepsChain(state) return tier(state, "blood_oath") > 0 end

-- Every crack card, at once (a crack).
function CardFx.crackCards(state)
    local H, A = CardFx.H, api()
    local cf = CardFx.state(state)
    local px, py = A.playerCenter(state)
    local now = state.run and state.run.time or 0
    CardFx.pilotCrack(state)                                -- Pilot Fish III (the Gills)
    -- Toxic Hide: poison everything near; III stings the same fish again.
    local n = tier(state, "toxic_hide")
    if n > 0 then
        local hit = {}
        eachWithin(state, px, py, H.toxic.r, function(o) hit[#hit + 1] = o; Marks.poison(state, o, H.toxic.stacks[n]) end)
        A.emit(state, "arsenalburst", px, py, { radius = H.toxic.r, burst = "bloom" })
        if n >= 3 then
            later(state, H.toxic.again, function()
                for _, o in ipairs(hit) do if not o.dead then Marks.poison(state, o, H.toxic.stacks[3]) end end
            end)
        end
    end
    -- Caustic Hide: corrode everything near; III leaves acid where you were.
    n = tier(state, "caustic_hide")
    if n > 0 then
        eachWithin(state, px, py, H.caustic.r, function(o) Marks.corrode(state, o, H.caustic.stacks[n]) end)
        A.emit(state, "caustic", px, py, { radius = H.caustic.r })
        local pools = state.trait and state.trait.pools
        if n >= 3 and pools then
            pools[#pools + 1] = { x = px, y = py, r = H.caustic.poolR, t = H.caustic.pool, life = H.caustic.pool,
                dps = 0, corrode = 1, acid = true, kind = "acid", src = "caustic_hide" }
        end
    end
    -- Static Hide: paralyse everything near; III pulses again.
    n = tier(state, "static_hide")
    if n > 0 then
        local para = H.static.para[n]       -- (its own: n goes on to other cards before the second pulse)
        local function pulse()
            local x, y = A.playerCenter(state)
            eachWithin(state, x, y, H.static.r, function(o) Marks.paralyse(state, o, para) end)
            A.emit(state, "arsenalburst", x, y, { radius = H.static.r, burst = "flash" })
        end
        pulse()
        if n >= 3 then later(state, H.static.again, pulse) end
    end
    -- Brood Hide: hatchlings; III's 3 more later.
    n = tier(state, "brood_hide")
    if n > 0 then
        local Ar = require("arsenal")
        for _ = 1, H.brood.n[n] do Ar.addHatchling(state, px, py) end
        if n >= 3 then
            later(state, H.brood.again, function()
                local x, y = A.playerCenter(state)
                for _ = 1, H.brood.more do Ar.addHatchling(state, x, y) end
            end)
        end
    end
    -- Husk Pod: your husk stays, and bursts into spores (III twice).
    n = tier(state, "husk_pod")
    if n > 0 then
        cf.husks = cf.husks or {}
        cf.husks[#cf.husks + 1] = { x = px, y = py, t = H.husk.delay, wait = H.husk.delay, n = H.husk.n[n], bursts = n >= 3 and 2 or 1 }
    end
    -- Ink Sac III: ink the fish around, and a cloud where you cracked.
    if tier(state, "evasive") >= 3 then
        eachWithin(state, px, py, H.inksac.inkR, function(o) Marks.ink(state, o, H.inksac.ink) end)
        A.emit(state, "ink", px, py, { radius = H.inksac.inkR })
        require("ink").cloud(state, px, py, H.inksac.cloud, H.inksac.cloudLife)
    end
    -- Cuttle Ghost: an ink double where you were draws every aimed shot.
    n = tier(state, "cuttle_ghost")
    if n > 0 then cf.ghost = { x = px, y = py, t = H.ghost.time[n], burst = n >= 3 } end
    -- Blood Oath: every fish near is wounded (below 3/4 health); III's bite
    -- kills refund your dash for 3 s.
    n = tier(state, "blood_oath")
    if n > 0 then
        eachWithin(state, px, py, H.oath.r[n], function(o)
            if o.maxHp and o.hp > o.maxHp * H.oath.below then
                local hp0 = o.hp
                o.hp = o.maxHp * H.oath.below
                A.credit(state, "blood_oath", hp0 - o.hp)
            end
            o.wasWounded = true
        end)
        A.emit(state, "arsenalburst", px, py, { radius = H.oath.r[n], burst = "scent" })
        if n >= 3 then cf.oathUntil = now + H.oath.refund end
    end
    -- Spined Hide III: 12 more spines a second later (its first ring is the
    -- arsenal's: arsenal.lua onCrack).
    if tier(state, "spined_hide") >= 3 then
        later(state, H.spined.again, function()
            local S = state.arsenal
            if S then S.ring = S.ring + H.spined.n[3] end
        end)
    end
end

-- You cracked (traits.lua onCrack): the crack cards.
function CardFx.onCrack(state)
    require("cardfx2").onCrack(state)                           -- the expansion's Hide
    CardFx.coralCrack(state)                           -- Coral Heart (the Heart)
    CardFx.crackCards(state)
end

-- A wave or a boss fight cleared (game.lua): Nacre Bulwark mends a share of
-- the broken chitin, at least its least (W73, the owner's pick, 2026-12-08:
-- "mends a third (I-II) or half (III) of broken chitin at each clear,
-- instead of healing after a crack").
function CardFx.onClear(state)
    local n = tier(state, "nacre_bulwark")
    if n == 0 then return 0 end
    local Health, B = require("health"), CardFx.H.bulwark
    local broken = Health.broken(state)
    if broken <= 1e-9 then return 0 end
    local amount = math.min(broken, math.max(broken * B.share[n], B.least[n]))
    local mended = api().restore(state, amount, 0)
    return mended or 0
end

-- A fish killed (CardFx.onKill): Last Stand III's heal (below half health,
-- W52: it was a layer with none left); Blood Oath III's refund.
function CardFx.hideKill(state, a, bite)
    local cf = CardFx.state(state)
    local Health = require("health")
    if tier(state, "last_stand") >= 3 and Health.lastStand(state) and cf.standWave ~= state.wave then
        cf.standKills = (cf.standKills or 0) + 1
        if cf.standKills >= CardFx.H.stand.kills then
            cf.standKills, cf.standWave = 0, state.wave
            api().heal(state, Health.of(state, Health.HEAL))
        end
    end
    if bite and cf.oathUntil and (state.run and state.run.time or 0) <= cf.oathUntil then
        CardFx.refundDash(state, 1, a.cx, a.cy)
    end
end

-- Each tick: the crack cards' later pulses, the husks, the ghost.
function CardFx.hideTick(state, dt)
    local cf = state.cardfx
    if not cf then return end
    local A = api()
    if cf.later and #cf.later > 0 then
        local due, keep = {}, {}
        for _, e in ipairs(cf.later) do
            e.t = e.t - dt
            if e.t <= 0 then due[#due + 1] = e else keep[#keep + 1] = e end
        end
        cf.later = keep
        for _, e in ipairs(due) do e.fn() end
    end
    if cf.husks then
        for i = #cf.husks, 1, -1 do
            local h = cf.husks[i]
            h.t = h.t - dt
            if h.t <= 0 then
                CardFx.spores(state, h.x, h.y, h.n, "husk_pod")
                h.bursts = h.bursts - 1
                if h.bursts > 0 then h.t, h.wait = CardFx.H.husk.again, CardFx.H.husk.again else table.remove(cf.husks, i) end
            end
        end
    end
    local g = cf.ghost
    if g then
        g.t = g.t - dt
        if g.t <= 0 then
            if g.burst then
                eachWithin(state, g.x, g.y, CardFx.H.ghost.burstR, function(o) Marks.ink(state, o, CardFx.H.ghost.ink) end)
                A.emit(state, "ink", g.x, g.y, { radius = CardFx.H.ghost.burstR })
            end
            cf.ghost = nil
        end
    end
end

-- The Heart (card-set.md section 10): one big pulse every few seconds.
-- Pulses keep R2: an area pulse hits for at most 1.0 at tier I, and gains
-- rhythm at II. Estimates.
-- (W80; the owner, 2026-12-08: every Heart card's pulse comes twice as often,
-- here, in arsenal.lua T and in cardfx2.lua X.HEART; "They're not powerful
-- enough for how late in the game they come.")
CardFx.P = {
    anemone  = { life = { 8, 12, 12 }, dmg = { 1, 1, 1 }, grow = 2 },
    squid    = { every = { 6, 5, 5 }, safe = { 2, 2, 2 }, ink = 2 },
    vent     = { every = { 4, 3, 3 }, dps = 1, corrode = 5 },        -- dps x its 1 s life: 1.0 an eruption
    rain     = { every = { 5, 4, 4 }, r = 110, stacks = 3, dmg = 1, poolR = 70, pool = 3 },
    flare    = { every = { 3, 2.5, 2.5 }, dmg = { 1, 1, 1 }, para = 0.5 },
    leviathan = { every = { 5, 4, 4 } },
    hatchery = { every = 7.5, n = { 2, 3, 3 }, split = 2 },
    storm    = { every = { 2, 1.5, 1.5 }, n = 8, again = 3 },
    maelstrom = { every = { 5, 5, 5 }, life = { 3, 4, 4 }, grind = 1, ink = 1 },   -- grind: 1.0 over its life
    beat     = { every = { 3, 2.5, 2.5 }, window = 0.75, mul = 3, burst = 3 },   -- (burst: a kill's, x your damage: W65; window 1 -> 0.75 s, the owner, 2026-12-08)
    reef     = { every = { 5, 4, 4 }, shells = 6 },
    coral    = { every = { 10, 8, 8 }, spines = 8 },
}

-- A card's own clock (the new Heart cards'): true when it comes round.
local function every(state, key, period, dt)
    local cf = CardFx.state(state)
    cf.clocks = cf.clocks or {}
    cf.clocks[key] = (cf.clocks[key] or period) - dt
    if cf.clocks[key] <= 0 then
        cf.clocks[key] = period
        return true
    end
    return false
end

-- Pounding Heart: a dash bite in the beat's window (P.beat.window) hits three times as hard
-- (game.lua dashBite, fish and boss parts).
function CardFx.beatMul(state)
    local cf = state.cardfx
    if tier(state, "pounding_heart") == 0 or not (cf and cf.beatUntil) then return 1 end
    return (state.run and state.run.time or 0) <= cf.beatUntil and CardFx.P.beat.mul or 1
end
-- A dash bite killed a fish at (x, y) in the beat (W65: game.lua dashBite):
-- the triple bite a fish no longer needs bursts, hitting every fish within
-- CardFx.SPREAD px for a bite's damage (P.beat.burst x your damage).
function CardFx.beatBurst(state, a, x, y)
    if CardFx.beatMul(state) == 1 then return end
    local A = api()
    local dmg = state.stats.damage * CardFx.P.beat.burst * A.damageMul(state)
    local list = {}
    near(state, { cx = x, cy = y }, CardFx.SPREAD, function(o) if o ~= a then list[#list + 1] = o end end)
    local prev = state.plain
    state.plain = true                                         -- (the burst's kills set off nothing more)
    as(state, "pounding_heart", function()
        for _, o in ipairs(list) do A.damageFish(state, o, dmg) end
    end)
    state.plain = prev
    A.emit(state, "arsenalburst", x, y, { radius = CardFx.SPREAD, burst = "scent" })
end
-- A dash bite landed in the beat: III gives the dash back (once a beat).
function CardFx.beatBit(state, x, y)
    local cf = state.cardfx
    if tier(state, "pounding_heart") < 3 or CardFx.beatMul(state) == 1 or cf.beatPaid then return end
    cf.beatPaid = true
    CardFx.refundDash(state, 1, x, y)
end

-- A fish killed (CardFx.onKill): Anemone Seed III grows its anemones;
-- Spore Storm III counts a ring's kills.
function CardFx.heartKill(state, a)
    local P = CardFx.P
    local S = state.arsenal
    if tier(state, "anemone") >= 3 and S and S.anemones then
        local r = require("arsenal").T.anemone.r
        for _, an in ipairs(S.anemones) do
            if (a.cx - an.x) ^ 2 + (a.cy - an.y) ^ 2 <= r * r then an.life = an.life + P.anemone.grow end
        end
    end
    local g = state.hitGlob
    if tier(state, "spore_storm") >= 3 and g and g.ring then
        local cf = CardFx.state(state)
        cf.ringKills = cf.ringKills or {}
        cf.ringKills[g.ring] = (cf.ringKills[g.ring] or 0) + 1
        if cf.ringKills[g.ring] == P.storm.again then CardFx.sporeRing(state) end   -- another, at once
    end
end

-- Spore Storm: a ring of 8 spores out of you, tagged with its ring.
function CardFx.sporeRing(state)
    local cf = CardFx.state(state)
    cf.rings = cf.rings or {}
    cf.ringN = (cf.ringN or 0) + 1
    local x, y = api().playerCenter(state)
    local before = #state.bullets
    CardFx.spores(state, x, y, CardFx.P.storm.n, "spore_storm")
    for i = before + 1, #state.bullets do state.bullets[i].ring = cf.ringN end
end

-- A crack (CardFx.onCrack): the coral layer is the one that goes (a spare
-- layer taking the hit: game.lua hurtPlayer's state.spareTook); III throws
-- spines.
function CardFx.coralCrack(state)
    local cf = state.cardfx
    if not (cf and cf.coral and state.spareTook) then return end
    cf.coral = nil
    if tier(state, "coral_heart") >= 3 and state.arsenal then
        state.arsenal.ring = state.arsenal.ring + CardFx.P.coral.spines
    end
end

-- Each tick: the new Heart cards' clocks (Acid Rain, Hatchery, Spore
-- Storm, Pounding Heart, Coral Heart).
function CardFx.heartTick(state, dt)
    local P, A = CardFx.P, api()
    local px, py = A.playerCenter(state)
    local now = state.run and state.run.time or 0
    -- Acid Rain on the thickest school.
    local n = tier(state, "acid_rain")
    if n > 0 and every(state, "acid_rain", P.rain.every[n], dt) then
        local c = require("arsenal").thickest(state, px, py, P.rain.r)
        if c then
            local x, y = c.cx, c.cy
            eachWithin(state, x, y, P.rain.r, function(o) Marks.corrode(state, o, P.rain.stacks) end)
            as(state, "acid_rain", function()
                A.hurtAround(state, x, y, P.rain.r, P.rain.dmg * state.stats.damage * A.damageMul(state))
            end)
            local pools = state.trait and state.trait.pools
            if n >= 3 and pools then
                pools[#pools + 1] = { x = x, y = y, r = P.rain.poolR, t = P.rain.pool, life = P.rain.pool,
                    dps = 0, corrode = 1, acid = true, kind = "acid", src = "acid_rain" }
            end
            A.emit(state, "caustic", x, y, { radius = P.rain.r })
        end
    end
    -- Hatchery: hatchlings on a clock (not each wave).
    n = tier(state, "hatchlings")
    if n > 0 and Cards.live("hatchlings") and every(state, "hatchery", P.hatchery.every, dt) then
        local Ar = require("arsenal")
        for k = 1, P.hatchery.n[n] do Ar.addHatchling(state, px + (k - 2) * 12, py - 10) end
    end
    -- Spore Storm: a ring of spores.
    n = tier(state, "spore_storm")
    if n > 0 and every(state, "spore_storm", P.storm.every[n], dt) then CardFx.sporeRing(state) end
    -- Pounding Heart: the beat.
    n = tier(state, "pounding_heart")
    if n > 0 and every(state, "pounding_heart", P.beat.every[n], dt) then
        local cf = CardFx.state(state)
        cf.beatUntil, cf.beatPaid = now + P.beat.window, false
        A.emit(state, "beat", px, py)
    end
    -- Coral Heart: a coral layer over you, one at a time: a spare layer
    -- over the chitin that takes a hit whole (health.lua).
    n = tier(state, "coral_heart")
    local cf = state.cardfx
    if n > 0 and not (cf and cf.coral) and every(state, "coral_heart", P.coral.every[n], dt) then
        CardFx.state(state).coral = true
        state.spare = (state.spare or 0) + 1
        A.emit(state, "shieldup", px, py, { spare = state.spare })
    end
end

-- The Crest (card-set.md section 11): keystones that change a rule. One a
-- run, from a boss's spoils (pool.lua). Estimates.
CardFx.K = {
    pestilence = { cap = 2, passR = 300 },
    skewer     = { share = { 0.5, 0.8, 0.8 } },
    stilling   = { mul = { 2, 3, 3 }, para = 1 },
    thrall     = { chance = { 0.10, 0.15, 0.15 } },
    undertow   = { r = { 70, 85, 85 }, every = { 0.6, 0.45, 0.45 }, ink = 2 },
    jaw        = { every = { 12, 9, 9 }, chain = 2 },
    hunger     = { sooner = 1.25, layerEvery = 25 },            -- sooner: the meat steps come a fifth sooner
    meat       = { cost = { 15, 10, 10 }, clear = 120 },
    thorn      = { above = { 0.75, 0.5, 0.5 }, spines = 6, spine = 0.75 },   -- (W73: shares of the most health; was 20/10 chitin)
    twin       = { maws = { 2, 2, 3 }, cheaper = 0.5 },
}

-- Pestilence: poison never wears off (game.lua tickStatus); II stacks 2
-- higher (with Stonefish Gaze's: CardFx.venomCap).
function CardFx.endlessPoison(state) return tier(state, "pestilence") > 0 end

-- Skewer: the splash's share of the hit (game.lua splashAcid), or nil.
function CardFx.skewerShare(state)
    local n = tier(state, "skewer")
    return n > 0 and CardFx.K.skewer.share[n] or nil
end

-- Stilling Light: a paralysed fish stays so until you hit it (game.lua's
-- paralysis timer stands still).
function CardFx.stills(state) return tier(state, "stilling_light") > 0 end

-- Endless Hunger: the chain never times out (game.lua stepWorld); II's
-- meat steps come a fifth sooner (the chain counted 25% longer).
function CardFx.endlessChain(state) return tier(state, "endless_hunger") > 0 end
function CardFx.chainSteps(state, chain)
    if tier(state, "endless_hunger") >= 2 then return chain * CardFx.K.hunger.sooner end
    return chain
end

-- Thornback: whether a fish that rams you dies without hurting you (game.lua
-- stepWorld's ram check), while your health is above K.thorn.above[n] of the
-- most (W73, the owner's pick, 2026-12-08: "rams die while you're above half
-- health"; it read the chitin, which stays broken since W70); III throws
-- spines from it.
function CardFx.thornback(state, a)
    local n = tier(state, "thornback")
    local H = require("health")
    if n == 0 or (state.hp or H.hpMax(state)) <= H.hpMax(state) * CardFx.K.thorn.above[n] + 1e-9 then return false end
    if n >= 3 then
        local A, K = api(), CardFx.K.thorn
        local speed = state.stats.bulletSpeed
        for k = 1, K.spines do
            local ang = (k / K.spines) * 2 * math.pi
            local g = A.addGlob(state, a.cx, a.cy, math.sin(ang) * speed, -math.cos(ang) * speed, "spread", K.spine)
            g.src = "thornback"
            if g.mods then g.mods.eggs = nil end
        end
    end
    return true
end

-- Twin Maws: how many Maw cards the body holds (body.lua capacity), and
-- what a Maw card's upgrade costs (shop.lua: half from II).
function CardFx.maws(state)
    local n = tier(state, "twin_cannons")
    return n > 0 and CardFx.K.twin.maws[n] or nil
end
function CardFx.upgradeMul(state, id)
    if tier(state, "twin_cannons") >= 2 and require("body").slot(id) == "MAW" then return CardFx.K.twin.cheaper end
    return 1
end

-- Stilling Light's hit (CardFx.hitMul): it frees a held fish and hits
-- double (triple from II); III paralyses the fish nearest it.
local function stillingHit(state, a)
    local n = tier(state, "stilling_light")
    if n == 0 or (a.para or 0) <= 0 or a.boss then return 1 end
    a.para = nil
    if n >= 3 then
        local o = api().nearestFish(state, a.cx, a.cy, 300, { [a] = true })
        if o then Marks.paralyse(state, o, CardFx.K.stilling.para) end
    end
    return CardFx.K.stilling.mul[n]
end
CardFx.stillingHit = stillingHit

-- A fish killed (CardFx.onKill): Pestilence III passes its stacks on;
-- Living Jaw III's kills add to the chain; Endless Hunger III regrows a
-- layer every 25 kills in one chain.
function CardFx.crestKill(state, a)
    local K, A = CardFx.K, api()
    if tier(state, "pestilence") >= 3 and (a.venomStacks or 0) > 0 then
        local o = A.nearestFish(state, a.cx, a.cy, K.pestilence.passR, { [a] = true })
        if o then Marks.poison(state, o, a.venomStacks) end
    end
    if tier(state, "living_jaw") >= 3 and state.livingJawKill then
        state.chain = (state.chain or 0) + K.jaw.chain
    end
    if tier(state, "endless_hunger") >= 3 and (state.chain or 0) > 0 and state.chain % K.hunger.layerEvery == 0
       and require("health").wounded(state) then
        A.heal(state, require("health").of(state, require("health").HEAL))
    end
end

return CardFx
