-- Reef Reaper -- the new cards' behaviours (the card set, phase D: cards.lua,
-- marks.lua; research/card-set.md, local). Pure Lua: no LOVE calls.
--
-- Every hook reads live cards only (cards.lua LIVE), so a part's behaviours
-- wake when it goes live; until then the old cards (traits.lua, arsenal.lua,
-- items.lua, upgrades.lua) stay in charge. Hooks, called by game.lua:
--   onKill(state, a, bite)      a fish killed (after the old cards' onKill)
--   onHit(state, a, dmg, src)  every hit of your attack on a fish: globs,
--       shells and the harpoon ("attack"), shot types ("shot"), each tick of
--       the Anglerfish's glow ("aura"), the Eel's dash burst ("burst"). The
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
    mindrot = { every = { 4, 3, 3 }, medusa = 2 },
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
-- hatches one more (which never hatches again).
function CardFx.spores(state, x, y, n, src, hatch)
    local A = api()
    local speed = state.stats.bulletSpeed * CardFx.SPORE_SPEED
    for k = 1, n do
        local ang = (k / n) * 2 * math.pi
        local g = A.addGlob(state, x, y, math.sin(ang) * speed, -math.cos(ang) * speed, "spread", CardFx.SPORE_DAMAGE)
        g.src = src
        g.mods = g.mods or {}
        g.mods.seek, g.mods.eggs = require("traits").SPORE_SEEK, nil
        g.hatch = hatch or nil
    end
    A.emit(state, "sporemother", x, y)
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
function CardFx.onHit(state, a, dmg, src, glob)
    if glob and glob.hatch and a and a.dead then
        CardFx.spores(state, a.cx, a.cy, 1, glob.src, false)      -- a spore's kill hatches one more
    end
    if not a or a.dead then return end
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
                A.emit(state, "arc", a.cx, a.cy, { x2 = o.cx, y2 = o.cy })
            end
        end
    end
    -- Mindrot: every 4th hit on a fish (3rd from II; every 2nd sting for the
    -- Medusa) turns it on its school.
    n = tier(state, "mindrot")
    if n > 0 and not a.frenzy then
        a.mindHits = (a.mindHits or 0) + 1
        local every = (state.creatureId == "glass_medusa") and T.mindrot.medusa or T.mindrot.every[n]
        if a.mindHits >= every then
            a.mindHits = 0
            if Marks.turn(state, a) and n >= 2 and state.creatureId == "glass_medusa" then
                a.huntKills = 2                     -- the Medusa's II: it hunts until it kills 2
            end
        end
    end
    -- Sepia Spit: hits ink fish (they can't aim at you) for 1.5 s, 2.5 s from
    -- II; III: inked fish swim at half speed too.
    n = tier(state, "sepia_spit")
    if n > 0 then
        Marks.ink(state, a, T.sepia.time[n])
        if n >= 3 then a.slowT = math.max(a.slowT or 0, T.sepia.time[n]) end
    end
end

-- Stat modifiers from live cards (stats.lua format; game.lua applyUpgrades).
function CardFx.mods(state)
    local out = {}
    -- Nacre Throat, the Deepshell's: its shells hit 20% harder (40% from II).
    local n = tier(state, "nacre_throat")
    if n > 0 and state.creatureId == "deepshell" then
        out[#out + 1] = { stat = "shellDamage", mul = CardFx.T.nacre.shellHit[n] }
    end
    return out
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
                if state.creatureId == "harpoon_eel" then
                    if not state.gorgeReady then
                        state.gorgeReady = true
                        A.emit(state, "gorge", x, y)
                    end
                elseif state.creatureId == "anglerfish" then
                    state.widePulse = true
                else
                    A.addShell(state, x, y)
                end
            end
        end
    end
end

local function overlap(e, g)
    return e.x < g.x + g.w and e.x + e.w > g.x and e.y < g.y + g.h and e.y + e.h > g.y
end

-- Each tick, after the old shot pass: what swallows shots. A spitter's globs
-- (the Eel's harpoon); from III, a spitter's shells too.
function CardFx.swallowPass(state)
    local n = tier(state, "nacre_throat")
    if n <= 0 or state.creatureId == "anglerfish" then return end   -- (its glow swallows as it pulses)
    local bullets = state.bullets
    local eaters
    for _, b in ipairs(bullets) do
        if b.owner == "player" and not b.spent then
            local eats
            if state.creatureId == "harpoon_eel" then eats = b.harpoon
            elseif b.shell then eats = n >= 3
            else eats = not b.harpoon end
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
                if overlap(e, g) then
                    gone = true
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
-- for this pulse.
function CardFx.pulse(state, x, y, r)
    local n = tier(state, "nacre_throat")
    if n <= 0 or state.creatureId ~= "anglerfish" then return 1 end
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

-- Fish a was killed (bite: by a dash bite).
function CardFx.onKill(state, a, bite)
    -- Mindrot III: a turned fish that dies bursts into 2 spores.
    if tier(state, "mindrot") >= 3 and a.frenzy then CardFx.spores(state, a.cx, a.cy, 2, "mindrot") end
    -- Rending Teeth III: a bleeding fish that dies adds 2 more to your chain.
    if tier(state, "rending_teeth") >= 3 and a.bleed then state.chain = (state.chain or 0) + 2 end
    -- Thrashing Jaw III: fish the Jaw's strikes (a gorge's bursts) kill add
    -- 2 more each.
    if tier(state, "thrashing_jaw") >= 3
       and (state.dmgSrc == "jaw" or (state.dmgSrc == "burst" and state.burstGorge)) then
        state.chain = (state.chain or 0) + CardFx.T.thrash.chain
    end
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
            A.emit(state, "arc", x, y, { x2 = o.cx, y2 = o.cy })
        end
    end
end

return CardFx
