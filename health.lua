-- Reef Reaper -- the creature's health and its chitin (W52; the owner,
-- 2026-12-07: "have chitin as a damage reduction/armor stat and have health
-- pools instead of the one hit ko"). Pure Lua: no LOVE calls.
--
-- The creature has health (state.hp of stats.hpMax, 50 at the start; W70,
-- the owner, 2026-12-08: "halve the health of creatures at base with that
-- being upgradeable through parts or meta progression with pearls": the
-- Workshop's Deep Blood, once Thick Chitin, and the cards of PART_HP's parts) and, over it, its chitin: a
-- shell bar (state.chitin of stats.chitinMax) that soaks a hit first. Broken
-- chitin stays broken, across waves too (W70: "chitin should stay broken
-- between levels, with a small charge in meat"): the shop mends it for meat
-- (shop.lua Shop.mend), a whale fall mends it (descent.lua) and the Cranial
-- Plate mends a little as a wave begins (trophyfx.lua). A hit's damage is its
-- source's (Health.damageFor: a fish's shot, a ram, a boss's shot or
-- strike), grown with the depth; what the chitin cannot soak comes off the
-- health. At 0 health the Jaw or the Gorge may still rescue it
-- (game.lua hurtPlayer), else the hit is fatal.
--
-- What scales with the most health and what does not (W70): a threshold or a
-- cost is a share of it (LOW, CRITICAL, STAND, the Elastic Gullet, the
-- shrine's price, the shop's heal); a hit is points (DAMAGE). A heal is a
-- share of the most too (W73, the owner's pick, 2026-12-08: "Heals scale
-- with max health"; each share gives at 50 the points it gave before: HEAL,
-- SHARD_HEAL, the Polyp Bud), but for the lifesteal, a share of the damage
-- dealt.
--
-- Spare layers (state.spare): a whole extra layer over the chitin (Coral
-- Heart's coral, Leech Barb III's spare) that takes the next hit whole, as a
-- chitin layer did before this rework.
--
-- A crack: any hit that lands, on a spare layer, the chitin or the health
-- (W73; until then a hit the chitin took some of, which the chitin that no
-- longer regrows made rare). The crack cards (the Hide, Spined Hide, Living
-- Reef ...) go off on it, once a hit.
--
-- Healing (Health.heal): what regrew a chitin layer heals HEAL of the most
-- now (the cards, the skip's reward, Calm Waters; Health.of turns it into
-- points); a chitin shard SHARD_HEAL, and it mends SHARD_MEND chitin; Calm
-- Waters mends the chitin whole too (W73); the shop heals SHOP_HEAL of the
-- most at each visit between waves; meat heals nothing. The Tiger's dash bites heal a share of what they deal
-- (Health.lifesteal).

local Health = {}

