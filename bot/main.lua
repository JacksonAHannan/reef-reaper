-- Reef Reaper -- the balance bot: plays whole runs headless and reports.
-- (research/items-design.md, "Proof: the bot".)
--
--   runtime\love-11.5-win64\lovec.exe bot levels [creature|all] [seeds] [threat] [mortal]
--       Level-ups and picks per run: tunes the growth curve (the target is
--       about 16 item picks a run). Invulnerable unless "mortal".
--   runtime\love-11.5-win64\lovec.exe bot sweep [seeds]
--       Every creature at Threat 0, 5 and 10, invulnerable and mortal:
--       reports any crash with its stack and keeps going. Exit 1 on a crash.
--   runtime\love-11.5-win64\lovec.exe bot balance <label> [creature|all] [runs] [threat] [firstSeed] [build]
--       Mortal runs, played as well as the bot can, with random picks and
--       tides; one CSV line per run in bot/reports/<label>.csv (the raw data),
--       and every pick's offers and choice in <label>-offers.csv. "build":
--       the build bot, taking the card that best fits what it has grown.
--   runtime\love-11.5-win64\lovec.exe bot pace [creature|all] [seeds] [floor]
--       Invulnerable runs: seconds per fish wave and how long the swarm sat
--       thin waiting on spawns; "floor" kills each fish on arrival.
--   runtime\love-11.5-win64\lovec.exe bot keystones [creature|all] [seeds] [threat]
--       Invulnerable build-bot runs to the second boss's spoils (W60: the
--       keystone gate, pool.lua Pool.KEYSTONE_RANK): the families' ranks
--       there, and how many family keystones a gate at rank 4 or 3 opens.
--   runtime\love-11.5-win64\lovec.exe bot report [label ...]
--       Reads those CSVs and writes research/balance-report.md: win rate,
--       waves reached and run length per creature, and each item's lift
--       (waves reached and wins with it held against without).
--
-- How it plays (mortal): every few ticks it tries nine moves (eight ways and
-- staying put) and, for each, projects every enemy shot and moving fish at
-- four short horizons; a move that would touch one scores badly, a near miss
-- a little. Then a pull: spitters line up under a fish low in the zone, the
-- Harpoon Eel and the Anglerfish close in (the Eel dashes into fish), meat
-- draws it when the way is safe. It dashes away when no move is safe (a
-- dash is untouchable), uses the Jaw in the rescue window and on big
-- schools, upgrades a held item a third of the time and otherwise takes a
-- random offer (random picks spread the samples over every item), and
-- takes a random tide.
--
-- It has found five crashes and a softlock so far (df5f479, 762c8d3,
-- b5da51b, 9bd1c63; c925bc6's fuzz).

local function repoRoot()
    local src = love.filesystem.getSource():gsub("[/\\]+$", "")
    return src:match("^(.*)[/\\][^/\\]+$") or "."
end

local DT = 1 / 120
local MAX_GAME_TIME = 3600         -- seconds of game time before a run is called stuck
local DECIDE_EVERY = 3             -- ticks between decisions (40 a second)
local HORIZONS = { 0.08, 0.18, 0.32, 0.5 }
local MARGIN = 7                   -- px of room it wants around a threat
local DIRS = { { 0, 0 } }
for k = 0, 7 do
    local a = k * math.pi / 4
    DIRS[#DIRS + 1] = { math.cos(a), math.sin(a) }
end

local Game, Creatures, RNG, Pool, Boss, Cards

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

-- How dangerous moving along (dx, dy) is now: hits at short horizons count
-- most, near misses a little.
local function danger(g, dx, dy)
    local p, W = g.player, g.world
    local speed = g.stats.moveSpeed
    local pcx, pcy = p.x + p.w / 2, p.y + p.h / 2
    local total = 0
    for _, tau in ipairs(HORIZONS) do
        local x = clamp(pcx + dx * speed * tau, W.left + p.w / 2, W.right - p.w / 2)
        local y = clamp(pcy + dy * speed * tau, W.ceiling + p.h / 2, W.zoneBottom - p.h / 2)
        local weight = 1 / tau
        for _, b in ipairs(g.bullets) do
            if b.owner == "alien" then
                local bx = b.x + b.w / 2 + (b.vx or 0) * tau
                local by = b.y + b.h / 2 + (b.vy or 0) * tau
                -- A boss's curving shot along its arc, as a person sees it
                -- bend (boss.lua pat.turn); a braking pollen shot where it
                -- will hang.
                local pat = b.pat
                if pat and pat.turn and pat.turn ~= 0 then
                    local v = math.sqrt((b.vx or 0) ^ 2 + b.vy ^ 2)
                    local a0 = math.atan2(b.vy, b.vx or 0)
                    local r = v / pat.turn
                    bx = b.x + b.w / 2 + r * (math.sin(a0 + pat.turn * tau) - math.sin(a0))
                    by = b.y + b.h / 2 - r * (math.cos(a0 + pat.turn * tau) - math.cos(a0))
                elseif pat and pat.wait and not pat.waited then
                    local left = math.max(0, (pat.stop or 0) - (pat.t or 0))
                    local k = math.min(tau, left) * 0.5
                    bx = b.x + b.w / 2 + (b.vx or 0) * k
                    by = b.y + b.h / 2 + (b.vy or 0) * k
                end
                local rx, ry = (p.w + b.w) / 2 + MARGIN, (p.h + b.h) / 2 + MARGIN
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
                local rx, ry = (p.w + a.w) / 2 + MARGIN, (p.h + a.h) / 2 + MARGIN
                local ex, ey = math.abs(ax - x), math.abs(ay - y)
                if ex < rx and ey < ry then
                    total = total + 10 * weight
                elseif ex < rx * 2 and ey < ry * 2 then
                    total = total + 0.5 * weight
                end
            end
        end
        if g.boss and g.boss.entering and g.boss.entering <= 0
           and Boss.hitTest(g.boss, x - p.w / 2 - MARGIN, y - p.h / 2 - MARGIN, p.w + 2 * MARGIN, p.h + 2 * MARGIN) then
            total = total + 10 * weight
        end
        -- The content pass's telegraphs, as a person sees them drawn: a
        -- Hookfang's locked lane (and its rush), a Riftworm's seam up from the
        -- seabed, the gape's jaws outside the safe lane, an arming venom cloud.
        for _, a in ipairs(g.aliens) do
            if a.type == "hookfang" and (a.state == "locking" or a.state == "rushing") and a.laneX then
                if math.abs(x - a.laneX) < (a.w + p.w) / 2 + MARGIN and y > a.cy - a.h then
                    total = total + 10 * weight
                end
            elseif a.type == "riftworm" and (a.state == "rifttell" or a.state == "riftstrike") then
                local reach = a.fullH or 120
                if math.abs(x - a.cx) < (a.w + p.w) / 2 + MARGIN and y + p.h / 2 > W.bottom - reach - MARGIN then
                    total = total + 10 * weight
                end
            end
        end
        local G = g.shadow and g.shadow.gape
        if G and G.stage == "tell" and math.abs(x - G.x) > G.half - p.w / 2 - MARGIN then
            total = total + 10 * weight
        end
        for _, c in ipairs(g.clouds or {}) do
            if c.kind == "venom" then
                local dx, dy = x - c.x, y - c.y
                local r = c.r + p.w / 2 + MARGIN
                if dx * dx + dy * dy < r * r then total = total + 10 * weight end
            end
        end
        -- A boss's charge lane (boss.lua b.lane), as a person sees it drawn:
        -- the band from the boss to where it will lunge.
        local L = g.boss and g.boss.lane
        if L then
            local dx, dy = L.x1 - L.x0, L.y1 - L.y0
            local len2 = math.max(1, dx * dx + dy * dy)
            local u = math.max(0, math.min(1, ((x - L.x0) * dx + (y - L.y0) * dy) / len2))
            local qx, qy = L.x0 + dx * u - x, L.y0 + dy * u - y
            local r = L.w / 2 + p.w / 2 + MARGIN
            if qx * qx + qy * qy < r * r then total = total + 10 * weight end
        end
    end
    return total
end

-- Where it wants to be: meat when it is near and the way is safe, else a
-- fighting spot for its creature.
local function goal(g, creature)
    local p, W = g.player, g.world
    local px, py = p.x + p.w / 2, p.y + p.h / 2
    -- (the Moray: its Jaw, its only weapon since 2026-12-01, flies
    -- Game.JAW_RANGE; from the bottom of the zone it fell short of a boss)
    local jawGun = Creatures.get(creature).jawWeapon
    local hunter = creature == "harpoon_eel" or creature == "anglerfish" or jawGun
    local low = W.zoneBottom - p.h - 40
    -- A short-range shot type wants to be within reach of its target (a
    -- stall the bot hit: a short-range shot from the bottom of the zone).
    local reach
    local coil = Cards.tier(g.items, "shock_coil")
    if coil > 0 then reach = require("shots").COIL_RADIUS[coil] * 0.6 end
    local function fightY(ty)
        if reach then return math.max(W.ceiling + p.h, math.min(low, ty + reach)) end
        return low
    end
    local best, bx, by = 260 * 260, nil, nil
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
        if creature == "harpoon_eel" then return target.cx, target.cy + 110, target end
        if creature == "anglerfish" then return target.cx, target.cy + 70, target end
        if jawGun then return target.cx, math.min(low, target.cy + Game.JAW_RANGE * 0.55), target end
        return target.cx, fightY(target.cy), target
    end
    if g.boss and g.boss.cx then
        -- The nearest part that can be hurt (a shielded core waits for its
        -- guards: the bot stalled on the Tidemother aiming at its centre).
        local part = (g.boss.entering or 0) <= 0 and Boss.nearestVulnerable(g.boss, px, py, 4000)
        local tx, ty = g.boss.cx, g.boss.cy
        if part then
            local bx, by, bw, bh = Boss.box(g.boss, part)
            tx, ty = bx + bw / 2, by + bh / 2
        end
        local aim = { cx = tx, cy = ty }
        -- The Anglerfish's lures circle lureOrbit out: hold the part inside
        -- that ring (it stalled 110 px below, out of the lures' reach).
        -- The Anglerfish casts a lure (game.lua LURE_CAST), so it can hold
        -- back at about 60% of the cast's range.
        -- The Tiger's bite reaches past its dash's end (game.lua SNAP): it
        -- holds back past its dash's length and dashes in from there.
        -- (The Anglerfish's lures became an aura, 2026-11-30: it burns a part
        -- within its reach of the part's edge, so the bot holds just under
        -- the part, well inside that reach. Held back at the old lure cast's
        -- range, it never touched the first boss and every god run stalled.)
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
        return tx, hunter and (ty + under) or fightY(ty), aim
    end
    return W.w / 2, low, nil
end

local function axis(v)
    if v > 0.38 then return 1 elseif v < -0.38 then return -1 end
    return 0
end

-- One decision: the input for the next few ticks.
local function decide(g, creature, god)
    local p = g.player
    local px, py = p.x + p.w / 2, p.y + p.h / 2
    if g.mode == "rescue" then return { bomb = true } end
    -- The Dread Squid's Embrace (dreadsquid.lua) ends only with three dash
    -- bites on its eye: bite whenever a dash is ready, as the lab's boss
    -- step does (without it every sweep stalled there).
    local b = g.boss
    if b and b.embrace and (g.dashCharges or 0) >= 1 and (p.dashTimer or 0) <= 0 then
        local dx, dy = b.cx - px, b.cy - py
        local l = math.max(1e-6, math.sqrt(dx * dx + dy * dy))
        return { moveX = dx / l, moveY = dy / l, dash = true }
    end
    local gx, gy, target = goal(g, creature)
    if god then
        local function dir(d) return (d > 6) and 1 or ((d < -6) and -1 or 0) end
        local fd = (target and target.cx) and ((target.cx - px) ^ 2 + (target.cy - py) ^ 2) or math.huge
        -- From range at a boss part (no hp field), as the mortal Eel does.
        local reach = (target and not target.hp) and 340 or 160
        local eelDash = creature == "harpoon_eel" and fd < reach * reach
        local mx, my = dir(gx - px), dir(gy - py)
        -- The Eel dashes at the fish, not along its walk to the spot below it
        -- (it stalled under a back row, dashing sideways forever).
        if eelDash then mx, my = dir(target.cx - px), dir(target.cy - py) end
        local jawGun = Creatures.get(creature).jawWeapon          -- (the Moray: its Jaw is its only weapon)
        return { moveX = mx, moveY = my, dash = eelDash,
            bomb = (g.bombCharges or 0) >= 1 and (#g.aliens > 8 or (jawGun and (#g.aliens > 0 or g.boss ~= nil))) }
    end
    local bestScore, best, bestDanger = math.huge, DIRS[1], 0
    for _, d in ipairs(DIRS) do
        local dz = danger(g, d[1], d[2])
        local nx = px + d[1] * g.stats.moveSpeed * 0.2
        local ny = py + d[2] * g.stats.moveSpeed * 0.2
        local dist = math.sqrt((gx - nx) ^ 2 + (gy - ny) ^ 2)
        local score = dz * 4 + dist * 0.02
        if score < bestScore then bestScore, best, bestDanger = score, d, dz end
    end
    local input = { moveX = axis(best[1]), moveY = axis(best[2]) }
    -- No safe move: dash (untouchable while it lasts) the least bad way.
    if bestDanger >= 10 / HORIZONS[2] and (g.dashCharges or 0) >= 1 then input.dash = true end
    -- The Eel kills by dashing: into the fish when it is close.
    if creature == "harpoon_eel" and target and target.cx and (g.dashCharges or 0) >= 1 then
        local dx, dy = target.cx - px, target.cy - py
        local d2 = dx * dx + dy * dy
        local reach = target.hp and 160 or 340          -- a boss part (no hp field): from range
        if d2 < reach * reach then
            local l = math.max(1, math.sqrt(d2))
            input.moveX, input.moveY = axis(dx / l), axis(dy / l)
            input.dash = true
        end
    end
    -- The Jaw on a big school, on a boss, or when only it can save the next hit;
    -- for a creature whose weapon it is (the Moray), whenever there are fish.
    local jawGun = Creatures.get(creature).jawWeapon and (#g.aliens > 0 or g.boss ~= nil)
    if (g.bombCharges or 0) >= 1 and (jawGun or #g.aliens > 10 or g.boss or (require("health").bare(g) and require("clarity").low(g.hp, g.stats.hpMax) >= 2 and bestDanger > 5)) then
        input.bomb = true
    end
    return input
end

-- One whole run. Returns a report table; errors propagate to the caller.
-- The build bot's choice: the offer of the families the run has grown most
-- (weighted by how many); nil when none
-- shares a family. Ties go to the rng.
local function buildChoice(g, d, rng)
    local held = require("traits").familyCounts(g)
    local Families = require("families")
    local bestI, bestS = nil, 0
    for i, id in ipairs(d.offers) do
        local s = 0
        for _, f in ipairs(Families.list(id)) do s = s + (held[f] or 0) end
        s = s + rng:random() * 0.01
        if s > bestS then bestI, bestS = i, s end
    end
    return bestS >= 1 and bestI or nil
end

local function playRun(creature, seed, threat, mortal, opts)
    opts = opts or {}
    local g = Game.new({ seed = seed })
    g:setThreat(threat or 0)
    g:setCreature(creature)
    local perks = os.getenv("LAB_PERKS")                 -- (LAB_PERKS=harpoon_tip: a perk to measure, W74)
    if perks then
        local set = {}
        for id in perks:gmatch("[^,%s]+") do set[id] = true end
        g:setPerks(set)
    end
    g:keypressed("return")
    local rng = RNG.new(seed * 7919 + 17)
    local r = { creature = creature, seed = seed, threat = threat or 0, picks = 0, bossPicks = 0, upgrades = 0,
        perWave = {}, taken = {}, meatAt = {}, tides = {}, takenAt = {}, offers = {} }
    local t, tick, input = 0, 0, {}
    while t < MAX_GAME_TIME do
        local m = g.mode
        -- opts.dive: on past a win into endless (Game:diveDeeper); opts.stop:
        -- the caller has what it came for (the frame benchmark's late scenes).
        if m == "victory" and opts.dive and g:diveDeeper() then m = g.mode end
        if m == "victory" or m == "gameover" or (opts.stop and opts.stop(g)) then break end
        if m == "draft" then
            local d = g.draft
            local kind = d.kind
            local n = #d.offers
            local ok, id = false, nil
            local offered = table.concat(d.offers, " ")
            -- The build bot (opts.build) takes the card that best fits what it
            -- has grown (shared tags, an evolution partner); the plain bot
            -- picks at random. (Upgrades are the shop's, below: a draft
            -- offers only new cards, stats and trophies.)
            local best = opts.build and n > 0 and buildChoice(g, d, rng) or nil
            if n > 0 then
                ok, id = g:draftPick(best or (math.floor(rng:random() * n) + 1))
            end
            r.offers[#r.offers + 1] = { wave = g.wave, kind = kind, offers = offered,
                taken = ok and tostring(id) or "skip" }
            if ok then
                if kind == "boss" then r.bossPicks = r.bossPicks + 1 else r.picks = r.picks + 1 end
                r.perWave[g.wave] = (r.perWave[g.wave] or 0) + 1
                r.taken[#r.taken + 1] = id
                r.takenAt[id] = r.takenAt[id] or g.wave          -- held from the next wave on
            else
                g:draftSkip()
            end
        elseif m == "shop" and opts.shop and opts.shop(g, r) then
            break                                       -- (the caller has what it came for)
        elseif m == "shop" then
            -- The shop (shop.lua): mend broken chitin when it can afford it
            -- (W73; BOT_MEND=0 turns it off, as the bot was before), buy
            -- what it can afford (the build bot its best fit first),
            -- sometimes upgrade a card, then leave.
            local Shop = Game.Shop
            if os.getenv("BOT_MEND") ~= "0" and g:shopMend() then r.mends = (r.mends or 0) + 1 end
            for _ = 1, 4 do
                local s = g.shop
                local afford = {}
                for i, id in ipairs(s.offers) do
                    if Shop.offerPrice(g, i) <= (g.purse or 0) then afford[#afford + 1] = i end
                end
                if #afford == 0 then break end
                local pick = afford[math.floor(rng:random() * #afford) + 1]
                if opts.build then
                    local best = buildChoice(g, { offers = s.offers }, rng)
                    for _, i in ipairs(afford) do if i == best then pick = best end end
                end
                local ok, id = g:shopBuy(pick)
                if ok then
                    r.picks = r.picks + 1
                    r.perWave[g.wave] = (r.perWave[g.wave] or 0) + 1
                    r.taken[#r.taken + 1] = id
                    r.takenAt[id] = r.takenAt[id] or g.wave
                end
            end
            if rng:random() < 1 / 3 then
                local list = Pool.upgradeable(g)
                if #list > 0 and g:shopUpgrade(list[math.floor(rng:random() * #list) + 1]) then r.upgrades = r.upgrades + 1 end
            end
            g:shopLeave()
        elseif m == "descent" then
            g:chooseDescent(1)                          -- (descent.lua: between depths)
        elseif m == "tide" then
            r.meatAt[g.wave] = g.meat
            local choice = opts.randomTides and (math.floor(rng:random() * #g.tideOffer) + 1) or 1
            r.tides[#r.tides + 1] = g.tideOffer[choice]
            g:chooseTide(choice)
        elseif m == "paused" then
            g:keypressed("p")
        else
            -- Damage by source over the Shallows (waves 1-3), kept as wave 4 begins.
            if not r.damageEarly and g.wave >= 4 then
                r.damageEarly = {}
                for k, v in pairs(g.run.damage or {}) do r.damageEarly[k] = v end
            end
            if not mortal then g.player.invulnerable = 999 end
            if tick % DECIDE_EVERY == 0 or m == "rescue" then input = decide(g, creature, not mortal) end
            tick = tick + 1
            g:update(DT, input)
            input.dash, input.bomb = false, false      -- presses, not holds
            t = t + DT
            if opts.tick then opts.tick(g, DT) end
        end
    end
    r.result = (t >= MAX_GAME_TIME) and "stuck" or ((g.mode == "victory") and "won" or "dead")
    r.wave, r.level, r.time, r.meat, r.mode = g.wave, g.level, t, g.meat, g.mode
    r.cause = (r.result == "dead") and Game.causeCode(g.run.cause) or ""   -- what landed the killing hit
    -- Damage by source ("src=amount", most first): the run, and waves 1-3.
    local function fmt(d)
        local list = {}
        for k, v in pairs(d or {}) do list[#list + 1] = { k, v } end
        table.sort(list, function(a, b) return a[2] > b[2] end)
        local out = {}
        for _, e in ipairs(list) do out[#out + 1] = string.format("%s=%.0f", e[1], e[2]) end
        return table.concat(out, " ")
    end
    r.damage, r.damage13 = fmt(g.run.damage), fmt(r.damageEarly or g.run.damage)
    r.meatAt[g.wave] = g.meat
    r.held = {}
    for _, id in ipairs(Pool.ORDER) do
        local tier = Pool.tier(g, id)
        if tier > 0 then r.held[#r.held + 1] = id .. ":" .. tier .. "@" .. (r.takenAt[id] or 0) end
    end
    -- A stuck run's boss: its parts' health, for the sweep's report.
    if r.result == "stuck" and g.boss then
        local parts = {}
        for _, part in ipairs(g.boss.list) do
            parts[#parts + 1] = string.format("%s=%.0f%s", part.id or "?", part.hp, part.dead and "x" or "")
        end
        r.stuckBoss = (g.boss.kind or "?") .. " " .. table.concat(parts, " ")
    end
    -- A stuck wave's fish: what is left, and the budget still to come.
    if r.result == "stuck" then
        local kinds, order = {}, {}
        for _, a in ipairs(g.aliens) do
            local k = a.type .. ((a.state == "lurk" or a.hidden) and "(hidden)" or "")
            if not kinds[k] then kinds[k] = 0; order[#order + 1] = k end
            kinds[k] = kinds[k] + 1
        end
        local list = {}
        for _, k in ipairs(order) do list[#list + 1] = k .. "x" .. kinds[k] end
        r.stuckFish = string.format("%d fish: %s  budget left %.1f  wave time %.0f s", #g.aliens,
            table.concat(list, " "), g.budgetLeft or 0, g.waveTime or 0)
    end
    return r
end

local function waveRow(r)
    local row = {}
    for w = 1, 12 do row[#row + 1] = tostring(r.perWave[w] or 0) end
    return table.concat(row, " ")
end

local function report(r)
    print(string.format("%-12s seed %2d threat %2d: %-8s wave %2d  level %2d  picks %2d (%d upgrades)  boss picks %d  meat %d  %4.0f s",
        r.creature, r.seed, r.threat, r.result, r.wave, r.level, r.picks, r.upgrades, r.bossPicks, r.meat, r.time))
    print("    picks per wave: " .. waveRow(r))
    local row, last = {}, 0
    for w = 1, 12 do
        local m = r.meatAt[w]
        row[#row + 1] = m and tostring(m - last) or "-"
        last = m or last
    end
    print("    meat per wave:  " .. table.concat(row, " "))
end

local function creatureList(arg)
    if not arg or arg == "all" then return Creatures.ORDER end
    return { arg }
end

local MODES = {}

function MODES.levels(args)
    local list = creatureList(args[2])
    local seeds = tonumber(args[3] or 3)
    local threat = tonumber(args[4] or 0)
    local mortal = args[5] == "mortal"
    for _, c in ipairs(list) do
        local sum, lo, hi = 0, math.huge, 0
        for seed = 1, seeds do
            local r = playRun(c, seed, threat, mortal)
            report(r)
            sum, lo, hi = sum + r.picks, math.min(lo, r.picks), math.max(hi, r.picks)
        end
        print(string.format("%s: picks per run mean %.1f (min %d, max %d) over %d seeds", c, sum / seeds, lo, hi, seeds))
    end
    return 0
end

-- The keystone gate at the second boss (W60: trophies count toward no
-- family, where a graft did): invulnerable build-bot runs, stopped at the
-- second boss's spoils, where the families' ranks are read. A family's
-- keystone opens at rank Pool.KEYSTONE_RANK (4), or would at 3.
function MODES.keystones(args)
    local list = creatureList(args[2])
    local seeds = tonumber(args[3] or 8)
    local threat = tonumber(args[4] or 0)
    local all = { runs = 0, reached = 0, any4 = 0, any3 = 0, open4 = 0, open3 = 0 }
    for _, c in ipairs(list) do
        local acc = { runs = 0, reached = 0, any4 = 0, any3 = 0, open4 = 0, open3 = 0 }
        for seed = 1, seeds do
            local seen
            local function shop(g)
                if not (g.shop and g.shop.spoils and (g.run.bosses or 0) == 2) then return false end
                local open4, open3 = 0, 0
                for fam, n in pairs(g.ranks or {}) do
                    if n >= 4 then open4 = open4 + 1 end
                    if n >= 3 then open3 = open3 + 1 end
                end
                seen = { open4 = open4, open3 = open3 }
                return true
            end
            local ok, r = xpcall(function() return playRun(c, seed, threat, false, { build = true, shop = shop }) end, debug.traceback)
            acc.runs = acc.runs + 1
            if not ok then print("CRASH " .. c .. " seed " .. seed); print(r)
            elseif seen then
                acc.reached = acc.reached + 1
                acc.open4, acc.open3 = acc.open4 + seen.open4, acc.open3 + seen.open3
                if seen.open4 > 0 then acc.any4 = acc.any4 + 1 end
                if seen.open3 > 0 then acc.any3 = acc.any3 + 1 end
            end
        end
        print(string.format("%-12s boss 2 reached %d/%d: a family at rank 4 in %d (%.2f families a run), at rank 3 in %d (%.2f)",
            c, acc.reached, acc.runs, acc.any4, acc.open4 / math.max(1, acc.reached), acc.any3, acc.open3 / math.max(1, acc.reached)))
        for k, v in pairs(acc) do all[k] = all[k] + v end
    end
    print(string.format("all          boss 2 reached %d/%d: a family at rank 4 in %d (%.0f%%; %.2f families a run), at rank 3 in %d (%.0f%%; %.2f)",
        all.reached, all.runs, all.any4, 100 * all.any4 / math.max(1, all.reached), all.open4 / math.max(1, all.reached),
        all.any3, 100 * all.any3 / math.max(1, all.reached), all.open3 / math.max(1, all.reached)))
    return 0
end

function MODES.sweep(args)
    local seeds = tonumber(args[2] or 1)
    local crashes = 0
    for _, c in ipairs(Creatures.ORDER) do
        for _, threat in ipairs({ 0, 4, 9 }) do                      -- Sunlight I, Midnight I and Hadal II (threat.lua)
            for seed = 1, seeds do
                for _, mortal in ipairs({ false, true }) do
                    local ok, res = xpcall(function() return playRun(c, seed, threat, mortal, { randomTides = true }) end,
                        debug.traceback)
                    if ok then
                        print(string.format("ok    %-12s threat %2d seed %d %-6s %s at wave %d",
                            c, threat, seed, mortal and "mortal" or "god", res.result, res.wave))
                        if res.result == "stuck" then
                            print("      boss: " .. (res.stuckBoss or "none") .. "  mode: " .. tostring(res.mode))
                            print("      held: " .. table.concat(res.held, " "))
                            print("      damage: " .. (res.damage or ""))
                            if res.stuckFish then print("      fish: " .. res.stuckFish) end
                        end
                    else
                        crashes = crashes + 1
                        print(string.format("CRASH %-12s threat %2d seed %d %s", c, threat, seed, mortal and "mortal" or "god"))
                        print(res)
                    end
                end
            end
        end
    end
    print(crashes == 0 and "sweep: no crashes" or ("sweep: " .. crashes .. " crash(es)"))
    return crashes == 0 and 0 or 1
end

-- Raw data: one CSV line per run.
local CSV_HEAD = "creature,threat,seed,result,wave,level,time,picks,upgrades,bosspicks,held,tides,cause,damage,damage13"

function MODES.balance(args)
    local label = args[2] or "balance"
    local list = creatureList(args[3])
    local runs = tonumber(args[4] or 10)
    local threat = tonumber(args[5] or 0)
    local first = tonumber(args[6] or 1)
    local build = args[7] == "build"                  -- the build bot instead of random picks
    local dir = repoRoot() .. "/bot/reports"
    os.execute('mkdir "' .. dir:gsub("/", "\\") .. '" 2>nul')
    local path = dir .. "/" .. label .. ".csv"
    local existing = io.open(path, "r")
    local f = assert(io.open(path, "a"))
    if not existing then f:write(CSV_HEAD, "\n") else existing:close() end
    -- The offer log: every pick's cards and what was done with them.
    local opath = dir .. "/" .. label .. "-offers.csv"
    local oexisting = io.open(opath, "r")
    local of = assert(io.open(opath, "a"))
    if not oexisting then of:write("creature,threat,seed,wave,kind,offers,taken\n") else oexisting:close() end
    for _, c in ipairs(list) do
        for seed = first, first + runs - 1 do
            local ok, r = xpcall(function() return playRun(c, seed, threat, true, { randomTides = true, build = build }) end,
                debug.traceback)
            if ok then
                for _, o in ipairs(r.offers) do
                    of:write(string.format("%s,%d,%d,%d,%s,%s,%s\n", c, threat, seed, o.wave, o.kind, o.offers, o.taken))
                end
                of:flush()
                f:write(string.format("%s,%d,%d,%s,%d,%d,%.1f,%d,%d,%d,%s,%s,%s,%s,%s\n", c, threat, seed, r.result, r.wave, r.level,
                    r.time, r.picks, r.upgrades, r.bossPicks, table.concat(r.held, " "), table.concat(r.tides, " "), r.cause, r.damage, r.damage13))
                f:flush()
                print(string.format("%-12s seed %3d: %-5s wave %2d  %4.0f s  %d items", c, seed, r.result, r.wave, r.time, #r.held))
            else
                f:write(string.format("%s,%d,%d,crash,0,0,0,0,0,0,,,,,\n", c, threat, seed))
                f:flush()
                print("CRASH " .. c .. " seed " .. seed)
                print(r)
            end
        end
    end
    f:close()
    of:close()
    return 0
end

-- Wave pacing: invulnerable runs, timing each fish wave (boss fights left
-- out) and how much of it the swarm sat thin (under a quarter of its slots
-- on screen) while fish were still held in reserve: time spent waiting on
-- spawns. "floor" kills every fish the moment it is on screen, so its times
-- are the fastest any build could clear each wave: the spawn-bound floor.
function MODES.pace(args)
    local list = creatureList(args[2])
    local seeds = tonumber(args[3] or 2)
    local floor = args[4] == "floor"
    local secs, thin, n = {}, {}, {}
    for _, c in ipairs(list) do
        for seed = 1, seeds do
            local cur = {}
            playRun(c, seed, 0, false, { tick = function(g, dt)
                if g.mode ~= "playing" or g.boss then return end
                local w = g.wave
                if floor then
                    local W = g.world
                    for i = #g.aliens, 1, -1 do
                        local a = g.aliens[i]
                        if a.slot and a.state ~= "queued" and a.state ~= "warping"
                            and a.cx > W.left and a.cx < W.right and a.cy > 0 and a.cy < W.h then
                            Game.killAlienForTest(g, i)
                        end
                    end
                end
                local live = 0
                for _, a in ipairs(g.aliens) do
                    if a.slot and a.state ~= "queued" then live = live + 1 end
                end
                cur[w] = cur[w] or { s = 0, thin = 0 }
                cur[w].s = cur[w].s + dt
                if g.budgetLeft > 0 and live < #g.slots / 4 then cur[w].thin = cur[w].thin + dt end
            end })
            for w, v in pairs(cur) do
                secs[w], thin[w], n[w] = (secs[w] or 0) + v.s, (thin[w] or 0) + v.thin, (n[w] or 0) + 1
                if v.s > 120 then print(string.format("slow: %s seed %d wave %d took %.0f s", c, seed, w, v.s)) end
            end
        end
    end
    print(floor and "spawn-bound floor (every fish dies on arrival)" or "invulnerable bot, random picks")
    print("wave  budget  slots  mean s  thin s  thin %")
    for w = 1, Game.LAST_WAVE do
        if n[w] then
            local spec = require("waves").build(w)
            local s, th = secs[w] / n[w], thin[w] / n[w]
            print(string.format("%4d  %6d  %5d  %6.1f  %6.1f  %5.0f%%", w, spec.budget, #spec.slots, s, th, 100 * th / s))
        end
    end
    return 0
end

-- The derived report, from every CSV named (default: all in bot/reports).
function MODES.report(args)
    local dir = repoRoot() .. "/bot/reports"
    local labels = {}
    for i = 2, #args do labels[#labels + 1] = args[i] end
    if #labels == 0 then
        local p = io.popen('dir /b "' .. dir:gsub("/", "\\") .. '\\*.csv" 2>nul')
        for name in p:lines() do
            if not name:match("%-offers%.csv$") then labels[#labels + 1] = (name:gsub("%.csv$", "")) end   -- not the offer logs
        end
        p:close()
    end
    local runs = {}
    for _, label in ipairs(labels) do
        local f = io.open(dir .. "/" .. label .. ".csv", "r")
        if f then
            local head = true
            for line in f:lines() do
                if head then
                    head = false
                else
                    local c = {}
                    for field in (line .. ","):gmatch("([^,]*),") do c[#c + 1] = field end
                    local held, at = {}, {}
                    for item in (c[11] or ""):gmatch("(%S+)") do
                        local id = item:match("^([^:]+)")
                        held[id] = true
                        at[id] = tonumber(item:match("@(%d+)$"))     -- the wave it was taken after
                    end
                    runs[#runs + 1] = { creature = c[1], threat = tonumber(c[2]), result = c[4], wave = tonumber(c[5]) or 0,
                        time = tonumber(c[7]) or 0, held = held, at = at, label = label }
                end
            end
            f:close()
        end
    end
    local out = {}
    local function w(s) out[#out + 1] = s end
    w("# Balance report (derived)")
    w("")
    w("Made by `lovec bot report " .. table.concat(labels, " ") .. "` from the raw runs in `bot/reports/` ("
        .. #runs .. " runs). The bot is a crude player, so its numbers compare creatures and items with each"
        .. " other; they are not a person's win rate. Regenerate this file rather than editing it.")
    w("")
    w("## Creatures")
    w("")
    w("| Creature | Runs | Wins | Win rate | Mean wave reached | Median win length (min) | Crashes |")
    w("|---|---|---|---|---|---|---|")
    for _, c in ipairs(Creatures.ORDER) do
        local n, wins, waves, crashes, wt = 0, 0, 0, 0, {}
        for _, r in ipairs(runs) do
            if r.creature == c then
                n = n + 1
                if r.result == "crash" then crashes = crashes + 1 end
                if r.result == "won" then wins = wins + 1; wt[#wt + 1] = r.time end
                waves = waves + r.wave
            end
        end
        if n > 0 then
            table.sort(wt)
            local med = (#wt > 0) and string.format("%.1f", wt[math.ceil(#wt / 2)] / 60) or "-"
            w(string.format("| %s | %d | %d | %.0f%% | %.1f | %s | %d |", c, n, wins, 100 * wins / n, waves / n, med, crashes))
        end
    end
    w("")
    w("## Items: deaths while held, against those expected")
    w("")
    w("A run lives through waves 1 to the wave it reached and, if it died, dies in that last one. For each item,"
        .. " O counts the deaths in waves played while holding it (taken after an earlier wave), and E the deaths"
        .. " expected in those same waves at every run's death rate for each wave. O/E below 1: runs died less"
        .. " than usual while holding it, so it helps; above 1, it does not. Comparing at the same waves removes"
        .. " the bias toward items taken late. Items held for fewer than 20 waves in all are left out; small O"
        .. " and E are noisy.")
    w("")
    w("| Item | Waves held | Deaths while held (O) | Expected (E) | O/E |")
    w("|---|---|---|---|---|")
    local expo, dead = {}, {}
    for _, r in ipairs(runs) do
        if r.result ~= "crash" then
            for wv = 1, r.wave do expo[wv] = (expo[wv] or 0) + 1 end
            if r.result == "dead" then dead[r.wave] = (dead[r.wave] or 0) + 1 end
        end
    end
    local rows = {}
    for _, id in ipairs(Pool.ORDER) do
        local waves, O, E = 0, 0, 0
        for _, r in ipairs(runs) do
            local from = r.at and r.at[id]
            if r.result ~= "crash" and from then
                for wv = from + 1, r.wave do
                    waves = waves + 1
                    E = E + (dead[wv] or 0) / expo[wv]
                end
                if r.result == "dead" and r.wave >= from + 1 then O = O + 1 end
            end
        end
        if waves >= 20 then rows[#rows + 1] = { id = id, waves = waves, O = O, E = E } end
    end
    table.sort(rows, function(a, b) return (a.O / math.max(1e-9, a.E)) < (b.O / math.max(1e-9, b.E)) end)
    for _, r in ipairs(rows) do
        w(string.format("| %s | %d | %d | %.1f | %.2f |", Pool.name(r.id), r.waves, r.O, r.E, r.O / math.max(1e-9, r.E)))
    end
    local path = repoRoot() .. "/research/balance-report.md"
    local f = assert(io.open(path, "w"))
    f:write(table.concat(out, "\n"), "\n")
    f:close()
    print("wrote " .. path .. " from " .. #runs .. " runs")
    return 0
end

function love.load(args)
    package.path = repoRoot() .. "/?.lua;" .. package.path
    Game, Creatures, RNG, Pool, Boss = require("game"), require("creatures"), require("rng"), require("pool"), require("boss")
    Cards = require("cards")
    -- GULPER=0 / DREAD=0: the old eel or old squid in place of the shipped
    -- gulper and Dread Squid (boss.lua Boss.GULPER, Boss.DREAD; on since
    -- 2026-12-06), to sweep the old fights.
    if os.getenv("GULPER") == "0" then Boss.GULPER = false end
    if os.getenv("DREAD") == "0" then Boss.DREAD = false end
    local mode = MODES[args[1] or "levels"]
    if not mode then
        print("usage: lovec bot levels|sweep|balance|report ... (see bot/main.lua)")
        love.event.quit(2)
        return
    end
    love.event.quit(mode(args))
end

-- As a library (tools/bench loads this file as botmain.lua for its late
-- scenes, a whole run played up to a deep wave, then played on while timed):
-- init requires the game's modules as love.load does, from package.path.
return {
    init = function()
        Game, Creatures, RNG, Pool, Boss = require("game"), require("creatures"), require("rng"), require("pool"), require("boss")
        Cards = require("cards")
    end,
    decide = decide, playRun = playRun, DECIDE_EVERY = DECIDE_EVERY,
}
