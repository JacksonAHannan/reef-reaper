-- Reef Reaper -- the scaling lab (the owner, 2026-11-30). lab/measure.lua says
-- what one measurement is; lab/ladder.lua holds the assumptions. Results go
-- to lab/out/ (git-ignored) as JSON, and the report to lab/out/report.html.
--
--   lovec lab all [procs]          everything, then the report (Lab.cmd); the
--                                  pairs and triples in procs processes
--   lovec lab quick [procs]        everything but the triples
--   lovec lab run pairs|triples [procs]   one combination step, then the report
--   lovec lab enemy | buffs | cards | ladder | report      one step
--   lovec lab pairs <i> <n>        shard i of n of the two-card synergies
--   lovec lab triples <i> <n>      shard i of n of the three-card synergies
--   lovec lab time                 time one measurement
--   lovec lab probe <creature> <wave> [card:tier ...]

local function repoRoot()
    local src = love.filesystem.getSource():gsub("[/\\]+$", "")
    return src:match("^(.*)[/\\][^/\\]+$") or "."
end
local ROOT = repoRoot()
local OUT = ROOT .. "/lab/out"

local M, L, J
local Game, Cards, Creatures, Waves, Threat, StatBuffs, Body

-- Files -----------------------------------------------------------------------

local function write(name, text)
    local f = assert(io.open(OUT .. "/" .. name, "wb"))
    f:write(text)
    f:close()
end

local function read(name)
    local f = io.open(OUT .. "/" .. name, "rb")
    if not f then return nil end
    local s = f:read("*a")
    f:close()
    return s
end

local function exists(name) return read(name) ~= nil end

-- The run's model ---------------------------------------------------------------

-- A wave's fish: the kinds its slots hold (reinforcements refill the slots,
-- so the budget comes in those kinds), its count, health and meat, at depth
-- zone z (its older fish and bigger shoals).
local function waveFish(w, z)
    local spec = Waves.build(w)
    local rules = Threat.rules(z)
    local count, hp, meat, kinds = 0, 0, 0, {}
    for _, slot in ipairs(spec.slots) do
        local t = Game.ENEMY_TYPES[slot.type]
        if t then
            count = count + 1
            local form = Waves.sector(w)
            local formHp = Game.FORM_HP[form]
            if form < #Game.FORM_HP then
                formHp = formHp * (1 - rules.older) + Game.FORM_HP[form + 1] * rules.older
            end
            local h = t.hp * formHp * Waves.hpScale(w)
            hp, meat = hp + h, meat + (t.meat or 0)
            local k = kinds[slot.type] or { n = 0, hp = h }
            k.n = k.n + 1
            kinds[slot.type] = k
        end
    end
    local budget = math.floor(spec.budget * (rules.budget or 1) + 0.5)
    local per = (count > 0) and budget / count or 0
    return { budget = budget, hp = hp * per, meat = meat * per, avgHp = (count > 0) and hp / count or 0,
        kinds = kinds }
end

-- The levels a run has reached at the start of each wave (its stat buffs),
-- eating L.MEAT_EATEN of every wave before it (the Sunlight Zone).
local function levelsByWave()
    local out, level, xp = {}, 1, 0
    for _, w in ipairs(L.WAVES) do
        out[w] = level - 1
        xp = xp + waveFish(w, 0).meat * L.MEAT_EATEN
        while xp >= Game.levelNeed(level, w) do
            xp = xp - Game.levelNeed(level, w)
            level = level + 1
        end
    end
    return out
end

