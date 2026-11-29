-- Reef Reaper -- the balance bot: plays whole runs headless and reports.
-- (research/items-design.md, "Proof: the bot".)
--
--   runtime\love-11.5-win64\lovec.exe bot levels [creature|all] [seeds] [threat]
--       Level-ups and picks per run: tunes the growth curve (the target is
--       about 16 item picks a run).
--   runtime\love-11.5-win64\lovec.exe bot sweep [seeds]
--       Every creature at Threat 0, 5 and 10: reports any crash with its
--       stack and keeps going. Exit code 1 if anything crashed.
--
-- The bot is a crude player, not a good one: by default it is invulnerable
-- (add "mortal" to let it die), chases meat, sits under the nearest fish
-- (spitters), swims at fish and dashes into them (the Harpoon Eel and the
-- Anglerfish), uses the Jaw when it holds charges, at every pick upgrades a
-- held item a third of the time (when one is below III) and otherwise takes
-- a random offer, and always picks the safe tide. Its meat counts are an upper
-- bound on a person's: it never misses a piece.
--
-- It found two crashes in its first runs (df5f479, 762c8d3).

local function addRepoRootToPath()
    local src = love.filesystem.getSource():gsub("[/\\]+$", "")
    local root = src:match("^(.*)[/\\][^/\\]+$") or "."
    package.path = root .. "/?.lua;" .. package.path
end

local DT = 1 / 120
local MAX_GAME_TIME = 3600         -- seconds of game time before a run is called stuck

local Game, Creatures, RNG

-- The bot's input for one tick.
local function steer(g, creature)
    local p = g.player
    local px, py = p.x + p.w / 2, p.y + p.h / 2
    local hunter = creature == "harpoon_eel" or creature == "anglerfish"
    local tx, ty, best = nil, nil, math.huge
    for _, k in ipairs(g.pickups or {}) do
        if k.kind == "meat" then
            local d = (k.cx - px) ^ 2 + (k.cy - py) ^ 2
            if d < best then best, tx, ty = d, k.cx, k.cy end
        end
    end
    local fishD = math.huge
    if not tx then
        for _, a in ipairs(g.aliens or {}) do
            if a.state ~= "queued" and a.state ~= "warping" and a.cx then
                local d = hunter and ((a.cx - px) ^ 2 + (a.cy - py) ^ 2) or (a.cx - px) ^ 2
                if d < best then
                    best, fishD = d, d
                    tx, ty = a.cx, hunter and a.cy or g.world.h * 0.85
                end
            end
        end
        if not tx and g.boss and g.boss.cx then
            tx, ty = g.boss.cx, hunter and (g.boss.cy + 60) or g.world.h * 0.85
            if hunter then fishD = (tx - px) ^ 2 + (g.boss.cy - py) ^ 2 end
        end
    end
    if not tx then tx, ty = g.world.w / 2, g.world.h * 0.85 end
    local function dir(d) return (d > 6) and 1 or ((d < -6) and -1 or 0) end
    return {
        moveX = dir(tx - px), moveY = dir(ty - py),
        dash = hunter and fishD < 150 * 150,
        bomb = (g.bombCharges or 0) >= 1 and #(g.aliens or {}) > 8,
    }
end

-- One whole run. Returns a report table; errors propagate to the caller.
local function playRun(creature, seed, threat, mortal)
    local g = Game.new({ seed = seed })
    g:setThreat(threat or 0)
    g:setCreature(creature)
    g:keypressed("return")
    local rng = RNG.new(seed * 7919 + 17)
    local r = { creature = creature, seed = seed, threat = threat or 0, picks = 0, bossPicks = 0, upgrades = 0,
        perWave = {}, taken = {}, meatAt = {} }
    local t = 0
    while t < MAX_GAME_TIME do
        local m = g.mode
        if m == "victory" or m == "gameover" then break end
        if m == "draft" then
            local d = g.draft
            local kind = d.kind
            local n = #d.offers
            local ok, id = false, nil
            local up = g.canDraftUpgrade and g:canDraftUpgrade() and rng:random() < 1 / 3
            if up then
                local list = require("pool").upgradeable(g)
                ok, id = g:draftUpgrade(list[math.floor(rng:random() * #list) + 1])
                if ok then r.upgrades = r.upgrades + 1 end
            elseif n > 0 then
                ok, id = g:draftPick(math.floor(rng:random() * n) + 1)
            end
            if ok then
                if kind == "boss" then r.bossPicks = r.bossPicks + 1 else r.picks = r.picks + 1 end
                r.perWave[g.wave] = (r.perWave[g.wave] or 0) + 1
                r.taken[#r.taken + 1] = id
            else
                g:draftSkip()
            end
        elseif m == "tide" then
            r.meatAt[g.wave] = g.meat
            g:chooseTide(1)
        elseif m == "paused" then
            g:keypressed("p")
        else
            if not mortal then g.player.invulnerable = 999 end
            g:update(DT, steer(g, creature))
            t = t + DT
        end
    end
    r.result = (t >= MAX_GAME_TIME) and "stuck" or g.mode
    r.wave, r.level, r.time, r.meat = g.wave, g.level, t, g.meat
    r.meatAt[g.wave] = g.meat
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

function MODES.sweep(args)
    local seeds = tonumber(args[2] or 1)
    local crashes = 0
    for _, c in ipairs(Creatures.ORDER) do
        for _, threat in ipairs({ 0, 5, 10 }) do
            for seed = 1, seeds do
                for _, mortal in ipairs({ false, true }) do
                    local ok, res = xpcall(function() return playRun(c, seed, threat, mortal) end, debug.traceback)
                    if ok then
                        print(string.format("ok    %-12s threat %2d seed %d %-6s %s at wave %d",
                            c, threat, seed, mortal and "mortal" or "god", res.result, res.wave))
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

function love.load(args)
    addRepoRootToPath()
    Game, Creatures, RNG = require("game"), require("creatures"), require("rng")
    local mode = MODES[args[1] or "levels"]
    if not mode then
        print("usage: lovec bot levels [creature|all] [seeds] [threat] [mortal] | lovec bot sweep [seeds]")
        love.event.quit(2)
        return
    end
    love.event.quit(mode(args))
end
