-- Reef Reaper -- the lab's beginner yardstick (`lovec lab beginner`; the
-- owner, 2026-12-06: "The game still needs to have the first boss be beatable
-- by a beginning run"). A new player's first run, through the real game from
-- the title to the first boss's fall (or the creature's death):
--   * a new profile (save.lua Save.defaults): an empty Workshop, its gating
--     (milestones.lua closed systems, locked keystones and expansions, no
--     perks), at Threat 0, with the creature the title offers first
--     (creatures.lua DEFAULT) unless another is named;
--   * every pick its first offer, the shop's leftmost card it can afford
--     until none is (no upgrades, no rerolls), the first tide;
--   * mortal: it takes hits like a person, through a player model that
--     dodges imperfectly (below). Deterministic: a fixed seed per run.
--
-- The player model. It sees what a person sees drawn (the shots, the moving
-- fish, a boss's body and charge lane, the telegraphs: the bot's danger
-- picture, bot/main.lua, with a smaller margin), and every B.DECIDE s
-- chooses one of nine moves (eight ways and staying put): the safest that
-- also brings it toward its goal (meat close by, else a fighting place under
-- the nearest fish, or under the boss's nearest part it can hurt).
--   * Reaction: a decision takes effect skill.react s after the moment it was
--     made from (a queue), so a shot that needs a quicker answer lands.
--   * Lapses: on skill.lapse of its decisions it looks only at its goal, not
--     at the threats (a person's eye on the meat or the target).
--   * It dashes (untouchable) when it looks and sees a hit coming on its
--     way (or no move is safe), and bites: with no threat near, a dash at a
--     fish within its reach every skill.bite s. It uses the Jaw on a
--     rescue's prompt or on a big school.
-- Skills (B.SKILLS) set react, lapse and bite. Limits: no learning; no
-- reading of a fish's wind-up beyond what the bot reads; aim is the game's
-- own auto-aim; a pick is never chosen for the build; it kills more slowly
-- than the owner (wave 1 at c876d02: 87 s, theirs 54-62 s), so it spends
-- longer in each wave. And a boss's arms (the first boss's lash, stab,
-- sting and grab) are not in its picture: it dies to the first boss within
-- about 13 s whatever the boss's health, so it cannot judge that fight.
-- A yardstick to compare the game against itself (before and after a
-- change), not a person.
--
-- To the second boss (W60: the boss trophies, which come after the first):
-- LAB_TO=2 plays on through waves 5-8 to the second boss's fall (B.TO),
-- and LAB_TROPHY=<id> takes that trophy at its boss's pick (put first in
-- the row when the pick did not deal it; else the row's first is taken).

local B = {}

B.DT = 1 / 120
B.DECIDE = 0.1                                   -- s between decisions
B.CAP = 1800                                     -- s of game time before a run is called stuck
B.TO = tonumber(os.getenv("LAB_TO") or "") or 1  -- the bosses a run plays to (LAB_TO)
B.HORIZONS = { 0.08, 0.18, 0.32, 0.5 }
B.MARGIN = 4                                     -- px of room it wants around a threat
-- Calibrated by outcome on the owner's own logged runs (2026-12-06, the
-- playtest folder's waves-v1.csv: Threat 0, a new profile, the Spitfin).
-- At a242ab3 (before the fish factor) they cleared wave 1 in 1 of 18 runs;
-- at c876d02 (the factor) they cleared it in both of their two latest runs
-- with no layer lost and died in wave 2 after 31 and 39 s; they dash about
-- 0.3-0.5 times a second. "beginner" reproduces the first (wave 1 cleared
-- in 1 of 16 seeds at a242ab3; 0.25 dashes a second), "practised" the
-- second (16 of 16 clear wave 1 at c876d02 with 0.1 hits; 12 of 16 die in
-- wave 2). react, lapse and bite are the model's knobs, fitted to those
-- outcomes, not a person's measured reaction time.
B.SKILLS = {
    beginner  = { react = 0.10, lapse = 0.07, bite = 3 },
    practised = { react = 0.00, lapse = 0.00, bite = 3 },
}

-- A skill by name, or "react,lapse[,bite]" (numbers) for one of your own.
function B.skill(name)
    name = name or "beginner"
    if B.SKILLS[name] then return B.SKILLS[name] end
    local r, l, bite = tostring(name):match("^([%d.]+),([%d.]+),?([%d.]*)$")
    assert(r, "beginner: no skill " .. tostring(name))
    return { react = tonumber(r), lapse = tonumber(l), bite = tonumber(bite) }
end

local DIRS = { { 0, 0 } }
for k = 0, 7 do
    local a = k * math.pi / 4
    DIRS[#DIRS + 1] = { math.cos(a), math.sin(a) }
end

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

-- How dangerous moving along (dx, dy) is, for a move that starts lead s from
-- now at (sx, sy) (where its last choice takes it meanwhile): every threat
-- seen now and carried on its way lead + tau s (the bot's picture, looked at
-- ahead as a person anticipates a shot already flying).
local function danger(g, dx, dy, lead, sx, sy)
    local Boss = require("boss")
    local p, W = g.player, g.world
    local speed = g.stats.moveSpeed
    local pcx, pcy = sx, sy
    local M = B.MARGIN
    local total = 0
    for _, h in ipairs(B.HORIZONS) do
        local x = clamp(pcx + dx * speed * h, W.left + p.w / 2, W.right - p.w / 2)
        local y = clamp(pcy + dy * speed * h, W.ceiling + p.h / 2, W.zoneBottom - p.h / 2)
        local tau = lead + h
        local weight = 1 / h
        for _, b in ipairs(g.bullets) do
            if b.owner == "alien" then
                local bx = b.x + b.w / 2 + (b.vx or 0) * tau
                local by = b.y + b.h / 2 + (b.vy or 0) * tau
                local rx, ry = (p.w + b.w) / 2 + M, (p.h + b.h) / 2 + M
                local ax, ay = math.abs(bx - x), math.abs(by - y)
                if ax < rx and ay < ry then
                    total = total + 10 * weight
                elseif ax < rx * 2.2 and ay < ry * 2.2 then
                    total = total + 0.6 * weight
                end
            end
        end
        for _, a in ipairs(g.aliens) do
            if a.cx and a.state ~= "queued" and a.state ~= "warping" then
                local moving = a.state ~= "formation"
                local ax = a.cx + (moving and (a.vx or 0) * tau or 0)
                local ay = a.cy + (moving and (a.vy or 0) * tau or 0)
                local rx, ry = (p.w + a.w) / 2 + M, (p.h + a.h) / 2 + M
                local ex, ey = math.abs(ax - x), math.abs(ay - y)
                if ex < rx and ey < ry then
                    total = total + 10 * weight
                elseif ex < rx * 2 and ey < ry * 2 then
                    total = total + 0.5 * weight
                end
            end
            if a.type == "hookfang" and (a.state == "locking" or a.state == "rushing") and a.laneX then
                if math.abs(x - a.laneX) < (a.w + p.w) / 2 + M and y > a.cy - a.h then total = total + 10 * weight end
            elseif a.champion and a.state == "lungetell" and a.lungeAim then   -- (the Lantern Tyrant's lane: champions.lua)
                local lx, ly = math.cos(a.lungeAim), math.sin(a.lungeAim)
                local u = (x - a.cx) * lx + (y - a.cy) * ly
                if u > 0 and math.abs((x - a.cx) * ly - (y - a.cy) * lx) < (a.w + p.w) / 2 + M then total = total + 10 * weight end
            elseif a.type == "riftworm" and (a.state == "rifttell" or a.state == "riftstrike") then
                local reach = a.fullH or 120
                if math.abs(x - a.cx) < (a.w + p.w) / 2 + M and y + p.h / 2 > W.bottom - reach - M then
                    total = total + 10 * weight
                end
            end
        end
        if g.boss and g.boss.entering and g.boss.entering <= 0
           and Boss.hitTest(g.boss, x - p.w / 2 - M, y - p.h / 2 - M, p.w + 2 * M, p.h + 2 * M) then
            total = total + 10 * weight
        end
        local G = g.shadow and g.shadow.gape
        if G and G.stage == "tell" and math.abs(x - G.x) > G.half - p.w / 2 - M then total = total + 10 * weight end
        for _, c in ipairs(g.clouds or {}) do
            if c.kind == "venom" then
                local ddx, ddy = x - c.x, y - c.y
                local r = c.r + p.w / 2 + M
                if ddx * ddx + ddy * ddy < r * r then total = total + 10 * weight end
            end
        end
        local L = g.boss and g.boss.lane
        if L then
            local lx, ly = L.x1 - L.x0, L.y1 - L.y0
            local len2 = math.max(1, lx * lx + ly * ly)
            local u = math.max(0, math.min(1, ((x - L.x0) * lx + (y - L.y0) * ly) / len2))
            local qx, qy = L.x0 + lx * u - x, L.y0 + ly * u - y
            local r = L.w / 2 + p.w / 2 + M
            if qx * qx + qy * qy < r * r then total = total + 10 * weight end
        end
    end
    return total
end

-- Where it wants to be: meat close by, else under the nearest fish (the Eel
-- and the dash-or-aura creatures closer), else under the boss's nearest
-- part it can hurt. close: under a champion it keeps within its dash's
-- reach, to bite it (the champions' lab step: B.player's close).
local function goal(g, creature, close)
    local Boss, Creatures, Game = require("boss"), require("creatures"), require("game")
    local p, W = g.player, g.world
    local px, py = p.x + p.w / 2, p.y + p.h / 2
    local jawGun = Creatures.get(creature).jawWeapon
    local hunter = creature == "harpoon_eel" or creature == "anglerfish" or jawGun
    local low = W.zoneBottom - p.h - 40
    local best, bx, by = 200 * 200, nil, nil
    for _, k in ipairs(g.pickups or {}) do
        if k.kind == "meat" or k.kind == "shield" then
            local d = (k.cx - px) ^ 2 + (k.cy - py) ^ 2
            if d < best then best, bx, by = d, k.cx, k.cy end
        end
    end
    if bx then return bx, by, nil end
    local target, td = nil, math.huge
    for _, a in ipairs(g.aliens) do
        if a.cx and a.state ~= "queued" and a.state ~= "warping" then
            local d = hunter and ((a.cx - px) ^ 2 + (a.cy - py) ^ 2) or (a.cx - px) ^ 2 + 0.2 * (a.cy - py) ^ 2
            if d < td then target, td = a, d end
        end
    end
    if target then
        if close and target.champion then
            return target.cx, math.min(low, target.cy + 0.7 * g.stats.dashDistance), target
        end
        if creature == "harpoon_eel" then return target.cx, target.cy + 110, target end
        if creature == "anglerfish" then return target.cx, target.cy + 70, target end
        if jawGun then return target.cx, math.min(low, target.cy + Game.JAW_RANGE * 0.55), target end
        return target.cx, low, target
    end
    if g.boss and g.boss.cx then
        local part = (g.boss.entering or 0) <= 0 and Boss.nearestVulnerable(g.boss, px, py, 4000)
        local tx, ty = g.boss.cx, g.boss.cy
        if part then
            local qx, qy, qw, qh = Boss.box(g.boss, part)
            tx, ty = qx + qw / 2, qy + qh / 2
        end
        local under
        if creature == "anglerfish" then
            local half = 40
            if part then half = select(4, Boss.box(g.boss, part)) / 2 end
            under = half + Game.auraReach(g) * 0.6
        elseif jawGun then
            under = Game.JAW_RANGE * 0.55
        else
            under = (creature == "harpoon_eel") and 300 or 110
        end
        return tx, hunter and (ty + under) or low, { cx = tx, cy = ty }
    end
    return W.w / 2, low, nil
end

local function axis(v)
    if v > 0.38 then return 1 elseif v < -0.38 then return -1 end
    return 0
end

-- One decision from the state as it is now (applied skill.react s later;
-- plan: the move it last chose, which carries it on meanwhile).
local function decide(g, creature, rng, skill, plan, mem)
    local Creatures = require("creatures")
    local p = g.player
    local px, py = p.x + p.w / 2, p.y + p.h / 2
    if g.mode == "rescue" then return { bomb = true } end
    local b = g.boss
    if b and b.embrace and (g.dashCharges or 0) >= 1 then          -- (the Dread Squid's Embrace: bite its eye)
        local dx, dy = b.cx - px, b.cy - py
        local l = math.max(1e-6, math.sqrt(dx * dx + dy * dy))
        return { moveX = dx / l, moveY = dy / l, dash = true }
    end
    local gx, gy, target = goal(g, creature, mem.close)
    local looks = rng:random() >= skill.lapse
    local W, speed = g.world, g.stats.moveSpeed
    local mx, my = (plan and plan.moveX) or 0, (plan and plan.moveY) or 0
    local ml = math.sqrt(mx * mx + my * my)
    if ml > 1 then mx, my = mx / ml, my / ml end
    local sx = clamp(px + mx * speed * skill.react, W.left + p.w / 2, W.right - p.w / 2)
    local sy = clamp(py + my * speed * skill.react, W.ceiling + p.h / 2, W.zoneBottom - p.h / 2)
    local bestScore, best, bestDanger = math.huge, DIRS[1], 0
    for _, d in ipairs(DIRS) do
        local dz = looks and danger(g, d[1], d[2], skill.react, sx, sy) or 0
        local nx = sx + d[1] * speed * 0.2
        local ny = sy + d[2] * speed * 0.2
        local dist = math.sqrt((gx - nx) ^ 2 + (gy - ny) ^ 2)
        local score = dz * 4 + dist * 0.02
        if score < bestScore then bestScore, best, bestDanger = score, d, dz end
    end
    local input = { moveX = axis(best[1]), moveY = axis(best[2]) }
    -- The dash (untouchable while it lasts), as a person uses it: through a
    -- hit it sees coming on the way it is going (or that no move escapes),
    -- and, with no threat near, a bite at a fish within its reach every
    -- skill.bite s.
    local ready = (g.dashCharges or 0) >= 1
    local hit = 10 / B.HORIZONS[2]
    if looks and ready then
        local onPlan = (mx == 0 and my == 0) and danger(g, 0, 0, skill.react, sx, sy)
            or danger(g, mx, my, skill.react, sx, sy)
        if bestDanger >= hit or onPlan >= hit then
            input.dash = true
        elseif skill.bite and target and target.cx and (mem.biteAt or -math.huge) + skill.bite <= g.run.time
               and (target.cx - px) ^ 2 + (target.cy - py) ^ 2 <= (0.9 * g.stats.dashDistance) ^ 2 then
            local dx, dy = target.cx - px, target.cy - py
            local l = math.max(1e-6, math.sqrt(dx * dx + dy * dy))
            input.moveX, input.moveY, input.dash = dx / l, dy / l, true
            mem.biteAt = g.run.time
        end
    end
    if creature == "harpoon_eel" and target and target.cx and (g.dashCharges or 0) >= 1 then
        local dx, dy = target.cx - px, target.cy - py
        local d2 = dx * dx + dy * dy
        local reach = target.hp and 160 or 340
        if d2 < reach * reach then
            local l = math.max(1, math.sqrt(d2))
            input.moveX, input.moveY = axis(dx / l), axis(dy / l)
            input.dash = true
        end
    end
    local jawGun = Creatures.get(creature).jawWeapon and (#g.aliens > 0 or g.boss ~= nil)
    if (g.bombCharges or 0) >= 1 and (jawGun or #g.aliens > 10) then input.bomb = true end
    return input
end

-- The dash's clock: it only rises when a dash begins.
local function dashClock(g) return g.player.dashTimer or 0 end

-- LAB_PERKS=harpoon_tip[,...]: perks a new profile lacks, added to set (to
-- measure one: W74's Explosive Bite). The set, or nil when it stays empty.
function B.withPerks(set)
    local extra = os.getenv("LAB_PERKS")
    if not extra then return set end
    set = set or {}
    for id in extra:gmatch("[^,%s]+") do set[id] = true end
    return set
end

-- LAB_CARDS=pounding_heart:3[,...]: cards grown from the run's start, each at
-- its tier (to measure one: W80's Heart, which a run reaches only at its
-- second molt).
function B.giveCards(g)
    local list = os.getenv("LAB_CARDS")
    if not list then return end
    local Pool = require("pool")
    for id, tier in list:gmatch("([%a_]+):?(%d*)") do
        assert(require("cards").DEFS[id], "no card " .. id)
        Pool.take(g, id)
        for _ = 2, tonumber(tier) or 1 do Pool.upgrade(g, id) end
    end
    require("game").applyUpgrades(g)
end

-- A new profile's run at Threat 0 (gating and an empty Workshop).
local function newRun(creature, seed, threat)
    local Game, Save, Milestones, Creatures = require("game"), require("save"), require("milestones"), require("creatures")
    local profile = Save.defaults()
    local g = Game.new({ seed = seed })
    g:setTrees({}, {})
    g:setUnlocked(Creatures.unlocked(profile))
    g:setLockedItems(Milestones.locked(profile))
    g:setPerks(B.withPerks(Milestones.perks(profile)))
    g:setGates(Milestones.closed(profile))
    g:setThreat(threat or 0)
    g:setCreature(creature or Creatures.DEFAULT)
    g:keypressed("return")
    B.giveCards(g)
    return g
end

-- One run. Returns { result = "won" | "dead" | "stuck", waves = { [w] =
-- { time, hits (that cost a layer, a rescue or the run), cracks, rescues,
-- shards (layers regained), dashes, theme, done, levels (the run's levels at its
-- draft after the wave) } }, boss = { reached, won,
-- time, hits, ... }, wave (the wave it ended in), time, causes (what reached
-- it, dodged or not), cause (of death), kills, cleared (waves), pearls (what
-- the run pays: save.lua Save.payout) }.
-- The player model at skillName playing g (seeded by seed): a function that
-- plays one tick (B.DT) of g in play, deciding and reacting as above.
-- (The champions' lab step plays it too, close: lab/main.lua Step.champs.)
function B.player(g, skillName, seed, close)
    local RNG = require("rng")
    local skill = B.skill(skillName)
    local rng = RNG.new(seed * 7919 + 31)
    local queue, input, mem = {}, {}, { close = close }
    local t, nextDecide = 0, 0
    return function()
        if t >= nextDecide then
            local plan = queue[#queue] and queue[#queue].input or input
            queue[#queue + 1] = { at = t + skill.react, input = decide(g, g.creatureId, rng, skill, plan, mem) }
            nextDecide = t + B.DECIDE
        end
        while queue[1] and queue[1].at <= t do
            input = table.remove(queue, 1).input
            input.fresh = true
        end
        local send = { moveX = input.moveX, moveY = input.moveY }
        if input.fresh then send.dash, send.bomb, input.fresh = input.dash, input.bomb, nil end
        g:update(B.DT, send)
        t = t + B.DT
    end
end

function B.run(creature, seed, skillName, threat)
    local Game = require("game")
    local g = newRun(creature, seed, threat)
    local out = { creature = g.creatureId, seed = seed, skill = skillName or "beginner", waves = {}, boss = {} }
    local play = B.player(g, skillName, seed)
    local t = 0
    -- (W52: a hit costs chitin, health or both; "cracks" counts the hits
    -- that cost health, lost the health they took.)
    local function counts()
        local c = g.run.hits and g.run.hits.counts or {}
        local soaked = c["cracked chitin"] or 0
        local cracks, rescues = (c["chitin+health"] or 0) + (c["health"] or 0), c["a rescue (the Jaw or Gorge)"] or 0
        local taken = g.run.hits and g.run.hits.taken
        return soaked + cracks + rescues + (c["fatal"] or 0), cracks, rescues, taken and taken.health or 0
    end
    local cur
    local function open(kind, w)
        local h, c, r, l = counts()
        local z = g.run.grazes or {}
        cur = { kind = kind, wave = w, t0 = t, h0 = h, c0 = c, r0 = r, l0 = l, shards = 0, dashes = 0,
            theme = g.run.themes and g.run.themes[w] or nil, z0 = z.n or 0, zp0 = z.paid or 0, zm0 = z.meat or 0,
            b0 = g.run.bites or 0, k0 = g.run.kills or 0 }
    end
    local function close(done)
        if not cur then return end
        local h, c, r, l = counts()
        local row = { time = t - cur.t0, hits = h - cur.h0, cracks = c - cur.c0, rescues = r - cur.r0, lost = l - cur.l0,
            hpEnd = g.hp,
            shards = cur.shards, dashes = cur.dashes, theme = cur.theme, done = done }
        local z = g.run.grazes or {}                           -- (close calls: game.lua Game.grazed, W56)
        row.grazes, row.grazesPaid, row.grazeMeat = (z.n or 0) - cur.z0, (z.paid or 0) - cur.zp0, (z.meat or 0) - cur.zm0
        row.bites, row.kills = (g.run.bites or 0) - cur.b0, (g.run.kills or 0) - cur.k0   -- (bite kills, all kills: W65)
        if cur.kind == "boss" then
            local key = out.boss.reached and "boss2" or "boss"
            out[key] = row
            row.reached, row.won = true, done
        else
            out.waves[cur.wave] = row
        end
        cur = nil
    end
    while t < B.CAP * B.TO do
        local m = g.mode
        if m == "victory" or m == "gameover" then break end
        if (g.run.bosses or 0) >= B.TO then break end
        if m == "draft" then
            local want = os.getenv("LAB_TROPHY")
            if want and g.draft.kind == "trophy" and #g.draft.offers > 0 then
                local card = "trophy:" .. want
                local T = require("trophies")
                if T.DEFS[want] and T.DEFS[want].boss == T.bossOf(g.trophyFrom) and not T.has(g, want) then
                    g.draft.offers[1] = card
                end
            end
            local row = out.waves[g.wave]                      -- (the levels gained by the wave's clear, its meat pull in)
            if row and not row.levels then
                row.levels = g.level - 1
                row.levelsExact = g.level - 1 + g.xp / Game.levelNeed(g.level, g.wave, g.threat or 0)   -- (the part of the next, too)
            end
            if #g.draft.offers > 0 then g:draftPick(1) else g:draftSkip() end
        elseif m == "shop" then
            local Shop = Game.Shop
            for _ = 1, 6 do
                local pick
                for i in ipairs(g.shop.offers) do
                    if not pick and Shop.offerPrice(g, i) <= (g.purse or 0) then pick = i end
                end
                if not pick or not g:shopBuy(pick) then break end
            end
            g:shopLeave()
        elseif m == "descent" then
            g:chooseDescent(1)
        elseif m == "tide" then
            g:chooseTide(1)
        elseif m == "paused" then
            g:keypressed("p")
        else
            local kind = g.boss and "boss" or "wave"
            if m == "playing" and (not cur or cur.kind ~= kind or cur.wave ~= g.wave) then
                close(cur and cur.kind == "boss")
                open(kind, g.wave)
            end
            if m == "waveclear" and cur and cur.kind == "wave" then close(true) end
            local s0, d0 = g.hp or 0, dashClock(g)
            play()
            if cur and dashClock(g) > d0 then cur.dashes = cur.dashes + 1 end
            if cur and (g.hp or 0) > s0 then cur.shards = cur.shards + (g.hp - s0) end   -- (health healed: W52)
            t = t + B.DT
        end
    end
    if cur then close(cur.kind == "boss" and (g.run.bosses or 0) >= (out.boss.reached and 2 or 1) or false) end
    if (g.run.bosses or 0) >= 1 then out.boss.won = true end
    if (g.run.bosses or 0) >= 2 and out.boss2 then out.boss2.won = true end
    out.boss2 = out.boss2 or {}
    out.result = ((g.run.bosses or 0) >= B.TO) and "won" or ((t >= B.CAP * B.TO) and "stuck" or "dead")
    out.bosses = g.run.bosses or 0
    out.trophies = {}                                        -- (W60: what it took, and how often each fired)
    for _, id in ipairs(g.run.trophies or {}) do out.trophies[#out.trophies + 1] = id end
    out.grafts = g.run.grafts and table.concat(g.run.grafts, " ") or nil   -- (a build from before W60)
    out.procs = {}
    for k, n in pairs(g.run.trophyProcs or {}) do out.procs[k] = n end
    out.wave, out.time, out.level = g.wave, t, g.level
    out.kills, out.cleared = g.run.kills or 0, g.run.wavesCleared or 0   -- (and the Pearls the run pays at its end: the Workshop's currency)
    out.pearls = require("save").payout(g.run)
    out.stolen = g.run.stolen or 0                           -- (the Tiger's lifesteal: health.lua)
    out.grazes, out.grazeMeat = g.run.grazes and g.run.grazes.n or 0, g.run.grazes and g.run.grazes.meat or 0   -- (W56)
    out.causes = {}                                          -- (what reached it, dodged or not: logHit's causes)
    for k, n in pairs(g.run.hits and g.run.hits.causes or {}) do out.causes[k] = n end
    out.cause = (out.result == "dead") and Game.causeCode(g.run.cause or g.lastHit) or ""
    return out
end

return B
