-- Reef Reaper -- the Workshop: permanent power bought with Pearls between
-- runs ("cores" in the profile and the code). Pure Lua 5.1 / LuaJIT.
--
-- An incremental tree (the owner's decisions, 2026-12-06, after playtest
-- build 12: "one pearl unlocks something and it scales from there";
-- research/workshop-incremental.md). Each creature has its own tree (the
-- user's playtest notes, 2026-11-29), on one currency:
--
--        c1           c2           c3           c4           c5
--   r1  TEETH 1 ──── GLANDS ────── SIG B ─────── SIG C ─────── ASPECT
--         └───────── SIG A                                    (r2)
--   r3  CHITIN 1 ─── FINS ──────── INSTINCT ──┬─ EYE
--         └───────── GUT ───────── NACRE      └─ MOLT         (r4)
--
-- The two roots cost 1 Pearl; a node is revealed once its parent has a level
-- (or it has levels itself: a migrated profile). Stat nodes level without
-- end: level n costs base * growth^(n-1) (TEETH: 1 Pearl, then 90 * 1.30^(n-2)),
-- and each level adds the same step (TEETH x(1 + 0.10n), not 1.10^n: damage
-- in 10% steps), so power grows with the logarithm of the Pearls. Where a
-- stat would break the game a node has a last level (spit rate +100%, swim
-- +30%, meat +100%, 4 layers, 5 rerolls, 2 molts...). The keys (chitin, eye,
-- molt, Deep Store, the aspect) have a price list.
--
-- No prestige any more (the owner, 2026-12-06): an endless tree is never full.
-- A creature's prestiges from before stay, each +PRESTIGE_POWER damage and
-- meat as they were, and open its aspect; the aspect node opens it now.
--
-- Levels live in the profile (save.lua) as tree[creature][id]; unknown ids
-- are ignored, so a renamed or removed item never breaks a save.

local Lang = require("lang")

local Workshop = {}

-- A level no node passes (a damaged save's 1e9 would otherwise make a god).
Workshop.MAX_LEVEL = 500
-- Every old Pearl is worth five now (the income x5, 2026-12-06).
Workshop.PEARL_RATE = 5
-- Every price but a 1-Pearl level, times PRICE (the owner, 2026-12-06: x0.9,
-- so W45's smaller first waves' fewer Pearls still bring the first Threat 0
-- win near run 11, as the design's prices did before them).
Workshop.PRICE = 0.9

local function mul(stat, step) return function(n) return { { stat = stat, mul = 1 + step * n } } end end
local function div(stat, step) return function(n) return { { stat = stat, mul = 1 / (1 + step * n) } } end end
local function add(stat, step) return function(n) return { { stat = stat, add = step * n } } end end
local function pct(step) return function(n) return math.floor(step * n * 100 + 0.5) end end
local function count(n) return n end

-- A node: base and growth (level n costs base * growth^(n-1)), or root (level
-- 1 costs 1 Pearl, level n >= 2 base * growth^(n-2)), or costs (a key's
-- price list); last, its last level (nil: endless); stats(n), the stat
-- modifiers (stats.lua format) n levels grant; shown(n), the number its
-- text ("workshop.<id>.at", {v}) says n levels give; value(n), its effect as
-- one number for the migration (lower is better when low is set).
Workshop.DEFS = {
    chitin = { costs = { 1, 600, 4500 }, stats = add("shieldMax", 1), shown = function(n) return 1 + n end, value = count },
    teeth = { root = true, base = 90, growth = 1.30,
        stats = function(n) return { { stat = "damage", mul = 1 + 0.10 * n }, { stat = "lureDamage", mul = 1 + 0.10 * n } } end,
        shown = pct(0.10), value = function(n) return 1 + 0.10 * n end },
    glands = { base = 60, growth = 1.25, last = 20,
        stats = function(n) return { { stat = "fireCooldown", mul = 1 / (1 + 0.05 * n) }, { stat = "lureSpin", mul = 1 + 0.03 * n } } end,
        shown = pct(0.05), value = function(n) return 1 + 0.05 * n end,
        lure = function(n) return 1 + 0.03 * n end },       -- (the lure's turn: the Anglerfish's migration)
    fins = { base = 60, growth = 1.25, last = 10,
        stats = function(n) return { { stat = "moveSpeed", mul = 1 + 0.03 * n }, { stat = "dashCooldown", mul = 1 / (1 + 0.03 * n) } } end,
        shown = pct(0.03), value = function(n) return 1 + 0.03 * n end },
    gut = { base = 45, growth = 1.28, last = 10, stats = mul("meatMult", 0.10), shown = pct(0.10),
        value = function(n) return 1 + 0.10 * n end },
    instinct = { base = 150, growth = 1.40, last = 5, shown = count, value = count },
    eye = { costs = { 1800 }, shown = count, value = count },
    molt = { costs = { 1500, 9000 }, shown = count, value = count },
    -- New (2026-12-06): Pearls that make Pearls, and the aspect that the first
    -- prestige used to open.
    nacre = { base = 300, growth = 1.30, shown = pct(0.05), value = count },
    aspect = { costs = { 5000 }, shown = count, value = count },
}

-- An item's name and what a level does (lang/en.lua "workshop.<id>.*").
function Workshop.name(id) return Lang.t("workshop." .. id .. ".name") end
function Workshop.text(id) return Lang.t("workshop." .. id .. ".text") end
-- What n levels of it give, in words ("+70% DAMAGE"; {count} for the plurals).
function Workshop.at(id, n)
    local v = Workshop.DEFS[id].shown(n)
    return Lang.t("workshop." .. id .. ".at", { v = v, count = v })
end

-- The signature items, each creature's own: SIG A (its endless node, or the
-- Moray's capped Hungry Jaw), SIG B and SIG C (the Deepshell has no C).
-- The ids are kept, as profiles save them.
Workshop.SIGNATURE = {
    spitfin = { "spitfin_acid", "spitfin_throat", "spitfin_needle" },
    harpoon_eel = { "eel_barb", "eel_line", "eel_eye" },
    moray = { "moray_hunger", "moray_regrowth", "moray_marrow" },
    glass_medusa = { "medusa_venom", "medusa_linger", "medusa_numb" },
    deepshell = { "deepshell_shell", "deepshell_store" },
    anglerfish = { "angler_bait", "angler_lure", "angler_ring" },
}
local A = { base = 75, growth = 1.30 }           -- an endless damage line
local B = { base = 120, growth = 1.25 }
local C = { base = 450, growth = 1.30 }
local function sig(slot, t)
    for k, v in pairs(slot) do if t[k] == nil and not t.costs then t[k] = v end end
    return t
end
local SIG = {
    spitfin_acid = sig(A, { stats = mul("spitDamage", 0.10), shown = pct(0.10), value = function(n) return 1 + 0.10 * n end }),
    spitfin_throat = sig(B, { last = 10, stats = mul("bulletSpeed", 0.05), shown = pct(0.05), value = function(n) return 1 + 0.05 * n end }),
    spitfin_needle = sig(C, { last = 3, stats = add("globPierce", 1), shown = count, value = count }),
    -- (The Eel's snap, 2026-12-04: its harpoon's three, the ids kept.)
    eel_barb = sig(A, { stats = mul("snapDamage", 0.10), shown = pct(0.10), value = function(n) return 1 + 0.10 * n end }),
    eel_line = sig(B, { last = 10, stats = mul("burstRadius", 0.05), shown = pct(0.05), value = function(n) return 1 + 0.05 * n end }),
    eel_eye = sig(C, { last = 5, stats = mul("snapWidth", 0.10), shown = pct(0.10), value = function(n) return 1 + 0.10 * n end }),
    -- The Moray's Jaw damage is a constant, not a stat: its endless damage is
    -- TEETH, and its three are capped. (A charge from at most a third fewer
    -- kills; regrowth at most twice as fast.)
    moray_hunger = sig({ base = 75, growth = 1.25 }, { last = 10, stats = div("bombKills", 0.05), shown = pct(0.05),
        value = function(n) return 1 / (1 + 0.05 * n) end, low = true }),
    moray_regrowth = sig(B, { last = 10, stats = div("jawRegen", 0.10), shown = pct(0.10),
        value = function(n) return 1 / (1 + 0.10 * n) end, low = true }),
    moray_marrow = sig(C, { last = 2, startJaw = true, shown = count, value = count }),
    medusa_venom = sig(A, { stats = mul("venomMul", 0.10), shown = pct(0.10), value = function(n) return 1 + 0.10 * n end }),
    medusa_linger = sig(B, { last = 6, stats = add("venomTime", 0.5), shown = function(n) return 0.5 * n end,
        value = function(n) return 0.5 * n end }),
    medusa_numb = sig(C, { last = 5, stats = add("stingPara", 0.02), shown = pct(0.02), value = function(n) return 0.02 * n end }),
    deepshell_shell = sig(A, { stats = mul("shellDamage", 0.10), shown = pct(0.10), value = function(n) return 1 + 0.10 * n end }),
    deepshell_store = sig(B, { costs = { 300, 1500, 6000 }, stats = add("shellMax", 1), shown = count, value = count }),
    -- The Anglerfish's aura (2026-11-30): the ids stay. GLANDS turns its lure
    -- only +3% a level, so the two together stop at x2.4.
    angler_bait = sig(A, { stats = mul("lureDamage", 0.10), shown = pct(0.10), value = function(n) return 1 + 0.10 * n end }),
    angler_lure = sig(B, { last = 10, stats = mul("lureSpin", 0.05), shown = pct(0.05), value = function(n) return 1 + 0.05 * n end }),
    angler_ring = sig(C, { last = 6, stats = mul("lureOrbit", 0.05), shown = pct(0.05), value = function(n) return 1 + 0.05 * n end }),
}
Workshop.CREATURES = { "spitfin", "harpoon_eel", "moray", "glass_medusa", "deepshell", "anglerfish" }
for _, c in ipairs(Workshop.CREATURES) do
    for _, id in ipairs(Workshop.SIGNATURE[c]) do
        local d = assert(SIG[id], id)
        d.creature, d.signature = c, true
        Workshop.DEFS[id] = d
    end
end

-- The shared nodes, and every node in a fixed order (the shared, then each
-- creature's).
Workshop.ORDER = { "teeth", "glands", "chitin", "fins", "gut", "instinct", "eye", "molt", "nacre", "aspect" }
Workshop.ALL = {}
for _, id in ipairs(Workshop.ORDER) do Workshop.ALL[#Workshop.ALL + 1] = id end
for _, c in ipairs(Workshop.CREATURES) do
    for _, id in ipairs(Workshop.SIGNATURE[c]) do Workshop.ALL[#Workshop.ALL + 1] = id end
end

-- A creature's tree: { { id, col, row, parent }, ... } on the 5 x 4 grid
-- above (ui_workshop.lua draws it).
local layouts = {}
function Workshop.layout(creature)
    creature = Workshop.SIGNATURE[creature] and creature or "spitfin"
    if layouts[creature] then return layouts[creature] end
    local s = Workshop.SIGNATURE[creature]
    local sa, sb, sc = s[1], s[2], s[3]
    local out = {
        { id = "teeth", col = 1, row = 1 },
        { id = "glands", col = 2, row = 1, parent = "teeth" },
        { id = sb, col = 3, row = 1, parent = "glands" },
    }
    if sc then out[#out + 1] = { id = sc, col = 4, row = 1, parent = sb } end
    out[#out + 1] = { id = "aspect", col = sc and 5 or 4, row = 1, parent = sc or sb }
    for _, n in ipairs({
        { id = sa, col = 2, row = 2, parent = "teeth" },
        { id = "chitin", col = 1, row = 3 },
        { id = "fins", col = 2, row = 3, parent = "chitin" },
        { id = "instinct", col = 3, row = 3, parent = "fins" },
        { id = "eye", col = 4, row = 3, parent = "instinct" },
        { id = "gut", col = 2, row = 4, parent = "chitin" },
        { id = "nacre", col = 3, row = 4, parent = "gut" },
        { id = "molt", col = 4, row = 4, parent = "instinct" },
    }) do out[#out + 1] = n end
    local by = {}
    for _, n in ipairs(out) do by[n.id] = n end
    out.by = by
    layouts[creature] = out
    return out
end

-- A creature's node ids, in its layout's order.
function Workshop.orderFor(creature)
    local out = {}
    for _, n in ipairs(Workshop.layout(creature)) do out[#out + 1] = n.id end
    return out
end

-- A creature's levels in the profile (a live table: buying writes to it).
function Workshop.levels(profile, creature)
    profile.tree = profile.tree or {}
    profile.tree[creature] = profile.tree[creature] or {}
    return profile.tree[creature]
end

-- An item's last level, or nil when it levels without end.
function Workshop.max(id)
    local d = Workshop.DEFS[id]
    if not d then return 0 end
    if d.costs then return #d.costs end
    return d.last
end

-- An item's level in a levels table (0 when absent; never past its last).
function Workshop.level(levels, id)
    local d = Workshop.DEFS[id]
    if not d then return 0 end
    local n = math.floor(tonumber(levels and levels[id]) or 0)
    return math.max(0, math.min(Workshop.max(id) or Workshop.MAX_LEVEL, n))
end

-- The price of an item's level n, or nil past its last.
function Workshop.cost(id, n)
    local d = Workshop.DEFS[id]
    if n < 1 or n > (Workshop.max(id) or Workshop.MAX_LEVEL) then return nil end
    local P = Workshop.PRICE
    if d.costs then
        local c = d.costs[n]
        return c and (c <= 1 and c or math.max(1, math.floor(c * P + 0.5)))
    end
    if d.root then
        if n == 1 then return 1 end
        return math.max(2, math.floor(d.base * d.growth ^ (n - 2) * P + 0.5))
    end
    return math.max(1, math.floor(d.base * d.growth ^ (n - 1) * P + 0.5))
end

-- The price of an item's next level, or nil at its last.
function Workshop.nextCost(levels, id)
    return Workshop.cost(id, Workshop.level(levels, id) + 1)
end

-- Where a node stands in a creature's tree: "open" (revealed: its price
-- shown, buyable), "unknown" (the next step out, drawn as "?"), or nil
-- (not drawn, or not in this tree).
function Workshop.state(levels, creature, id)
    local n = Workshop.layout(creature).by[id]
    if not n then return nil end
    if not n.parent or Workshop.level(levels, id) > 0 or Workshop.level(levels, n.parent) > 0 then return "open" end
    if Workshop.state(levels, creature, n.parent) == "open" then return "unknown" end
    return nil
end

-- Buy the next level of an item in a creature's tree with the profile's
-- Pearls. Returns true, or false and "other" (not in this creature's tree),
-- "hidden" (not revealed yet), "maxed" or "cores".
function Workshop.buy(profile, creature, id)
    if not Workshop.layout(creature).by[id] then return false, "other" end
    local levels = Workshop.levels(profile, creature)
    if Workshop.state(levels, creature, id) ~= "open" then return false, "hidden" end
    local cost = Workshop.nextCost(levels, id)
    if not cost then return false, "maxed" end
    if (profile.cores or 0) < cost then return false, "cores" end
    profile.cores = profile.cores - cost
    levels[id] = Workshop.level(levels, id) + 1
    return true
end

-- All the levels in a creature's tree.
function Workshop.totalLevels(levels, creature)
    local sum = 0
    for _, id in ipairs(Workshop.orderFor(creature)) do sum = sum + Workshop.level(levels, id) end
    return sum
end

-- A creature's prestiges (from before the tree went endless).
function Workshop.prestigeOf(profile, creature)
    local c = profile.creature and profile.creature[creature]
    return (c and c.prestige) or 0
end

-- Every creature's prestiges: { [creature] = n }.
function Workshop.prestiges(profile)
    local out = {}
    for c, e in pairs(profile.creature or {}) do out[c] = e.prestige or 0 end
    return out
end

-- Whether a creature's aspect is open: its node bought, or a prestige from
-- before.
function Workshop.aspectOpen(profile, creature)
    if not profile then return false end
    return Workshop.prestigeOf(profile, creature) >= 1
        or Workshop.level(profile.tree and profile.tree[creature], "aspect") >= 1
end

Workshop.PRESTIGE_POWER = 0.10

-- The stat modifiers n prestiges grant: damage (globs, bites, bursts and the
-- lure) and meat, each (1 + PRESTIGE_POWER)^n, as they always did.
function Workshop.prestigeMods(n)
    if not n or n <= 0 then return {} end
    local k = (1 + Workshop.PRESTIGE_POWER) ^ n
    return { { stat = "damage", mul = k }, { stat = "lureDamage", mul = k }, { stat = "meatMult", mul = k } }
end

-- The stat modifiers all bought levels (and any prestiges) grant.
function Workshop.mods(levels, prestige)
    local out = Workshop.prestigeMods(prestige)
    for _, id in ipairs(Workshop.ALL) do
        local n = Workshop.level(levels, id)
        local f = Workshop.DEFS[id].stats
        if n > 0 and f then
            for _, m in ipairs(f(n)) do out[#out + 1] = m end
        end
    end
    return out
end

function Workshop.rerolls(levels) return Workshop.level(levels, "instinct") end
function Workshop.extraCards(levels) return Workshop.level(levels, "eye") end
function Workshop.revives(levels) return Workshop.level(levels, "molt") end
-- Deep Marrow: Jaw charges the run starts with, beyond the creature's own.
function Workshop.startJaw(levels) return Workshop.level(levels, "moray_marrow") end
-- Nacre Sac: the run's Pearls, times.
function Workshop.pearlMul(levels) return 1 + 0.05 * Workshop.level(levels, "nacre") end

-- The old shared Workshop (one set of levels and prestiges for every
-- creature, before 2026-11-29) carries over to every creature's tree once,
-- then empties. (Its levels are the finite tree's; Workshop.upgrade maps them.)
function Workshop.migrate(profile, creatures)
    local legacy, prestige = profile.workshop or {}, profile.prestige or 0
    if next(legacy) == nil and prestige <= 0 then return false end
    profile.creature = profile.creature or {}
    for _, c in ipairs(creatures) do
        local levels = Workshop.levels(profile, c)
        for _, id in ipairs({ "chitin", "teeth", "glands", "fins", "gut", "instinct", "eye", "molt" }) do
            local n = math.floor(tonumber(legacy[id]) or 0)
            if n > (tonumber(levels[id]) or 0) then levels[id] = n end
        end
        local e = profile.creature[c] or { runs = 0, wins = 0, bestWave = 0, threat = 0 }
        profile.creature[c] = e
        e.prestige = math.max(e.prestige or 0, prestige)
    end
    profile.workshop, profile.prestige = {}, 0
    return true
end

-- The finite tree's items (to 2026-12-06): their prices and what each level
-- did, as one number (Workshop.DEFS[id].value's measure).
local function pow(k) return function(n) return k ^ n end end
local function inv(k) return function(n) return 1 / k ^ n end end
local function list(t) return function(n) return t[n + 1] end end
Workshop.OLD = {
    chitin = { costs = { 40, 90 }, value = count },
    teeth = { costs = { 15, 25, 40, 60, 85 }, value = pow(1.08) },
    glands = { costs = { 15, 25, 40, 60, 85 }, value = inv(0.94), lure = pow(1.06) },
    fins = { costs = { 15, 25, 40, 60 }, value = pow(1.05) },
    gut = { costs = { 12, 20, 32, 48, 70 }, value = pow(1.08) },
    instinct = { costs = { 20, 40, 70 }, value = count },
    eye = { costs = { 150 }, value = count },
    molt = { costs = { 200 }, value = count },
    spitfin_acid = { costs = { 20, 40, 70 }, value = pow(1.08) },
    spitfin_throat = { costs = { 20, 45 }, value = pow(1.15) },
    spitfin_needle = { costs = { 120 }, value = count },
    eel_barb = { costs = { 20, 40, 70 }, value = pow(1.2) },
    eel_line = { costs = { 30, 60 }, value = pow(1.15) },
    eel_eye = { costs = { 20, 45 }, value = pow(1.2) },
    moray_marrow = { costs = { 30, 60 }, value = count },
    moray_regrowth = { costs = { 25, 45, 80 }, value = list({ 1, 0.875, 0.75, 0.625 }) },
    moray_hunger = { costs = { 20, 40, 70 }, value = list({ 1, 0.9, 0.8, 0.75 }) },
    medusa_venom = { costs = { 20, 40, 70 }, value = pow(1.25) },
    medusa_linger = { costs = { 25, 50 }, value = count },
    medusa_numb = { costs = { 30, 60 }, value = function(n) return 0.05 * n end },
    deepshell_store = { costs = { 30, 60 }, value = count },
    deepshell_shell = { costs = { 20, 40, 70 }, value = pow(1.2) },
    angler_lure = { costs = { 40, 90 }, value = pow(1.15) },
    angler_bait = { costs = { 20, 40, 70 }, value = pow(1.1) },
    angler_ring = { costs = { 20, 45 }, value = pow(1.1) },
}

-- The new level that does at least what n old levels of id did, in
-- creature's tree. (Spit Glands turned the lure 6% a level and turns it 3%
-- now: for the Anglerfish, the only creature with a lure, its level keeps
-- the lure's turn too.)
function Workshop.mapOld(id, n, creature)
    local old, d = Workshop.OLD[id], Workshop.DEFS[id]
    n = math.max(0, math.min(#old.costs, math.floor(tonumber(n) or 0)))
    if n == 0 then return 0 end
    local want = old.value(n)
    local wantLure = (creature == "anglerfish" and old.lure) and old.lure(n)
    local top = Workshop.max(id) or Workshop.MAX_LEVEL
    for m = 1, top do
        local v = d.value(m)
        local ok = (d.low and v <= want + 1e-9) or (not d.low and v >= want - 1e-9)
        if ok and wantLure then ok = d.lure(m) >= wantLure - 1e-9 end
        if ok then return m end
    end
    return top
end

-- The finite tree's levels become the endless tree's (the owner's pick,
-- 2026-12-06): each item's old level the lowest new level that does at least
-- as much, and the Pearls it cost then (x PEARL_RATE) less the new price of
-- those levels come back when that is more. A creature with a prestige has
-- its aspect node. Returns the Pearls to refund (new Pearls).
function Workshop.upgrade(profile)
    local refund = 0
    for c, levels in pairs(profile.tree or {}) do
        for id, raw in pairs(levels) do
            local old = Workshop.OLD[id]
            local d = Workshop.DEFS[id]
            if old and d then
                local n = math.max(0, math.min(#old.costs, math.floor(tonumber(raw) or 0)))
                local m = Workshop.mapOld(id, n, c)
                local paid, price = 0, 0
                for k = 1, n do paid = paid + old.costs[k] end
                for k = 1, m do price = price + Workshop.cost(id, k) end
                refund = refund + math.max(0, Workshop.PEARL_RATE * paid - price)
                levels[id] = m
            end
        end
    end
    for c, e in pairs(profile.creature or {}) do
        if (e.prestige or 0) >= 1 and Workshop.SIGNATURE[c] then
            local levels = Workshop.levels(profile, c)
            levels.aspect = math.max(Workshop.level(levels, "aspect"), 1)
        end
    end
    return refund
end

return Workshop
