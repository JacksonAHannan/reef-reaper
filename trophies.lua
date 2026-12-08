-- Reef Reaper -- boss trophies (W60; the owner's picks, 2026-12-07, on the
-- W58 proposal, research/boss-trophies.md). Pure Lua: no LOVE calls.
--
-- After every boss, three of its trophies are offered and one is taken (in
-- the old graft pick's place, before the spoils). A trophy is a strong,
-- unique passive themed on the boss just beaten, shared by every creature;
-- it needs no slot, counts toward no family, and stays all run. Five a boss:
-- the Lantern Queen's (jelly), the Rift Gulper's (eel) and the Dread
-- Squid's (squid; its pick opens on DIVE DEEPER). In endless a boss met again
-- offers its trophies not yet grown; when fewer than three are left, the row
-- is filled with deepened copies (II) of those already grown, one number
-- each x1.5. Their rules: trophyfx.lua. Every number is an Estimate.

local Trophies = {}

-- [boss kind] = the ids, in the order the proposal lists them.
Trophies.BY_BOSS = {
    jelly = { "barb", "fringe", "mesoglea", "polyp", "rhopalia" },
    eel = { "stomach", "gullet", "hinge", "lure", "plate" },
    squid = { "eye", "belt", "line", "arms", "jet" },
}
Trophies.OFFER = 3                     -- dealt a pick
Trophies.DEEP = 1.5                    -- a deepened copy's number

-- Each trophy: its boss, its numbers (n: the one a deepened copy multiplies
-- by DEEP; the rest fixed) and the art it draws: its own icon and picture,
-- `trophy_<id>` (art/QUEUE.md job 46).
Trophies.DEFS = {
    -- The Lantern Queen
    barb     = { boss = "jelly", n = 3, borrow = "trophy_barb" },        -- venom stacks a dash bite adds
    fringe   = { boss = "jelly", n = 3, borrow = "trophy_fringe" },      -- x your damage, a graze's zap
    mesoglea = { boss = "jelly", n = 0.25, borrow = "trophy_mesoglea" }, -- s more untouchable after a dash
    polyp    = { boss = "jelly", n = 0.48, borrow = "trophy_polyp" },    -- of the most health, healed a wave at most (W73: was 24 points; 24 at 50)
    rhopalia = { boss = "jelly", n = 0.20, borrow = "trophy_rhopalia" }, -- damage while flared (three bites, +20%: the owner, 2026-12-07; W60 built four bites, +30%)
    -- The Rift Gulper
    stomach  = { boss = "eel", n = 30, borrow = "trophy_stomach" },      -- % damage at most (3% a shot)
    gullet   = { boss = "eel", n = 5, borrow = "trophy_gullet" },        -- x the next dash bite
    hinge    = { boss = "eel", n = 3, borrow = "trophy_hinge" },         -- x the primed dash's bite
    lure     = { boss = "eel", n = 0.35, borrow = "trophy_lure" },       -- more from your attacks
    plate    = { boss = "eel", n = 10, borrow = "trophy_plate" },        -- chitin
    -- The Dread Squid
    eye      = { boss = "squid", n = 0.50, borrow = "trophy_eye" },      -- more on the fixed target
    belt     = { boss = "squid", n = 10, borrow = "trophy_belt" },       -- photophores at most
    line     = { boss = "squid", n = 0.20, borrow = "trophy_line" },     -- longer tells
    arms     = { boss = "squid", n = 160, borrow = "trophy_arms" },      -- px the arms reach
    jet      = { boss = "squid", n = 10, borrow = "trophy_jet" },        -- s between jets (deepened: x1/1.5)
}
-- (The jet's number is a wait: a deepened one comes 1.5x as often.)
Trophies.SHORTER = { jet = true }

-- The defs as cards (pool.lua Pool.def falls back here, for the pick
-- screen, the inspect and the icons): "trophy:<id>", and a deepened copy
-- "trophy:<id>:deep". art: `borrow`, through a card's own art if it names a card.
Trophies.CARDS = {}
local function cardArt(card)
    local d = require("cards").DEFS[card]
    return (d and d.art) or card
end
for id, t in pairs(Trophies.DEFS) do
    for _, deep in ipairs({ false, true }) do
        local key = "trophy:" .. id .. (deep and ":deep" or "")
        Trophies.CARDS[key] = { id = key, trophy = id, boss = t.boss, deep = deep or nil, rarity = "trophy",
            art = cardArt(t.borrow) }
    end
end

-- The trophy's own id ("barb") from a card id ("trophy:barb[:deep]"), and
-- whether it is a deepened copy.
function Trophies.parse(cardId)
    local s = tostring(cardId or "")
    local id, deep = s:match("^trophy:([%w_]+)$"), false
    if not id then id, deep = s:match("^trophy:([%w_]+):deep$"), true end
    if not (id and Trophies.DEFS[id]) then return nil end
    return id, deep
end

-- The boss kind whose trophies a beaten boss kind offers: its own, a
-- retired boss its depth's (boss.lua Boss.RETIRED), else by order.
function Trophies.bossOf(kind)
    if Trophies.BY_BOSS[kind] then return kind end
    local Boss = require("boss")
    for depth, list in ipairs(Boss.RETIRED or {}) do
        for _, old in ipairs(list) do if old == kind then return Boss.ORDER[depth] end end
    end
    return nil
end

-- The run's trophies: { [id] = level } (1, or 2 once deepened).
local function grown(state)
    state.trophies = state.trophies or {}
    return state.trophies
end
function Trophies.level(state, id) return (state.trophies and state.trophies[id]) or 0 end
function Trophies.has(state, id) return Trophies.level(state, id) > 0 end

-- Its number at the run's level (nil when not grown, unless level is given).
function Trophies.num(state, id, level)
    local t = Trophies.DEFS[id]
    level = level or Trophies.level(state, id)
    if level <= 0 then return nil end
    if level < 2 then return t.n end
    return Trophies.SHORTER[id] and (t.n / Trophies.DEEP) or (t.n * Trophies.DEEP)
end

-- Its number as its text shows it ({n} in "trophy.<id>.text"): a share as a
-- percentage, a count whole, a multiplier or a time as it is (to 0.01).
Trophies.PERCENT = { rhopalia = true, lure = true, eye = true, line = true, polyp = true }
Trophies.WHOLE = { barb = true, stomach = true, plate = true, belt = true, arms = true }
function Trophies.show(id, n)
    if Trophies.PERCENT[id] then return tostring(math.floor(n * 100 + 0.5)) end
    if Trophies.WHOLE[id] then return tostring(math.floor(n + 0.5)) end
    local s = string.format("%.2f", n):gsub("0+$", ""):gsub("%.$", "")
    return s
end

-- The run's trophies in the order taken (the body screen, the summary).
function Trophies.list(state)
    return (state.run and state.run.trophies) or {}
end

-- What boss kind offers (section 2.5): its trophies not yet grown, dealt
-- OFFER from the draft's rng; when fewer than OFFER are left, the rest of
-- the row its trophies grown once, deepened; nothing left, an empty list.
function Trophies.offers(state, kind, rng)
    local boss = Trophies.bossOf(kind)
    if not boss then return {} end
    local fresh, deepen = {}, {}
    for _, id in ipairs(Trophies.BY_BOSS[boss]) do
        local lv = Trophies.level(state, id)
        if lv == 0 then fresh[#fresh + 1] = "trophy:" .. id
        elseif lv == 1 then deepen[#deepen + 1] = "trophy:" .. id .. ":deep" end
    end
    local function deal(list, n, out)
        local pool = {}
        for i, v in ipairs(list) do pool[i] = v end
        while #out < n and #pool > 0 do
            local k = rng and (math.floor(rng:random() * #pool) + 1) or 1
            out[#out + 1] = table.remove(pool, math.min(#pool, k))
        end
        return out
    end
    local out = deal(fresh, Trophies.OFFER, {})
    return deal(deepen, Trophies.OFFER, out)
end

-- Take card id (a trophy, or its deepened copy). True when taken.
function Trophies.take(state, cardId)
    local id, deep = Trophies.parse(cardId)
    if not id then return false end
    local t = grown(state)
    t[id] = deep and 2 or math.max(1, t[id] or 0)
    if state.run then
        state.run.trophies = state.run.trophies or {}
        state.run.trophies[#state.run.trophies + 1] = cardId
    end
    return true
end

return Trophies
