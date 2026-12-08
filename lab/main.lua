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
--   lovec lab probe <creature> <wave> [card:tier | trophy:<id> ...]
--   (LAB_TROPHIES=barb,stomach: those trophies in every build of a step; W60)
--   lovec lab pace fit [procs]     fit the wave budget table (Step.pace says how)
--   lovec lab pace [mid|bare|strong] [procs] [threat]   the waves' lengths at the table
--                                  (at Threat 5 unless given: the table's own fish; 0 is
--                                  the base game's 0.70 of them, threat.lua fishFactor)
--   lovec lab beginner [beginner|practised] [seeds] [threat]   a new profile's first
--                                  run, mortal, to the first boss (lab/beginner.lua)
--   lovec lab champs [practised|beginner] [seeds] [threat]   each champion's fight,
--                                  mortal, with the ladder's build (Step.champs)
--   lovec lab chaos [practised|beginner] [seeds] [threat]   waves 5-12 as a run draws
--                                  them: shots on screen, free fish, hits (Step.chaos)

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

-- A step's output name with LAB_TROPHIES in it (W60), so a run with trophies
-- keeps the plain one: "boss" -> "boss-trophy-barb".
local function named(base)
    local t = os.getenv("LAB_TROPHIES")
    if not t or t == "" then return base end
    return base .. "-trophy-" .. t:gsub("[^%w]+", "-")
end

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
    local budget = math.floor(spec.budget * (rules.budget or 1) * (rules.fish or 1) + 0.5)   -- (the Threat's fish too)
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
        while xp >= Game.levelNeed(level, w, 0) do                -- (Threat 0's: its fish and its level cost both 0.70)
            xp = xp - Game.levelNeed(level, w, 0)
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
            rows[#rows + 1] = { id = id, name = require("pool").name(id), part = d.part, family = d.family, rarity = d.rarity, tiers = tiers }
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

-- The first want of list (card ids, best first) that fit a run's free places
-- by wave w (body.lua: two a part; Eyes and Hide after the first boss, Heart
-- after the second; one keystone, from the first boss's spoils; one shot).
local function pickCards(list, w, want)
    local bosses = math.floor((w - 1) / 4)
    local picked, inPart, keys, shots = {}, {}, 0, 0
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
    return picked
end

-- A creature's cards, best first: L.PICK's, or by measured gain at
-- L.CARD_WAVE at tier 2 (school and duel together).
local function cardList(cardsData, c)
    if type(L.PICK) == "table" and L.PICK[c] then return L.PICK[c] end
    local ranked = {}
    local base = cardsData[c].base
    for _, row in ipairs(cardsData[c].cards) do
        local t = row.tiers[2] or row.tiers["2"]
        local gain = (t.school.dps - base.school.dps) / math.max(1e-6, base.school.dps)
            + (t.duel.dps - base.duel.dps) / math.max(1e-6, base.duel.dps)
        ranked[#ranked + 1] = { id = row.id, gain = gain }
    end
    table.sort(ranked, function(a, b) return a.gain > b.gain end)
    local list = {}
    for i, r in ipairs(ranked) do list[i] = r.id end
    return list
end

-- The reference ladder: the creature's best cards by measured gain at
-- L.CARD_WAVE (school and duel together), each the best that fits a free
-- place by then (body.lua: two a part; Eyes and Hide after the first boss,
-- Heart after the second; one keystone, from the first boss's spoils).
function Step.ladder()
    local cardsData = J.decode(assert(read("cards.json"), "run the cards step first"))
    local levels = levelsByWave()
    local out = {}
    for _, c in ipairs(Creatures.ORDER) do
        local list = cardList(cardsData, c)
        local rows = {}
        for wi, w in ipairs(L.WAVES) do
            local tier = L.TIER[wi]
            local picked = pickCards(list, w, L.CARDS[wi])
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
-- LAB_BOSSES=gulper,dread: those fights alone; LAB_CREATURE=<id>: that one;
-- LAB_TROPHIES=<ids>: with those trophies (boss-trophy-<ids>.json; W60).
function Step.boss(mode)
    local F = require("bossfight")
    F.EAGER = (mode == "eager")
    if os.getenv("LAB_BOSSES") then                    -- (LAB_BOSSES=gulper,dread: those fights alone)
        local want, keep = {}, {}
        for id in os.getenv("LAB_BOSSES"):gmatch("[^,%s]+") do want[id] = true end
        for _, f in ipairs(F.BOSSES) do if want[f.id] then keep[#keep + 1] = f end end
        F.BOSSES = keep
    end
    if os.getenv("LAB_CREATURE") then Creatures = setmetatable({ ORDER = { os.getenv("LAB_CREATURE") } }, { __index = Creatures }) end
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
    write(named(F.EAGER and "boss-eager" or "boss") .. ".json", J.encode(out))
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

-- The pace (lab/pace.lua): whole waves of the real game, each creature with
-- a build at each wave, untouchable, on a fixed script. Refitting the budget
-- table (waves.lua Waves.BUDGET_BY_WAVE) after creature or fish changes:
--   lovec lab pace fit 6     fits the table so the mid build's median wave
--                            lands at L.PACE_TARGET, and prints the line to
--                            paste into waves.lua (the ladder first: after a
--                            creature or card change, lovec lab enemy,
--                            buffs, cards and ladder, about 50 min)
--   lovec lab pace [mid|bare|strong] 6     measures the table as it stands
-- Builds (the ladder's, ladder.json): mid, its cards and levels at the wave;
-- bare, its levels' stat buffs only; strong, twice its cards a tier up.
local function paceBuild(kind, c, w, ladder, cardsData, levels)
    local row
    for _, r in ipairs(ladder[c] or {}) do if r.wave == w then row = r end end
    assert(row, "pace: no ladder row for " .. c .. " at wave " .. w .. " (run the ladder step)")
    local cards = {}
    if kind == "mid" then
        for i, id in ipairs(row.cards) do cards[i] = { id, row.tier } end
    elseif kind == "strong" then
        local want = math.min(24, 2 * #row.cards)
        for i, id in ipairs(pickCards(cardList(cardsData, c), w, want)) do cards[i] = { id, math.min(3, row.tier + 1) } end
    end
    return { cards = cards, levels = levels[w], buffs = buffsFor(c, levels[w]) }
end

-- One shard of a pace run: the creatures i, i + of, ... with pace_try.json's
-- table and build, every wave and seed.
function Step.pacerun(i, of)
    local P, Swarm = require("pace"), require("swarm")
    Swarm.reinforce, Swarm.directSwarm = M.REAL.reinforce, M.REAL.directSwarm   -- (whole waves: the real swarm)
    local try = J.decode(assert(read("pace_try.json"), "pace: no pace_try.json"))
    Waves.BUDGET_BY_WAVE = try.table
    local ladder = J.decode(assert(read("ladder.json"), "pace: run the ladder step first"))
    local cardsData = try.build == "strong" and J.decode(assert(read("cards.json"), "pace: run the cards step first"))
    local levels = levelsByWave()
    local out = {}
    for ci, c in ipairs(Creatures.ORDER) do
        if (ci - 1) % of == i - 1 then
            out[c] = {}
            for _, w in ipairs(L.WAVES) do
                local build = paceBuild(try.build, c, w, ladder, cardsData, levels)
                local runs = {}
                for _, seed in ipairs(L.SEEDS) do runs[#runs + 1] = P.wave(c, w, build, seed, try.threat) end
                out[c][tostring(w)] = { runs = runs, levels = levels[w] }
            end
        end
    end
    write(string.format("pacerun_%d_of_%d.json", i, of), J.encode(out))
    write(string.format("pacerun_%d_of_%d.done", i, of), "1")
end

local function median(xs)
    table.sort(xs)
    local n = #xs
    if n == 0 then return 0 end
    return (n % 2 == 1) and xs[(n + 1) / 2] or (xs[n / 2] + xs[n / 2 + 1]) / 2
end

-- The table tried across procs processes: per wave, the creatures' times
-- (each averaged over the seeds) and their median, range, tail, kills, longest
-- chain, play time and levels the wave is worth.
local function paceTry(tbl, build, procs, threat)
    write("pace_try.json", J.encode({ table = tbl, build = build, threat = threat }))
    parallel("pacerun", procs)
    local by = {}
    for i = 1, procs do
        for c, waves in pairs(J.decode(assert(read(string.format("pacerun_%d_of_%d.json", i, procs))))) do
            by[c] = waves
        end
    end
    local rows = {}
    for _, w in ipairs(L.WAVES) do
        local times, tails, kills, worth, cleared, per = {}, {}, {}, {}, 0, {}
        local chains, plays, perKills, perChain, perPlay = {}, {}, {}, {}, {}
        local lv
        for _, c in ipairs(Creatures.ORDER) do
            local cell = by[c] and (by[c][w] or by[c][tostring(w)])     -- (the decoder makes "1" a 1)
            if cell then
                local t, tl, k, lw, ch, pl = 0, 0, 0, 0, 0, 0
                for _, r in ipairs(cell.runs) do
                    t, tl, k, lw = t + r.time / #cell.runs, tl + r.tail / #cell.runs, k + r.kills / #cell.runs,
                        lw + r.levels / #cell.runs
                    ch, pl = ch + r.chain / #cell.runs, pl + r.play / #cell.runs
                    if r.cleared then cleared = cleared + 1 end
                end
                times[#times + 1], tails[#tails + 1], kills[#kills + 1], worth[#worth + 1] = t, tl, k, lw
                chains[#chains + 1], plays[#plays + 1] = ch, pl
                per[c], perKills[c], perChain[c], perPlay[c], lv = t, k, ch, pl, cell.levels
            end
        end
        assert(#times > 0, "pace: no results for wave " .. w)
        local lo, hi = math.huge, 0
        for _, t in ipairs(times) do lo, hi = math.min(lo, t), math.max(hi, t) end
        rows[w] = { wave = w, mul = tbl[w], median = median(times), lo = lo, hi = hi, tail = median(tails),
            kills = median(kills), worth = median(worth), cleared = cleared, levels = lv, per = per,
            chain = median(chains), play = median(plays), perKills = perKills, perChain = perChain,
            perPlay = perPlay }
    end
    return rows
end

local function pacePrint(rows, build)
    print(string.format("pace, the %s build (median of the creatures; each the mean of %d seeds)", build, #L.SEEDS))
    print("wave  table  median    range         tail  kills  levels  worth")
    local total = 0
    for _, w in ipairs(L.WAVES) do
        local r = rows[w]
        total = total + r.median
        print(string.format("%4d  %5.2f  %5.1f s  %5.1f-%5.1f s  %4.1f  %5.0f  %6d  %5.2f", w, r.mul, r.median, r.lo, r.hi,
            r.tail, r.kills, r.levels or 0, r.worth))
    end
    print(string.format("the waves: %.1f min", total / 60))
    -- A creature's twelve waves in one run: its fish, its longest chain, its
    -- play time; the median of the creatures (the bosses are not in these).
    local fish, chain, play = {}, {}, {}
    for _, c in ipairs(Creatures.ORDER) do
        local f, ch, pl = 0, 0, 0
        for _, w in ipairs(L.WAVES) do
            local r = rows[w]
            f, pl = f + (r.perKills[c] or 0), pl + (r.perPlay[c] or 0)
            ch = math.max(ch, r.perChain[c] or 0)
        end
        fish[#fish + 1], chain[#chain + 1], play[#play + 1] = f, ch, pl
        print(string.format("  %-13s %5.0f fish, longest chain %4.0f, %5.1f min of play", c, f, ch, pl / 60))
    end
    print(string.format("a run's waves (median creature): %.0f fish, longest chain %.0f, %.1f min of play",
        median(fish), median(chain), median(play) / 60))
end

local function tableLine(tbl)
    local parts = {}
    for i, v in ipairs(tbl) do parts[i] = string.format("%.2f", v) end
    return "Waves.BUDGET_BY_WAVE = { " .. table.concat(parts, ", ") .. " }"
end

function Step.pace(mode, procs, threat)
    if type(mode) == "number" then mode, procs = nil, mode end
    mode, procs, threat = mode or "mid", tonumber(procs) or 6, tonumber(threat) or 5
    local now = {}
    for i, w in ipairs(L.WAVES) do now[i] = Waves.budgetMul(w) end
    if mode ~= "fit" then
        local rows = paceTry(now, mode, procs, threat)
        pacePrint(rows, mode .. ", Threat " .. threat)
        write("pace-" .. mode .. ".json", J.encode(rows))
        return
    end
    -- The fit: per wave, a straight line through the last two tries (the
    -- secant), from the table as it stands and one scaled by target / time,
    -- until each median lands in L.PACE_BAND (or L.PACE_ROUNDS tries).
    local target, lo, hi = L.PACE_TARGET, L.PACE_BAND[1], L.PACE_BAND[2]
    threat = 5                                          -- (the table is the Threat 5 numbers: the fish factor is 1)
    local tries = { { tbl = now, rows = paceTry(now, "mid", procs, threat) } }
    pacePrint(tries[1].rows, "mid")
    for round = 2, L.PACE_ROUNDS do
        local last, prev = tries[#tries], tries[#tries - 1]
        local tbl, done = {}, true
        for i, w in ipairs(L.WAVES) do
            local t = last.rows[w].median
            local k = last.tbl[i]
            if t < lo or t > hi then done = false end
            local nk
            if t >= lo and t <= hi then
                nk = k
            elseif prev and math.abs(t - prev.rows[w].median) > 1 and math.abs(k - prev.tbl[i]) > 1e-3 then
                nk = k + (target - t) * (k - prev.tbl[i]) / (t - prev.rows[w].median)
            else
                nk = k * target / math.max(1, t)
            end
            tbl[i] = math.floor(math.max(L.PACE_MIN, math.min(L.PACE_MAX, nk)) * 100 + 0.5) / 100
        end
        if done then break end
        print(string.format("try %d: %s", round, tableLine(tbl)))
        tries[#tries + 1] = { tbl = tbl, rows = paceTry(tbl, "mid", procs, threat) }
        pacePrint(tries[#tries].rows, "mid")
    end
    local best = tries[#tries]
    write("pace-fit.json", J.encode({ target = target, tries = tries }))
    print("\nthe fitted table (paste into waves.lua):")
    print(tableLine(best.tbl))
end

-- The beginner yardstick (lab/beginner.lua): a new profile's first run at
-- Threat 0, mortal, through the real game to the first boss's fall.
--   lovec lab beginner [beginner|practised|<react>,<lapse>,<bite>] [seeds] [threat]
-- Each creature a new profile can pick (LAB_CREATURE=<id> for one), seeds
-- 1..seeds. Prints each run and, per wave, the medians and means.
function Step.beginner(skill, seeds, threat)
    local Bg, Save, Swarm = require("beginner"), require("save"), require("swarm")
    Swarm.reinforce, Swarm.directSwarm = M.REAL.reinforce, M.REAL.directSwarm   -- (whole waves: the real swarm)
    skill, seeds, threat = skill or "beginner", tonumber(seeds) or 6, tonumber(threat) or 0
    local list = {}
    if os.getenv("LAB_CREATURE") then
        list[1] = os.getenv("LAB_CREATURE")
    else
        local open = Creatures.unlocked(Save.defaults())
        for _, c in ipairs(Creatures.ORDER) do if open[c] then list[#list + 1] = c end end
    end
    local function median(t)
        if #t == 0 then return 0 end
        table.sort(t)
        local n = #t
        return (n % 2 == 1) and t[(n + 1) / 2] or (t[n / 2] + t[n / 2 + 1]) / 2
    end
    local all = {}
    print(string.format("beginner yardstick: skill %s (react %.2f s, lapse %.2f), Threat %d, %d seeds",
        skill, Bg.skill(skill).react, Bg.skill(skill).lapse, threat, seeds))
    for _, c in ipairs(list) do
        local runs = {}
        for s = 1, seeds do
            local r = Bg.run(c, s, skill, threat)
            runs[#runs + 1] = r
            local parts = {}
            for w = 1, 4 * Bg.TO do
                local x = r.waves[w]
                parts[#parts + 1] = x and string.format("w%d %3.0fs %2dh/%2dc", w, x.time, x.hits, x.cracks) or ("w" .. w .. "   -")
            end
            local bs = r.boss.reached and string.format("boss %3.0fs %2dh %s", r.boss.time, r.boss.hits, r.boss.won and "WON" or "lost") or "boss -"
            if Bg.TO >= 2 then                             -- (W60: the second boss, and what the first left it)
                bs = bs .. "  " .. (r.boss2.reached and string.format("boss2 %3.0fs %2dh %s", r.boss2.time, r.boss2.hits, r.boss2.won and "WON" or "lost") or "boss2 -")
                    .. "  [" .. (r.grafts or table.concat(r.trophies or {}, " ")) .. "]"
            end
            print(string.format("  %-12s seed %2d: %-5s wave %d  %s  %s  %s  %d fish, %d Pearls", c, s, r.result, r.wave,
                table.concat(parts, "  "), bs, r.cause, r.kills or 0, r.pearls or 0))
        end
        all[c] = runs
        local function summary(label, rs)
            print(string.format("  %s:", label))
            for w = 1, 4 * Bg.TO do
                local times, hits, cracks, rescues, shards, began, cleared, dashes, themes = {}, 0, 0, 0, 0, 0, 0, 0, {}
                local lost, hpEnd, ended = 0, 0, 0
                local grazes, gPaid, gMeat = 0, 0, 0
                local bites, kills, dashN = 0, 0, 0                 -- (W65: bite kills a dash)
                local lvls, lvCount, lvSum = {}, {}, 0
                for _, r in ipairs(rs) do
                    local x = r.waves[w]
                    if x then
                        began = began + 1
                        if x.done then cleared = cleared + 1; times[#times + 1] = x.time end
                        if x.levels then lvSum = lvSum + x.levelsExact; lvls[#lvls + 1] = x.levels; lvCount[x.levels] = (lvCount[x.levels] or 0) + 1 end
                        hits, cracks, rescues, shards = hits + x.hits, cracks + x.cracks, rescues + x.rescues, shards + x.shards
                        lost = lost + (x.lost or 0)
                        if x.done and x.hpEnd then hpEnd, ended = hpEnd + x.hpEnd, ended + 1 end
                        dashes = dashes + (x.dashes or 0) / math.max(1, x.time)
                        grazes, gPaid, gMeat = grazes + (x.grazes or 0), gPaid + (x.grazesPaid or 0), gMeat + (x.grazeMeat or 0)
                        bites, kills, dashN = bites + (x.bites or 0), kills + (x.kills or 0), dashN + (x.dashes or 0)
                        themes[x.theme or "plain"] = (themes[x.theme or "plain"] or 0) + 1
                    end
                end
                local n = math.max(1, began)
                local th = {}
                for k, v in pairs(themes) do th[#th + 1] = k .. " " .. v end
                table.sort(th)
                local lv = {}
                for k, v in pairs(lvCount) do lv[#lv + 1] = k end
                table.sort(lv)
                for i, k in ipairs(lv) do lv[i] = string.format("%d:%d", k, lvCount[k]) end
                print(string.format("    wave %d: began %d/%d, cleared %d, median %.0f s, hits %.1f, health hits %.1f (%.0f lost), rescues %.1f, healed %.1f, health at the clear %.0f, dashes %.2f/s (a run that began it; %s)",
                    w, began, #rs, cleared, median(times), hits / n, cracks / n, lost / n, rescues / n, shards / n,
                    hpEnd / math.max(1, ended), dashes / n, table.concat(th, ", ")))
                print(string.format("      grazes %.1f a run that began it, %.1f paid, %.1f meat (close calls: W56)",
                    grazes / n, gPaid / n, gMeat / n))
                print(string.format("      kills %.1f, dash-bite kills %.1f a run that began it; dashes %.1f, bite kills a dash %.2f (W65)",
                    kills / n, bites / n, dashN / n, bites / math.max(1, dashN)))
                if #lvls > 0 then
                    print(string.format("      levels gained by the end of the wave (runs that cleared it; level: runs): median %.0f, mean %.2f with the part of the next, %s", median(lvls), lvSum / #lvls, table.concat(lv, " ")))
                end
            end
            local reached, won, times, hits = 0, 0, {}, 0
            for _, r in ipairs(rs) do
                if r.boss.reached then
                    reached, hits = reached + 1, hits + r.boss.hits
                    if r.boss.won then won = won + 1; times[#times + 1] = r.boss.time end
                end
            end
            local stolen, bGrazes, runGrazes, runMeat = 0, 0, 0, 0
            for _, r in ipairs(rs) do
                stolen = stolen + (r.stolen or 0)
                bGrazes = bGrazes + ((r.boss.reached and r.boss.grazes) or 0)
                runGrazes, runMeat = runGrazes + (r.grazes or 0), runMeat + (r.grazeMeat or 0)
            end
            print(string.format("    boss 1: reached %d/%d, won %d, median fight %.0f s, hits %.1f, grazes %.1f; lifesteal healed %.1f a run", reached, #rs, won,
                median(times), hits / math.max(1, reached), bGrazes / math.max(1, reached), stolen / #rs))
            print(string.format("    grazes a run %.1f, their meat %.1f (close calls: W56)", runGrazes / #rs, runMeat / #rs))
            if Bg.TO >= 2 then
                -- The second boss (W60), and waves 5-8 summed: what a run
                -- that began wave 5 lost there, and each trophy's procs.
                local r2, w2, t2, h2 = 0, 0, {}, 0
                local began5, lost58, hits58, died58, procs = 0, 0, 0, 0, {}
                for _, r in ipairs(rs) do
                    if r.boss2.reached then
                        r2, h2 = r2 + 1, h2 + r.boss2.hits
                        if r.boss2.won then w2 = w2 + 1; t2[#t2 + 1] = r.boss2.time end
                    end
                    if r.waves[5] then
                        began5 = began5 + 1
                        for w = 5, 8 do
                            local x = r.waves[w]
                            if x then lost58, hits58 = lost58 + (x.lost or 0), hits58 + x.hits end
                        end
                        if r.result == "dead" and r.wave >= 5 and r.wave <= 8 and not r.boss2.reached then died58 = died58 + 1 end
                    end
                    for k, n in pairs(r.procs or {}) do procs[k] = (procs[k] or 0) + n end
                end
                print(string.format("    boss 2: reached %d/%d, won %d, median fight %.0f s, hits %.1f", r2, #rs, w2, median(t2), h2 / math.max(1, r2)))
                print(string.format("    waves 5-8 (the %d runs that began wave 5): health lost %.1f, hits %.1f, died there %d", began5,
                    lost58 / math.max(1, began5), hits58 / math.max(1, began5), died58))
                local pl = {}
                for k, n in pairs(procs) do pl[#pl + 1] = string.format("%s %.1f", k, n / math.max(1, began5)) end
                table.sort(pl)
                print("    trophy procs a run that began wave 5: " .. (#pl > 0 and table.concat(pl, ", ") or "none"))
            end
            -- The Pearls the runs pay (the Workshop's currency), by the wave
            -- they end in, and what the cheapest items cost (workshop.lua:
            -- 12 Gut I, 15 Teeth, Glands or Fins I, 20-30 a signature item I).
            local ended, afford = {}, { [12] = 0, [15] = 0, [27] = 0, [40] = 0 }
            for _, r in ipairs(rs) do
                local e = ended[r.wave] or { n = 0, pearls = 0, fish = 0 }
                ended[r.wave] = e
                e.n, e.pearls, e.fish = e.n + 1, e.pearls + (r.pearls or 0), e.fish + (r.kills or 0)
                for price in pairs(afford) do if (r.pearls or 0) >= price then afford[price] = afford[price] + 1 end end
            end
            local waves = {}
            for w in pairs(ended) do waves[#waves + 1] = w end
            table.sort(waves)
            local parts = {}
            for _, w in ipairs(waves) do
                local e = ended[w]
                parts[#parts + 1] = string.format("wave %d: %d runs, %.1f fish, %.1f Pearls", w, e.n, e.fish / e.n, e.pearls / e.n)
            end
            print("    Pearls by the wave a run ended in: " .. table.concat(parts, "; "))
            print(string.format("    runs paying at least 12 / 15 / 27 / 40 Pearls (the cheapest item; two cheap ones; a signature's second level): %d / %d / %d / %d of %d",
                afford[12], afford[15], afford[27], afford[40], #rs))
            local causes, order = {}, {}
            for _, r in ipairs(rs) do
                for k, n in pairs(r.causes or {}) do
                    if not causes[k] then causes[k] = 0; order[#order + 1] = k end
                    causes[k] = causes[k] + n
                end
            end
            table.sort(order, function(x, y) return causes[x] > causes[y] end)
            local parts = {}
            for _, k in ipairs(order) do parts[#parts + 1] = string.format("%s %.1f", k, causes[k] / #rs) end
            print("    what reached it (a run, dodged or not): " .. table.concat(parts, ", "))
        end
        summary(c, runs)
    end
    local tag = (Bg.TO >= 2 and ("-to" .. Bg.TO) or "") .. (os.getenv("LAB_TROPHY") and ("-" .. os.getenv("LAB_TROPHY")) or "")
    write("beginner-" .. skill:gsub("[^%w]", "_") .. tag .. ".json", J.encode(all))
end

-- The champions (champions.lua; W53, the owner, 2026-12-07: "rework the
-- attacks of the mini bosses to make them a bit more challenging"):
--   lovec lab champs [practised|beginner|<react>,<lapse>,<bite>] [seeds] [threat]
-- Each creature (LAB_CREATURE=<id> for one; else a new profile's) at each
-- champion's wave (3, 7, 11) with the ladder's mid build there (its cards
-- and levels: ladder.json; without it, the levels' stat buffs alone). The
-- wave's own swarm a few seconds, then its budget spent and its fish
-- thinned to CHAMP_KEEP (the back rows', as tests/test_champions.lua
-- keeps; the game's most at an arrival, Champions.MIN, left the lab's
-- player under the wave's back rows for minutes), untouchable till the
-- champion is in place; then mortal, whole, played by lab/beginner.lua's
-- player model at the skill, keeping within a bite of the champion
-- (B.player's close), till it is eaten (or the creature, or CAP s).
-- Measured a fight: its length, the health and chitin lost (to the
-- champion's own shots and body, and to the rest: its summons, the wave's
-- fish left), the hits, and whether the creature lived. LAB_CHAMP=<id> for
-- one champion; LAB_TRACE=1 prints each fight every 10 s.
local CHAMP_CAP, CHAMP_KEEP = 240, 3
function Step.champs(skill, seeds, threat)
    local Bg, P, Save, Swarm, Champions = require("beginner"), require("pace"), require("save"), require("swarm"), require("champions")
    Swarm.reinforce, Swarm.directSwarm = M.REAL.reinforce, M.REAL.directSwarm   -- (whole waves: the real swarm)
    skill, seeds, threat = skill or "practised", tonumber(seeds) or 8, tonumber(threat) or 0
    local list = {}
    if os.getenv("LAB_CREATURE") then
        list[1] = os.getenv("LAB_CREATURE")
    else
        local open = Creatures.unlocked(Save.defaults())
        for _, c in ipairs(Creatures.ORDER) do if open[c] then list[#list + 1] = c end end
    end
    local ladder = read("ladder.json") and J.decode(read("ladder.json"))
    local levels = levelsByWave()
    print(string.format("champions: skill %s, Threat %d, %d seeds, %s build", skill, threat, seeds,
        ladder and "the ladder's mid" or "a bare (levels only)"))
    local function median(t)
        table.sort(t)
        local n = #t
        if n == 0 then return 0 end
        return (n % 2 == 1) and t[(n + 1) / 2] or (t[n / 2] + t[n / 2 + 1]) / 2
    end
    local all = {}
    for _, id in ipairs(Champions.ORDER) do
      if not os.getenv("LAB_CHAMP") or os.getenv("LAB_CHAMP") == id then
        local w
        for n = 1, 12 do if Champions.forWave(n) == id then w = w or n end end
        all[id] = {}
        local times, champLost, otherLost, hits, lived, eaten = {}, {}, {}, {}, 0, 0
        for _, c in ipairs(list) do
            local build = { levels = levels[w], buffs = buffsFor(c, levels[w]), cards = {} }
            if ladder then build = paceBuild("mid", c, w, ladder, nil, levels) end
            for seed = 1, seeds do
                local g = P.start(c, w, build, seed, threat)
                local p = g.player
                local function still(s)
                    for _ = 1, math.floor(s / P.DT) do
                        p.invulnerable, g.hp, g.chitin = 1e9, g.stats.hpMax, g.stats.chitinMax
                        g.fireCooldown = math.huge
                        g:update(P.DT, {})
                        if g.mode ~= "playing" then return end
                    end
                end
                still(3)
                g.budgetLeft = 0
                local keep, most = {}, CHAMP_KEEP
                for _, a in ipairs(g.aliens) do
                    if a.slot and a.state == "formation" and #keep < most then keep[#keep + 1] = a end
                end
                g.aliens = keep
                for _ = 1, math.floor(6 / P.DT) do
                    if g.championAt and g.championAt.state == "formation" then break end
                    still(P.DT)
                end
                local e = g.championAt
                assert(e and e.champion == id, "champs: no " .. id .. " at wave " .. w)
                p.invulnerable, p.dashSafe = 0, 0
                g.hp, g.chitin, g.fireCooldown = g.stats.hpMax, g.stats.chitinMax, 0
                local play = Bg.player(g, skill, seed, true)       -- (close: it keeps within a bite of the champion)
                local t, last = 0, g.lastHit
                local row = { creature = c, seed = seed, champ = 0, other = 0, hits = 0, champHits = 0 }
                while g.mode == "playing" and not e.dead and t < CHAMP_CAP do
                    local before = (g.hp or 0) + (g.chitin or 0)
                    play()
                    t = t + Bg.DT
                    if os.getenv("LAB_TRACE") and math.floor(t / 10) ~= math.floor((t - Bg.DT) / 10) then
                        local n = 0
                        for _, a in ipairs(g.aliens) do if not a.dead then n = n + 1 end end
                        print(string.format("    t %3.0f: its health %.1f/%.1f %s at %.0f,%.0f; fish %d; you at %.0f,%.0f", t, e.hp, e.maxHp, e.state,
                            e.cx, e.cy, n, p.x, p.y))
                    end
                    if g.lastHit ~= last then
                        last = g.lastHit
                        local lost = math.max(0, before - (g.hp or 0) - (g.chitin or 0))
                        row.hits = row.hits + 1
                        row.causes = (row.causes or "") .. " " .. Game.causeCode(last)
                        -- (Its own: its body, and its shots, which before W53 carried
                        -- no mark of it: its type's, which no other fish then fired.)
                        if last and (last.champ or (last.kind == "shot" and last.who == e.type)) then
                            row.champ, row.champHits = row.champ + lost, row.champHits + 1
                        else
                            row.other = row.other + lost
                        end
                    end
                end
                row.time, row.eaten = t, e.dead and true or false
                row.lived = g.mode ~= "gameover" and g.mode ~= "rescue" and (g.hp or 0) > 0
                all[id][#all[id] + 1] = row
                if row.eaten then eaten = eaten + 1; times[#times + 1] = t end
                if row.lived then lived = lived + 1 end
                champLost[#champLost + 1], otherLost[#otherLost + 1], hits[#hits + 1] = row.champ, row.other, row.hits
                print(string.format("  %-11s %-12s seed %2d: %5.1f s %-5s %s  lost %3.0f to it (%d hits), %3.0f to the rest, %d hits; its health left %.0f%%;%s",
                    id, c, seed, t, row.eaten and "EATEN" or "-", row.lived and "lived" or "DIED ", row.champ, row.champHits, row.other, row.hits,
                    100 * math.max(0, e.hp) / e.maxHp, row.causes or ""))
            end
        end
        local function mean(xs) local s = 0; for _, x in ipairs(xs) do s = s + x end; return s / math.max(1, #xs) end
        print(string.format("%s (wave %d): eaten %d/%d, lived %d/%d, median fight %.0f s; lost to it %.1f (median %.0f), to the rest %.1f, hits %.1f (means a fight)",
            id, w, eaten, #champLost, lived, #champLost, median(times), mean(champLost), median({ unpack(champLost) }), mean(otherLost), mean(hits)))
      end
    end
    write(named("champs-" .. tostring(skill):gsub("[^%w]", "_")) .. ".json", J.encode(all))
end

-- The chaos of the later waves (lab/chaos.lua; W55, the owner, 2026-12-07:
-- "too much chaos to read"):
--   lovec lab chaos [practised|beginner|<react>,<lapse>,<bite>] [seeds] [threat]
-- Each creature (LAB_CREATURE=<id> for one; else a new profile's) at each
-- wave from 5 to 12 (LAB_WAVE=<n> for one), its theme as the seed's run
-- draws it, with the ladder's mid build there, played by the player model,
-- topped up so every wave plays out. Prints each run and, per wave, the
-- means (the length's median). LAB_SET sets constants for the run.
function Step.chaos(skill, seeds, threat)
    local Ch, Save, Swarm = require("chaos"), require("save"), require("swarm")
    Swarm.reinforce, Swarm.directSwarm = M.REAL.reinforce, M.REAL.directSwarm   -- (whole waves: the real swarm)
    -- LAB_SET="beat.SCHOOLS=3;beat.SPEED=1": a module's constants for this run
    -- (numbers; the tuning of the structured waves, beat.lua).
    for mod, key, val in (os.getenv("LAB_SET") or ""):gmatch("([%w_]+)%.([%w_]+)=([^;]+)") do
        require(mod)[key] = tonumber(val) or val
        print(string.format("  set %s.%s = %s", mod, key, val))
    end
    skill, seeds, threat = skill or "practised", tonumber(seeds) or 4, tonumber(threat) or 0
    local list = {}
    if os.getenv("LAB_CREATURE") then
        list[1] = os.getenv("LAB_CREATURE")
    else
        local open = Creatures.unlocked(Save.defaults())
        for _, c in ipairs(Creatures.ORDER) do if open[c] then list[#list + 1] = c end end
    end
    local ladder = read("ladder.json") and J.decode(read("ladder.json"))
    local levels = levelsByWave()
    print(string.format("chaos: skill %s, Threat %d, %d seeds, %s build; waves %d-%d", tostring(skill), threat, seeds,
        ladder and "the ladder's mid" or "a bare (levels only)", Ch.FROM, Ch.TO))
    local rows = {}
    for _, c in ipairs(list) do
        for w = Ch.FROM, Ch.TO do
            if not os.getenv("LAB_WAVE") or tonumber(os.getenv("LAB_WAVE")) == w then
                local build = { levels = levels[w], buffs = buffsFor(c, levels[w]), cards = {} }
                if ladder then build = paceBuild("mid", c, w, ladder, nil, levels) end
                for seed = 1, seeds do
                    local r = Ch.wave(c, w, build, seed, skill, threat)
                    rows[#rows + 1] = r
                    print(string.format("  %-12s wave %2d seed %2d %-11s %5.1f s %s  shots %4.1f/%3d  fired %4.1f/s  free %4.1f/%3d  hits %2d (%3.0f lost)  dash-dodged %3d  dashes %3d  kills %4d",
                        c, w, seed, r.theme, r.time, r.cleared and "clear" or "STUCK", r.shotSum / math.max(1, r.ticks), r.shotPeak,
                        r.fired / math.max(1e-6, r.time), r.freeSum / math.max(1, r.ticks), r.freePeak, r.hits, r.lost, r.dodged,
                        r.dashes, r.kills))
                end
            end
        end
    end
    Ch.print(rows)
    write(named("chaos-" .. tostring(skill):gsub("[^%w]", "_") .. (os.getenv("LAB_KEEP") and "-keep" or "")) .. ".json", J.encode(rows))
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
        Step[mode](args[2] and tonumber(args[2]) or args[2], args[3] and tonumber(args[3]), args[4] and tonumber(args[4]))
    elseif mode == "time" then
        local t0 = love.timer.getTime()
        local r = M.measure("spitfin", 4, { cards = {} }, "school")
        print(string.format("one measurement (school, %d s of game time): %.3f s; %.2f hp/s, %.2f kills/s",
            M.WARMUP + M.T, love.timer.getTime() - t0, r.dps, r.kps))
    elseif mode == "probe" then
        local creature, w = args[2] or "spitfin", tonumber(args[3] or 4)
        local cards, trophies = {}, {}
        for i = 4, #args do
            local tr = args[i]:match("^trophy:([%w_:]+)$")
            if tr then
                trophies[#trophies + 1] = tr
            else
                local id, tier = args[i]:match("^([%w_]+):?(%d*)$")
                cards[#cards + 1] = { id, tonumber(tier) or 1 }
            end
        end
        for _, kind in ipairs({ "duel", "school" }) do
            local r = M.measure(creature, w, { cards = cards, trophies = trophies }, kind)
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