Health.LAYER = 10                     -- chitin points one old layer became (the cards' "+N layers", "per layer")
Health.HEAL = 0.40                    -- of the most health, a "regrow a chitin layer" source heals (20 at 50; W73: was 20 points)
Health.SHARD_HEAL = 0.30              -- of the most, a chitin shard eaten heals (the mothership's, a boss's; 15 at 50)
Health.SHARD_MEND = 10                -- chitin a shard mends (W73, the owner's pick, 2026-12-08: "Chitin shards ... mend chitin too")
Health.SHOP_HEAL = 0.30               -- of the most health, healed at each shop between waves
Health.LOW, Health.CRITICAL = 0.5, 0.25   -- shares of the most health: low (Fevered Hide III), critical (the HUD's warning)
-- The HUD's critical warning starts no lower than this many points (W70): a
-- quarter of 50 health is under a fish's shot, and the warning is "about a
-- hit from the end".
Health.CRITICAL_HP = 20
-- The in-run route to more health: every card grown on one of these parts
-- (body.lua) gives that much more of the most (traits.lua mods; lang/en.lua
-- "part.hide.job" says it too). W70 built it on the Belly; W73 moved it to
-- the Hide (the owner's pick, 2026-12-08: "In-run max health comes from the
-- Hide, not the Belly").
Health.PART_HP = { HIDE = 10 }
-- Last Stand's share (the owner's pick, 2026-12-07: a quarter, not half).
Health.STAND = 0.25

-- A hit's damage by its source, before the depth (Health.DEPTH).
--   shot   a fish's shot (or a fish's beam, current, cloud of venom ...)
--   ram    a fish swimming into the creature (a champion's body: CHAMP)
--   boss   a boss's shot; its strike (a part's body, a lunge) is STRIKE,
--          its heaviest moves HEAVY
Health.DAMAGE = { shot = 15, ram = 25, boss = 20, cloud = 12, gape = 30 }
Health.STRIKE = 30
Health.HEAVY = 40
Health.HEAVY_MOVES = { lunge = true, lunge2 = true, charge = true, slam = true, grab = true, engulf = true,
    swallow = true, digest = true, embrace = true, coil = true, knot = true }
-- A champion's (champions.lua; W53, the owner's pick, 2026-12-07: "a
-- champion's pellets and bolts do 20, and its lunge or ring does 35"): its
-- shots CHAMP.shot; its body STRIKE, or CHAMP.strike as it lunges or rings
-- (the cause's move one of CHAMP_STRIKES: Champions.strike).
Health.CHAMP = { shot = 20, strike = 35 }
Health.CHAMP_STRIKES = { lunge = true, coil = true }
-- Fish moves that hit harder or softer than their kind (a sac bursting, a
-- latcher's bite while clung on).
Health.MOVE = { sac = 20, bite = 15, beam = 15, current = 12, eruption = 20 }
-- The depth (waves.lua Waves.sector: the Shallows, the Twilight, the
-- Midnight): a deeper hit is harder, so the chitin soaks less of it.
Health.DEPTH = { 1, 1.2, 1.4 }

-- Invulnerability after a hit: stats.invulnTime (1.0 s at the base) for a
-- hit of IFRAME_FULL or more, shorter for a lighter one, down to IFRAME_MIN
-- of it: a spray of small shots wears the creature down a little at a time
-- rather than being one hit, and a heavy blow still gives room to get clear.
Health.IFRAME_FULL, Health.IFRAME_MIN = 25, 0.6

-- The Tiger (harpoon_eel): its dash bites heal LIFESTEAL of the damage they
-- deal, a point of damage counted as LIFESTEAL_UNIT health against the
-- creature's own damage stat (a bite's share grows with what the bite
-- itself deals, its cards and a gorge, not with every damage buff; the fish
-- and the bosses count their health in their own units). Measured (W52, the
-- lab's beginner yardstick and the bot): at 5 health a point it healed ~300 a
-- run and the bot's Tiger won 10 of 12 runs at Threat 0; at 1, ~70 a run,
-- 4 of 12 (2 of 12 with none).
-- 5% after the owner's pick (2026-12-07: "Lifesteal 5%"; the bot's Tiger
-- became the strongest creature by far at 10%).
Health.LIFESTEAL = 0.05
Health.LIFESTEAL_UNIT = 1
Health.LIFESTEAL_CREATURES = { harpoon_eel = true }
Health.LIFESTEAL_SOURCES = { bite = true, burst = true }   -- (game.lua credit's: the dash bite, the snap and gorge)

local function stats(state) return state.stats or {} end
function Health.hpMax(state) return stats(state).hpMax or require("stats").BASE.hpMax end
-- A share of the most health, in points (a heal: Health.of(state, Health.HEAL)).
function Health.of(state, share) return (share or 0) * Health.hpMax(state) end
function Health.chitinMax(state) return stats(state).chitinMax or 0 end

-- A new run's creature: whole.
function Health.init(state)
    state.hp = Health.hpMax(state)
    state.chitin = Health.chitinMax(state)
    state.spare = 0
    state.hpDebt, state.chitinDebt = nil, nil
end

-- What a hit by cause would take (before the chitin). cause: game.lua's
-- { kind, who, move, champ }.
function Health.damageFor(state, cause)
    cause = cause or {}
    local kind, move = cause.kind or "shot", cause.move
    local d
    if kind == "boss" then
        if cause.shot then
            d = Health.DAMAGE.boss
        elseif move and Health.HEAVY_MOVES[move] then
            d = Health.HEAVY
        else
            d = Health.STRIKE
        end
    else
        d = (move and Health.MOVE[move]) or Health.DAMAGE[kind] or Health.DAMAGE.shot
        if cause.champ then
            if kind == "shot" then
                d = Health.CHAMP.shot
            elseif kind == "ram" then
                d = Health.CHAMP_STRIKES[move or ""] and Health.CHAMP.strike or Health.STRIKE
            end
        end
    end
    local sector = require("waves").sector(state.wave or 1)
    return d * (Health.DEPTH[sector] or Health.DEPTH[#Health.DEPTH])
end

-- The creature takes amount: a spare layer takes it whole, else the chitin
-- soaks what it can and the health the rest.
-- Returns soaked (by the chitin or a spare), hurt (off the health), and
-- spare (true when a spare layer took it).
function Health.take(state, amount)
    if (state.spare or 0) > 0 then
        state.spare = state.spare - 1
        return amount, 0, true
    end
    local chitin = state.chitin or 0
    local soaked = math.min(chitin, amount)
    state.chitin = chitin - soaked
    local hurt = amount - soaked
    state.hp = math.max(0, (state.hp or Health.hpMax(state)) - hurt)
    return soaked, hurt, false
end

-- Heal amount (at most to the most). Returns what it healed.
function Health.heal(state, amount)
    local max = Health.hpMax(state)
    local hp = state.hp or max
    local healed = math.max(0, math.min(max - hp, amount or 0))
    state.hp = hp + healed
    if state.hp >= max - 1e-9 then state.hpDebt = nil end
    return healed
end

-- Grow the most health by amount, mid-run, the new health arriving filled
-- (Bone Feast, W73; its card's mods keep it in the stats when they are
-- rebuilt: cardfx2.lua X.mods).
function Health.grow(state, amount)
    if not (amount and amount > 0) then return 0 end
    local s = state.stats
    if s then s.hpMax = (s.hpMax or Health.hpMax(state)) + amount end
    state.hp = (state.hp or 0) + amount
    return amount
end

-- Broken chitin: how much is missing.
function Health.broken(state) return math.max(0, Health.chitinMax(state) - (state.chitin or 0)) end

-- Mend amount of the broken chitin (all of it with no amount). Returns what
-- it mended.
function Health.mend(state, amount)
    local max = Health.chitinMax(state)
    local c = state.chitin or 0
    local mended = math.max(0, math.min(max - c, amount or math.huge))
    state.chitin = c + mended
    if state.chitin >= max - 1e-9 then state.chitinDebt = nil end
    return mended
end

-- The stats rebuilt (a card grown, moved or sold, a rank, a trophy), before
-- the old ones: what is broken stays broken and what is hurt stays hurt. New
-- chitin and health arrive filled, and what leaves takes its filling with it,
-- so a card moved to the tray and back mends nothing. What there is no room
-- to take away is remembered (chitinDebt, hpDebt); health never drops under 1.
function Health.refit(state, before)
    local function carry(now, owed, was, max, least)
        if was == max then return now, owed end
        local missing = math.max(0, was - now) + (owed or 0)
        local v = math.max(math.min(least, max), max - missing)
        local debt = missing - (max - v)
        return v, (debt > 1e-9) and debt or nil
    end
    if state.chitin then
        state.chitin, state.chitinDebt = carry(state.chitin, state.chitinDebt, before.chitinMax or 0, Health.chitinMax(state), 0)
    end
    if state.hp then
        state.hp, state.hpDebt = carry(state.hp, state.hpDebt, before.hpMax or Health.hpMax(state), Health.hpMax(state), 1)
    end
end

-- The rules the cards read.
function Health.whole(state) return (state.chitin or 0) >= Health.chitinMax(state) - 1e-9 end   -- no chitin missing
function Health.bare(state) return (state.chitin or 0) <= 1e-9 and (state.spare or 0) <= 0 end  -- nothing over the health
function Health.wounded(state) return (state.hp or Health.hpMax(state)) < Health.hpMax(state) - 1e-9 end   -- below full health
function Health.full(state) return not Health.wounded(state) end
function Health.low(state) return (state.hp or Health.hpMax(state)) <= Health.hpMax(state) * Health.LOW + 1e-9 end
function Health.lastStand(state) return (state.hp or Health.hpMax(state)) <= Health.hpMax(state) * Health.STAND + 1e-9 end
-- The chitin counted in old layers (whole LAYERs, a spare one each): the
-- cards that counted layers count these ("per 10 chitin").
function Health.layers(state)
    return math.floor(((state.chitin or 0) + 1e-6) / Health.LAYER) + (state.spare or 0)
end
-- The most chitin grown, in whole LAYERs (no spare): the cards that count
-- the chitin you grow, not what is left of it (W73, the owner's pick,
-- 2026-12-08: Shrapnel Bones III and Ironjaw; it stays broken until mended).
function Health.grownLayers(state)
    return math.floor((Health.chitinMax(state) + 1e-6) / Health.LAYER)
end
-- The share of the most health left, 0..1.
function Health.share(state)
    local max = Health.hpMax(state)
    return (max > 0) and math.max(0, math.min(1, (state.hp or max) / max)) or 0
end

-- A hit's invulnerability, s.
function Health.iframes(state, amount)
    local k = math.max(Health.IFRAME_MIN, math.min(1, (amount or 0) / Health.IFRAME_FULL))
    return (stats(state).invulnTime or 1) * k
end

-- The Tiger's share of dealt (damage a dash bite dealt, src its credit's
-- source): health it heals, 0 for any other creature or source.
function Health.lifestealFor(state, src, dealt)
    if not (Health.LIFESTEAL_CREATURES[state.creatureId or ""] and Health.LIFESTEAL_SOURCES[src or ""]) then return 0 end
    if not (dealt and dealt > 0) then return 0 end
    local per = math.max(1e-6, stats(state).damage or 1)
    return Health.LIFESTEAL * Health.LIFESTEAL_UNIT * dealt / per
end

-- A run saved before this rework (runsave.lua: it kept state.shields, chitin
-- layers, and no health): its health is its layers' share of the hits it
-- could still take (all of them whole: full; none left: a third), its chitin
-- whole. Game.resumeCheckpoint calls this before the stats are rebuilt.
function Health.migrate(state)
    if state.hp ~= nil then return false end
    local s = state.stats or {}
    local most = s.shieldMax or 2
    local left = math.max(0, math.min(most, state.shields or most))
    state.migratedShare = (1 + left) / (1 + most)
    state.shields, state.layersBare = nil, nil
    if state.cardfx then state.cardfx.coral = nil end   -- (a coral layer was a layer over the most: gone)
    return true
end
-- After the stats are rebuilt: the migrated share in health, the chitin whole.
function Health.finishMigrate(state)
    local share = state.migratedShare
    if not share then return end
    state.migratedShare = nil
    state.hp = math.max(1, math.floor(Health.hpMax(state) * share + 0.5))
    state.chitin = Health.chitinMax(state)
    state.spare = state.spare or 0
end

return Health