-- The stat buffs n levels take (L.BUFF_ORDER, those the creature may be
-- offered: statbuffs.lua allowed; a buff a creature cannot take is skipped).
local function buffsFor(creature, n)
    local def = Creatures.DEFS[creature]
    local out, i, guard = {}, 0, 0
    while n > 0 and guard < 200 do
        local kind = L.BUFF_ORDER[(i % #L.BUFF_ORDER) + 1]
        i, guard = i + 1, guard + 1
        -- (The creature named: with an empty state the Moray's own Jaw picks
        -- were never seen, so its builds were all Sharper; research/
        -- moray-review.md, local. A retired pick is skipped.)
        if StatBuffs.allowed({ creatureId = creature }, kind, def.provides, def.aura, 1) then
            out[kind] = (out[kind] or 0) + 1
            n = n - 1
        end
    end
    return out
end

local function usable(creature)
    local out = {}
    for _, id in ipairs(Cards.ORDER) do
        if Cards.forCreature(id, creature) then out[#out + 1] = id end
    end
    return out
end

-- Both targets, averaged over L.SEEDS (one seed for the synergies: seeds).
local function both(creature, w, build, seeds)
    local out = {}
    for _, kind in ipairs({ "duel", "school" }) do
        local acc = { dps = 0, kps = 0, by = {} }
        local list = seeds or L.SEEDS
        for i, seed in ipairs(list) do
            local r = M.measure(creature, w, build, kind, seed)
            acc.dps, acc.kps = acc.dps + r.dps / #list, acc.kps + r.kps / #list
            if i == 1 then acc.dps1 = r.dps end           -- (the first seed's: the synergies compare at it)
            for k, v in pairs(r.by) do acc.by[k] = (acc.by[k] or 0) + v / #list end
        end
        out[kind] = acc
    end
    return out
end

local function slim(r)
    local out = {}
    for kind, m in pairs(r) do out[kind] = { dps = m.dps, kps = m.kps, dps1 = m.dps1 } end
    return out
end

-- Steps ---------------------------------------------------------------------------

local Step = {}

function Step.enemy()
    local out = { waves = {}, zones = {}, fishBase = {} }
    for z = 0, Threat.MAX do out.zones[#out.zones + 1] = { level = z, name = Threat.name(z) } end
    for _, w in ipairs(L.WAVES) do
        local row = { wave = w, zones = {} }
        for z = 0, Threat.MAX do
            local f = waveFish(w, z)
            row.zones[#row.zones + 1] = { budget = f.budget, hp = f.hp, meat = f.meat, avgHp = f.avgHp }
            if z == 0 then
                row.kinds = {}
                for kind, k in pairs(f.kinds) do row.kinds[kind] = { n = k.n, hp = k.hp } end
            end
        end
        row.unitHp = M.fishHp(w)
        out.waves[#out.waves + 1] = row
    end
    for kind, t in pairs(Game.ENEMY_TYPES) do out.fishBase[kind] = t.hp end
    out.levels = levelsByWave()
    write("enemy.json", J.encode(out))
end

function Step.buffs()
    local levels = levelsByWave()
    local out = {}
    for _, c in ipairs(Creatures.ORDER) do
        local rows = {}
        for _, w in ipairs(L.WAVES) do
            local b = buffsFor(c, levels[w])
            rows[#rows + 1] = { wave = w, levels = levels[w], buffs = b, base = slim(both(c, w, { cards = {} })),
                withBuffs = slim(both(c, w, { cards = {}, buffs = b })) }
        end
        out[c] = rows
        print("buffs", c)
    end
    write("buffs.json", J.encode(out))
end

function Step.cards()
    local w = L.CARD_WAVE
    local levels = levelsByWave()
    local out = { wave = w }
    for _, c in ipairs(Creatures.ORDER) do
        local buffs = buffsFor(c, levels[w])
        local base = slim(both(c, w, { cards = {}, buffs = buffs }))
        local rows = {}
        for _, id in ipairs(usable(c)) do
            local tiers = {}
            for tier = 1, 3 do
                local r = both(c, w, { cards = { { id, tier } }, buffs = buffs })
                local by = {}
                for k, v in pairs(r.school.by) do by[k] = v end
                tiers[tier] = { duel = { dps = r.duel.dps, kps = r.duel.kps, dps1 = r.duel.dps1 },
                    school = { dps = r.school.dps, kps = r.school.kps, dps1 = r.school.dps1 }, by = by }
            end
            local d = Cards.DEFS[id]
            rows[#rows + 1] = { id = id, name = d.name, part = d.part, family = d.family, rarity = d.rarity, tiers = tiers }
        end
        out[c] = { base = base, buffs = buffs, cards = rows }
        print("cards", c, #rows)
    end
    write("cards.json", J.encode(out))
end

-- The cards a combination may hold together: one keystone, one shot type.
local function compatible(ids)
    local keys, shots = 0, 0
    for _, id in ipairs(ids) do
        local d = Cards.DEFS[id]
        if d.keystone then keys = keys + 1 end
        if d.shot then shots = shots + 1 end
    end
    return keys <= 1 and shots <= 1
end

-- Every combination of size k of each creature's cards, in a fixed order.
local function combos(k, fn)
    local idx = 0
    for _, c in ipairs(Creatures.ORDER) do
        local list = usable(c)
        local n = #list
        if k == 2 then
            for a = 1, n - 1 do for b = a + 1, n do
                idx = idx + 1
                fn(idx, c, { list[a], list[b] })
            end end
        else
            for a = 1, n - 2 do for b = a + 1, n - 1 do for d = b + 1, n do
                idx = idx + 1
                fn(idx, c, { list[a], list[b], list[d] })
            end end end
        end
    end
end

local function combosStep(k, shard, of)
    local w, tier = L.CARD_WAVE, L.SYNERGY_TIER
    local levels = levelsByWave()
    local buffsBy = {}
    local lines, done = {}, 0
    combos(k, function(idx, c, ids)
        if (idx - 1) % of ~= shard - 1 or not compatible(ids) then return end
        buffsBy[c] = buffsBy[c] or buffsFor(c, levels[w])
        local cards = {}
        for i, id in ipairs(ids) do cards[i] = { id, tier } end
        local r = slim(both(c, w, { cards = cards, buffs = buffsBy[c] }, { L.SEEDS[1] }))
        lines[#lines + 1] = string.format('["%s","%s",%.4f,%.4f,%.4f,%.4f]', c, table.concat(ids, "+"),
            r.duel.dps, r.duel.kps, r.school.dps, r.school.kps)
        done = done + 1
        if done % 500 == 0 then print(k == 2 and "pairs" or "triples", shard .. "/" .. of, done) end
    end)
    local name = string.format("%s_%d_of_%d", k == 2 and "pairs" or "triples", shard, of)
    write(name .. ".json", "[" .. table.concat(lines, ",\n") .. "]")
    write(name .. ".done", tostring(done))
end

function Step.pairs(shard, of) combosStep(2, shard, of) end
function Step.triples(shard, of) combosStep(3, shard, of) end

-- The reference ladder: the creature's best cards by measured gain at
-- L.CARD_WAVE (school and duel together), each the best that fits a free
-- place by then (body.lua: two a part; Eyes and Hide after the first boss,
-- Heart after the second; one keystone, from the first boss's spoils).
function Step.ladder()
    local cardsData = J.decode(assert(read("cards.json"), "run the cards step first"))
    local levels = levelsByWave()
    local out = {}
    for _, c in ipairs(Creatures.ORDER) do
        local ranked = {}
        local base = cardsData[c].base
        for _, row in ipairs(cardsData[c].cards) do
            local t = row.tiers[2] or row.tiers["2"]
            local gain = (t.school.dps - base.school.dps) / math.max(1e-6, base.school.dps)
                + (t.duel.dps - base.duel.dps) / math.max(1e-6, base.duel.dps)
            ranked[#ranked + 1] = { id = row.id, gain = gain }
        end
        table.sort(ranked, function(a, b) return a.gain > b.gain end)
        local mine = (type(L.PICK) == "table") and L.PICK[c] or nil
        local rows = {}
        for wi, w in ipairs(L.WAVES) do
            local bosses = math.floor((w - 1) / 4)
            local want, tier = L.CARDS[wi], L.TIER[wi]
            local picked, inPart, keys, shots = {}, {}, 0, 0
            local list = mine or {}
            if not mine then for _, r in ipairs(ranked) do list[#list + 1] = r.id end end
            for _, id in ipairs(list) do
                if #picked >= want then break end
                local d = Cards.DEFS[id]
                local part = d.part
                local open = (part ~= "EYES" and part ~= "HIDE" and part ~= "HEART") or
                    ((part == "EYES" or part == "HIDE") and bosses >= 1) or (part == "HEART" and bosses >= 2)
                local fits = open and (inPart[part] or 0) < Body.PLACES
                if d.keystone and (keys >= 1 or bosses < 1) then fits = false end
                if d.shot and shots >= 1 then fits = false end
                if fits then
                    picked[#picked + 1] = id
                    inPart[part] = (inPart[part] or 0) + 1
                    if d.keystone then keys = keys + 1 end
                    if d.shot then shots = shots + 1 end
                end
            end
            local cards = {}
            for i, id in ipairs(picked) do cards[i] = { id, tier } end
            local buffs = buffsFor(c, levels[w])
            rows[#rows + 1] = { wave = w, cards = picked, tier = tier, levels = levels[w],
                r = slim(both(c, w, { cards = cards, buffs = buffs })) }
        end
        out[c] = rows
        print("ladder", c)
    end
    write("ladder.json", J.encode(out))
end

-- The bosses (lab/bossfight.lua): each creature, with the ladder's build at
-- the boss's wave (none if the ladder has not run), at each depth's boss and
-- the gulper rework; two seeds. boss.json, and a table printed.
-- `lovec lab boss eager`: every creature dashes whenever it can (boss-eager.json).
function Step.boss(mode)
    local F = require("bossfight")
    F.EAGER = (mode == "eager")
    local ladder = read("ladder.json")
    ladder = ladder and J.decode(ladder) or {}
    local levels = levelsByWave()
    local out, lines = {}, {}
    local head = string.format("%-13s", "")
    for _, f in ipairs(F.BOSSES) do head = head .. string.format("%-20s", f.id) end
    lines[1] = head
    for _, c in ipairs(Creatures.ORDER) do
        out[c] = {}
        local line = string.format("%-13s", c)
        for _, f in ipairs(F.BOSSES) do
            local row
            for _, r in ipairs(ladder[c] or {}) do if r.wave == f.wave then row = r end end
            local cards = {}
            for i, id in ipairs(row and row.cards or {}) do cards[i] = { id, row.tier } end
            local lv = row and row.levels or levels[f.wave] or 0
            local build = { cards = cards, buffs = buffsFor(c, lv), levels = lv }
            local acc = { time = 0, dps = 0, beaten = 0, by = {}, cards = row and row.cards or {} }
            for _, seed in ipairs(L.SEEDS) do
                local r = F.fight(M, c, f, build, seed)
                acc.time = acc.time + r.time / #L.SEEDS
                acc.dps = acc.dps + r.dps / #L.SEEDS
                acc.beaten = acc.beaten + (r.beaten and 1 or 0)
                acc.hp = r.hp
                for k, v in pairs(r.by) do acc.by[k] = (acc.by[k] or 0) + v / #L.SEEDS end
            end
            out[c][f.id] = acc
            line = line .. string.format("%-20s", string.format("%s %.0f hp/s",
                (acc.beaten == #L.SEEDS) and string.format("%.0f s", acc.time) or ("over " .. (F.CAP_FOR[f.id] or F.CAP) .. " s"), acc.dps))
        end
        lines[#lines + 1] = line
        print(line)
    end
    write(F.EAGER and "boss-eager.json" or "boss.json", J.encode(out))
    print(table.concat(lines, "\n"))
end

function Step.report()
    local R = require("report")
    R.write(OUT, read, L, Creatures.ORDER, Cards)
end

-- Run shards of a combination step in parallel processes, and wait.
local function parallel(step, procs)
    local exe = ROOT .. "/runtime/love-11.5-win64/lovec.exe"
    write(step .. ".shards", tostring(procs))          -- (the report reads the shards by this)
    for i = 1, procs do
        os.remove(OUT .. string.format("/%s_%d_of_%d.done", step, i, procs))
        local cmd = string.format('start "" /b "%s" "%s/lab" %s %d %d', exe, ROOT, step, i, procs)
        os.execute(cmd)
    end
    local t0 = os.time()
    while true do
        local all = true
        for i = 1, procs do
            if not exists(string.format("%s_%d_of_%d.done", step, i, procs)) then all = false end
        end
        if all then break end
        love.timer.sleep(2)
        if os.time() - t0 > 6 * 3600 then error(step .. ": timed out") end
    end
end

-- One combination step across procs processes, then the report:
-- lovec lab run pairs 6.
function Step.run(step, procs)
    parallel(step, tonumber(procs) or 6)
    Step.report()
end

-- Everything but the trios (they take hours).
function Step.quick(procs)
    L.SKIP_TRIPLES = true
    Step.all(procs)
end

function Step.all(procs)
    procs = tonumber(procs) or 6
    for _, s in ipairs({ "enemy", "buffs", "cards" }) do
        local t0 = love.timer.getTime()
        Step[s]()
        print(string.format("%s: %.1f s", s, love.timer.getTime() - t0))
    end
    local t0 = love.timer.getTime()
    parallel("pairs", procs)
    print(string.format("pairs: %.1f s", love.timer.getTime() - t0))
    Step.ladder()
    Step.report()
    if not L.SKIP_TRIPLES then
        t0 = love.timer.getTime()
        parallel("triples", procs)
        print(string.format("triples: %.1f s", love.timer.getTime() - t0))
        Step.report()
    end
end

function love.load(args)
    package.path = ROOT .. "/?.lua;" .. ROOT .. "/lab/?.lua;" .. package.path
    M, L, J = require("measure"), require("ladder"), require("json")
    M.init()
    Game, Cards, Creatures = require("game"), require("cards"), require("creatures")
    Waves, Threat, StatBuffs, Body = require("waves"), require("threat"), require("statbuffs"), require("body")
    os.execute('mkdir "' .. OUT:gsub("/", "\\") .. '" 2>nul')
    local mode = args[1] or "time"
    if Step[mode] then
        Step[mode](args[2] and tonumber(args[2]) or args[2], args[3] and tonumber(args[3]))
    elseif mode == "time" then
        local t0 = love.timer.getTime()
        local r = M.measure("spitfin", 4, { cards = {} }, "school")
        print(string.format("one measurement (school, %d s of game time): %.3f s; %.2f hp/s, %.2f kills/s",
            M.WARMUP + M.T, love.timer.getTime() - t0, r.dps, r.kps))
    elseif mode == "probe" then
        local creature, w = args[2] or "spitfin", tonumber(args[3] or 4)
        local cards = {}
        for i = 4, #args do
            local id, tier = args[i]:match("^([%w_]+):?(%d*)$")
            cards[#cards + 1] = { id, tonumber(tier) or 1 }
        end
        for _, kind in ipairs({ "duel", "school" }) do
            local r = M.measure(creature, w, { cards = cards }, kind)
            local src = {}
            for k, v in pairs(r.by) do src[#src + 1] = string.format("%s %.2f", k, v) end
            table.sort(src)
            print(string.format("%-6s %6.2f hp/s  %5.2f kills/s  (credited: %s)", kind, r.dps, r.kps, table.concat(src, ", ")))
        end
    else
        print("unknown mode " .. tostring(mode))
    end
    love.event.quit()
end
