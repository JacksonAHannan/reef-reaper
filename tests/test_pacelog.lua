-- The pace log (pacelog.lua; 2026-12-05, the owner: pacing and balance
-- measurement tools): each wave's time and where it went, written for the
-- playtests' report.
local PaceLog = require("pacelog")
local Game = require("game")
local Swarm = require("swarm")
local RunSave = require("runsave")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function fakeState(wave)
    return { wave = wave or 3, run = {}, spec = { theme = "" } }
end

-- A run's choice rows from row `from` on, as "at event id".
local function chosen(g, from)
    local out = {}
    local list = g.run.choices or {}
    for i = from or 1, #list do out[#out + 1] = list[i].at .. " " .. list[i].event .. " " .. tostring(list[i].id) end
    return out
end
local function tally(g, from)
    local n = {}
    for i = from or 1, #(g.run.choices or {}) do
        local r = g.run.choices[i]
        n[r.at .. " " .. r.event] = (n[r.at .. " " .. r.event] or 0) + 1
    end
    return n
end

return {
    ["a wave's record: its time, the tail after its last fish, the waiting on spawns, the longest stretch without a kill"] = function(t)
        local s = fakeState(3)
        PaceLog.startWave(s)
        local w = s.run.paceCur
        t.ok(w and s.run.waves[1] == w, "begun")
        for _ = 1, 10 do PaceLog.tick(s, 0.5, { budgetLeft = 4, thin = true }) end     -- 5 s, thin, fish to come
        PaceLog.kill(s, {})
        for _ = 1, 6 do PaceLog.tick(s, 0.5, { budgetLeft = 0 }) end                   -- 3 s of tail
        PaceLog.kill(s, {})
        t.near(w.time, 8, 1e-9)
        t.near(w.wait, 5, 1e-9, "waiting on spawns")
        t.near(w.tail, 3, 1e-9, "the tail")
        t.near(w.maxGap, 5, 1e-9, "the longest without a kill")
        t.eq(w.kills, 2)
        PaceLog.endWave(s, "cleared")
        t.eq(w.result, "cleared")
        t.eq(s.run.paceCur, nil)
        -- A boss fight is its own record; its time is no tail.
        PaceLog.startBoss(s, "jelly")
        PaceLog.tick(s, 1, { budgetLeft = 0, boss = true })
        t.eq(s.run.waves[2].theme, "boss")
        t.eq(s.run.waves[2].boss, "jelly")
        t.near(s.run.waves[2].tail, 0, 1e-9)
    end,

    ["what cost a layer, what met it untouchable, and the rest it counts"] = function(t)
        local s = fakeState()
        PaceLog.startWave(s)
        PaceLog.hit(s, "cracked chitin", { kind = "ram", who = "diver" })
        PaceLog.hit(s, "cracked chitin", { kind = "ram", who = "diver" })
        PaceLog.hit(s, "fatal", { kind = "shot", who = "sniper" })
        PaceLog.hit(s, "chitin+health", { kind = "shot", who = "drone" })   -- (W52: through the chitin)
        PaceLog.hit(s, "health", { kind = "shot", who = "drone" })          -- (on the health alone)
        PaceLog.hit(s, "untouchable: dashing", { kind = "shot", who = "drone" })
        PaceLog.hit(s, "the Elastic Gullet", { kind = "shot", who = "drone" })
        local w = s.run.paceCur
        t.eq(w.layers, 5, "every hit taken, wherever it landed")
        t.eq(w.passes, 1)
        t.eq(w.hits["ram:diver"], 2)
        t.eq(w.hits["shot:sniper"], 1)
        PaceLog.dash(s); PaceLog.dash(s)
        PaceLog.dealt(s, 12.5); PaceLog.mended(s, 4); PaceLog.blocked(s); PaceLog.warded(s, 2)
        t.eq(w.dashes, 2); t.near(w.dealt, 12.5, 1e-9); t.near(w.mended, 4, 1e-9); t.eq(w.blocked, 1); t.near(w.warded, 2, 1e-9)
        -- A champion's fight, from its arrival.
        PaceLog.tick(s, 2, { budgetLeft = 3 })
        local champ = { champion = "bellwether", paceT0 = PaceLog.now(s) }
        PaceLog.tick(s, 7, { budgetLeft = 3 })
        PaceLog.kill(s, champ)
        t.near(w.champ, 7, 1e-9)
        -- Nothing is kept between waves, or without a run.
        PaceLog.endWave(s, "cleared")
        PaceLog.dash(s)
        t.eq(w.dashes, 2)
        PaceLog.dash({})
    end,

    ["written as CSV and read back, and summed up in the report"] = function(t)
        local s = fakeState(2)
        PaceLog.startWave(s)
        PaceLog.tick(s, 30, { budgetLeft = 0 })
        PaceLog.kill(s, {})
        PaceLog.hit(s, "cracked chitin", { kind = "ram", who = "diver" })
        PaceLog.endWave(s, "cleared")
        s.wave = 3
        s.spec.theme = "ring"
        PaceLog.startWave(s)
        PaceLog.tick(s, 40, { budgetLeft = 2 })
        PaceLog.endWave(s, "died")
        local meta = { date = "2026-12-05 10:00", build = "dev", seed = 7, creature = "spitfin", threat = 2 }
        local rows = PaceLog.waveRows(s.run, meta)
        t.eq(#rows, 2)
        t.eq(#PaceLog.waveRows(s.run, meta, 2), 1, "from a record on: no wave twice")
        local back = PaceLog.parse(PaceLog.header() .. "\n" .. table.concat(rows, "\n"))
        t.eq(#back, 2)
        t.eq(back[1].wave, 2); t.near(back[1].time, 30, 1e-9); t.eq(back[1].hits, "ram:diver=1"); t.eq(back[1].creature, "spitfin")
        t.eq(back[2].theme, "ring"); t.eq(back[2].result, "died")
        meta.result, meta.wave, meta.time, meta.kills, meta.cause, meta.cards, meta.endless = "dead", 3, 70, 1, "ram:diver", 4, ""
        local runs = PaceLog.parse(PaceLog.runHeader() .. "\n" .. PaceLog.runRow(s.run, meta))
        t.eq(runs[1].layers, 1)
        local report = table.concat(PaceLog.report(back, runs), "\n")
        t.ok(report:find("1 runs, 2 waves", 1, true), "the counts")
        t.ok(report:find("| 2 | 1 | 30 s |", 1, true), "wave 2's row")
        t.ok(report:find("ring: 1 waves", 1, true), "the theme")
        t.ok(report:find("ram:diver: 1", 1, true), "what cost layers")
        t.ok(#PaceLog.table(s.run) == 4, "lastrun.txt's table: a header, columns and a line a wave")
        t.ok(PaceLog.report({}, {}), "an empty log reports")
    end,

    ["a real run keeps a record a wave: begun with its fish, kills counted, ended on the clear"] = function(t)
        local g = H.started(1)
        local w = g.run.paceCur
        t.ok(w and w.wave == 1, "wave 1 begun")
        H.run(g, 2)
        t.ok(w.time > 1.5, "its time runs while it plays")
        H.run(g, 4)
        local before = w.kills
        local shot = false
        for _, a in ipairs(g.aliens) do
            if a.state ~= "queued" and a.state ~= "warping" and not a.dead then H.shootDead(g, a); shot = true; break end
        end
        t.ok(shot, "a fish to shoot")
        g.player.invulnerable = 999
        g:update(DT, {})
        t.ok(w.kills > before, "a kill counted")
        -- The wave cleared.
        g.budgetLeft, g.aliens = 0, {}
        g.player.invulnerable = 999
        g:update(DT, {})
        t.eq(g.mode, "waveclear")
        t.eq(w.result, "cleared")
        t.eq(g.run.paceCur, nil)
    end,

    ["a glob glancing off a Shieldback's shell is counted"] = function(t)
        local g = H.started(1)
        g.wave = 6
        g.run.themes = { [6] = "shieldwall" }
        Swarm.spawnWave(g)
        g.mode = "playing"
        H.run(g, 6)
        local a
        for _, x in ipairs(g.aliens) do if x.type == "shieldback" and x.state == "formation" then a = x; break end end
        t.ok(a, "a Shieldback formed up")
        local p = g.player
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        local x, y = a.cx + (px - a.cx) * 0.2, a.cy + (py - a.cy) * 0.2
        local dx, dy = a.cx - x, a.cy - y
        local d = math.sqrt(dx * dx + dy * dy)
        g.bullets = { { x = a.cx - dx / d * 6 - 3, y = a.cy - dy / d * 6 - 3, w = 6, h = 6, owner = "player",
            vx = dx / d * 600, vy = dy / d * 600, damage = 1 } }
        local blocked = g.run.paceCur.blocked
        g.player.invulnerable = 999; g.fireCooldown = math.huge
        g:update(DT, {})
        t.eq(g.run.paceCur.blocked, blocked + 1)
    end,

    ["real time by screen: the fight, then each menu up to the next wave, on the record it follows"] = function(t)
        local s = fakeState(4)
        s.mode = "playing"
        local watch, now = {}, 100
        local function pass(sec, body)               -- the screen as it stands, for sec seconds
            PaceLog.observe(watch, s, body, now)
            now = now + sec
            PaceLog.observe(watch, s, body, now)
        end
        PaceLog.startWave(s)
        pass(30)
        pass(4, true)                                -- YOUR BODY, mid-wave
        s.mode = "paused"; pass(10)                  -- a pause, mid-wave
        s.mode = "playing"; pass(20)
        PaceLog.endWave(s, "cleared")
        s.mode = "waveclear"; pass(2)
        s.mode, s.draft = "draft", { kind = "stat" }; pass(3)
        s.mode, s.draft, s.shop = "shop", nil, {}; pass(12)
        s.mode, s.draft = "draft", { kind = "stat", fromShop = true }; pass(5)      -- a growth pick in the shop
        s.mode, s.draft, s.shop = "shop", nil, { spoils = true }; pass(6)
        s.mode, s.shop, s.draft = "draft", nil, { kind = "trophy" }; pass(1)
        s.mode, s.draft, s.shop = "shop", nil, { molt = { "maw" } }; pass(9)
        s.mode, s.draft = "draft", { kind = "stat", fromShop = true }; pass(1)      -- (in the molt's shop: the molt's)
        s.mode, s.draft, s.shop = "tide", nil, nil; pass(7)
        s.mode = "descent"; pass(8)
        s.mode = "shop"; s.shop = {}; pass(0.5, true)
        local w = s.run.waves[1]
        t.near(w.m.fight, 50, 1e-9, "the fight")
        t.near(w.m.body, 4.5, 1e-9)
        t.near(w.m.pause, 10, 1e-9)
        t.near(w.m.other, 2, 1e-9)
        t.near(w.m.picks, 3, 1e-9)
        t.near(w.m.shop, 17, 1e-9, "the shop, its growth pick too")
        t.near(w.m.spoils, 7, 1e-9)
        t.near(w.m.molt, 10, 1e-9)
        t.near(w.m.tide, 7, 1e-9)
        t.near(w.m.descent, 8, 1e-9)
        t.near(PaceLog.menuTime(w), 58.5, 1e-9, "menus, pauses apart")
        t.eq(w.m.away, 0)
        -- The next wave's time is its own; the title and the summary count nowhere.
        s.mode, s.shop = "playing", nil
        PaceLog.startWave(s)
        pass(5)
        s.mode = "gameover"; pass(500)
        s.mode = "title"; pass(500)
        t.near(s.run.waves[2].m.fight, 5, 1e-9)
        t.near(PaceLog.menuTime(s.run.waves[2]), 0, 1e-9)
        local v = PaceLog.totals(s.run)
        t.near(v.combat, 55, 1e-9); t.near(v.menus, 58.5, 1e-9); t.near(v.paused, 10, 1e-9)
        t.near(v.menuShare, 100 * 58.5 / 113.5, 1e-9)
    end,

    ["a pause over a minute is flagged as away from the keyboard, frame by frame, each pause apart"] = function(t)
        local s = fakeState(1)
        s.mode = "playing"
        PaceLog.startWave(s)
        local watch, now = {}, 0
        local function frames(sec)
            for _ = 1, sec * 4 do PaceLog.observe(watch, s, false, now); now = now + 0.25 end
        end
        frames(1); s.mode = "paused"; frames(50); s.mode = "playing"; frames(1)
        s.mode = "paused"; frames(50); s.mode = "playing"; frames(1)
        local m = s.run.paceCur.m
        t.eq(m.away, 0, "two short pauses are not one long one")
        s.mode = "paused"; frames(90); s.mode = "playing"; frames(1)
        s.mode = "paused"; frames(70); s.mode = "playing"; frames(1)
        t.eq(m.away, 2)
        t.near(m.mAway, 160, 1e-6)
        t.near(m.pause, 260, 1e-6, "all of it still in pause")
    end,

    ["a real run's screens are timed, and the times survive the mid-run save"] = function(t)
        local g = H.started(1)
        local watch = {}
        PaceLog.observe(watch, g, false, 0)
        PaceLog.observe(watch, g, false, 12)
        g:keypressed("p")
        PaceLog.observe(watch, g, false, 12)
        PaceLog.observe(watch, g, false, 15)
        g:keypressed("p")
        g.budgetLeft, g.aliens = 0, {}
        g.player.invulnerable = 999
        g:update(DT, {})
        t.eq(g.mode, "waveclear")
        PaceLog.observe(watch, g, false, 15)
        PaceLog.observe(watch, g, false, 17)
        require("shop").open(g)
        PaceLog.observe(watch, g, false, 17)
        PaceLog.observe(watch, g, false, 37)
        local w = g.run.waves[1]
        t.near(w.m.fight, 12, 1e-9); t.near(w.m.pause, 3, 1e-9); t.near(w.m.other, 2, 1e-9); t.near(w.m.shop, 20, 1e-9)
        local back = RunSave.load(assert(RunSave.snapshot(g, "wave", "test")), Game)
        t.near(back.run.waves[1].m.shop, 20, 1e-9, "kept")
    end,

    ["old files and rows still load: not recorded, and new rows appended under the old header are read"] = function(t)
        local oldHead = "date,build,seed,creature,threat,speed,wave,theme,boss,result,time,tail,wait,kills,kps,maxGap,layers,passes,dashes,dealt,mended,blocked,warded,latched,champ,hits"
        local oldRow = "2026-12-04 10:00,dev,1,spitfin,0,1,1,,,cleared,18,9,0,20,1.1,3,0,0,2,50,0,0,0,0,,"
        local oldRunHead = "date,build,seed,creature,threat,speed,result,wave,time,kills,layers,cause,cards,endless"
        local oldRun = "2026-12-04 10:00,dev,1,spitfin,0,1,dead,1,18,20,0,,0,"
        local waves = PaceLog.parse(oldHead .. "\n" .. oldRow)
        local runs = PaceLog.parse(oldRunHead .. "\n" .. oldRun)
        t.eq(waves[1].fight, "")
        local report = table.concat(PaceLog.report(waves, runs), "\n")
        t.ok(report:find("Menu time: not recorded (1 rows", 1, true), "the waves' fallback")
        t.ok(report:find("| not recorded | not recorded |", 1, true), "the run's")
        t.ok(report:find("Menu share: not recorded.", 1, true))
        -- A newer run appended to the old files.
        local s = fakeState(1)
        s.mode = "playing"
        PaceLog.startWave(s)
        local watch = {}
        PaceLog.observe(watch, s, false, 0)
        PaceLog.observe(watch, s, false, 60)
        PaceLog.endWave(s, "cleared")
        s.mode, s.shop = "shop", {}
        PaceLog.observe(watch, s, false, 60)
        PaceLog.observe(watch, s, false, 80)
        local meta = { date = "2026-12-05 11:00", build = "dev", seed = 2, creature = "moray", threat = 0, result = "quit", wave = 1, endless = "" }
        waves = PaceLog.parse(oldHead .. "\n" .. oldRow .. "\n" .. PaceLog.waveRows(s.run, meta)[1])
        runs = PaceLog.parse(oldRunHead .. "\n" .. oldRun .. "\n" .. PaceLog.runRow(s.run, meta))
        t.eq(#waves, 2); t.eq(waves[1].fight, "")
        t.near(waves[2].fight, 60, 1e-9); t.near(waves[2].mShop, 20, 1e-9)
        t.near(runs[2].combat, 60, 1e-9); t.near(runs[2].menus, 20, 1e-9); t.near(runs[2].menuShare, 25, 1e-9)
        report = table.concat(PaceLog.report(waves, runs), "\n")
        t.ok(report:find("| wave 1 | 1 | 20 s |", 1, true), "wave 1's menus by screen")
        t.ok(report:find("Menu time not recorded in 1 older rows.", 1, true))
        t.ok(report:find("| 1:00 | 0:20 | 25% | 0:00 | 0 |", 1, true), "the run's combat against menus")
        t.ok(report:find("median 25% of 1 runs", 1, true))
        t.ok(PaceLog.table(s.run)[3]:find("0:20", 1, true), "lastrun.txt's menus column")
        t.ok(PaceLog.timeLine(s.run):find("combat 1:00, menus 0:20 (25%", 1, true))
        -- A run continued from an older build's save: its old records have no times.
        s.run.waves[1].m = nil
        t.eq(PaceLog.totals(s.run), nil)
        t.ok(PaceLog.table(s.run)[3]:find(" -", 1, true))
        watch = {}                                   -- (as the game starts: nothing watched yet)
        PaceLog.observe(watch, s, false, 90)
        PaceLog.observe(watch, s, false, 95)
        t.eq(PaceLog.parse(PaceLog.header() .. "\n" .. PaceLog.waveRows(s.run, meta)[1])[1].fight, "")
        t.eq(PaceLog.parse(PaceLog.runHeader() .. "\n" .. PaceLog.runRow(s.run, meta))[1].combat, "")
    end,

    ["every shop offer ends in one row: bought, banished or passed over, with what was done there"] = function(t)
        local Shop = require("shop")
        local g = H.started(5)
        g.purse, g.banishes, g.run.choices = 100000, 1, nil
        Shop.open(g)
        local size = #g.shop.offers
        local first, price = g.shop.offers[1], Shop.offerPrice(g, 1)
        t.ok(g:shopBuy(1), "bought")
        local r = g.run.choices[1]
        t.eq(r.at .. " " .. r.event .. " " .. r.id, "shop buy " .. first)
        t.eq(r.price, price); t.eq(r.purse, 100000 - price); t.eq(r.wave, 1); t.ok(r.tier >= 1)
        local gone = g.shop.offers[1]
        t.ok(g:shopBanish(1), "banished")
        t.eq(chosen(g, 2)[1], "shop banish " .. gone)
        local row = { unpack(g.shop.offers) }
        local cost = Shop.rerollCost(g)
        t.ok(g:shopReroll(), "rerolled")
        local rows = chosen(g, 3)
        t.eq(#rows, #row + 1)
        for i, id in ipairs(row) do t.eq(rows[i], "shop skip " .. id) end
        t.eq(rows[#rows], "shop reroll nil"); t.eq(g.run.choices[#g.run.choices].price, cost)
        local n = #g.run.choices
        t.ok(g:shopUpgrade(first), "upgraded")
        t.eq(chosen(g, n + 1)[1], "shop upgrade " .. first)
        t.eq(g.run.choices[n + 1].tier, require("pool").tier(g, first))
        local ok, value = g:shopSell(first)
        t.ok(ok, "sold")
        t.eq(chosen(g, n + 2)[1], "shop sell " .. first); t.eq(g.run.choices[n + 2].price, value)
        local left = #g.shop.offers
        n = #g.run.choices
        local waters = { g.shop.tides[1], g.shop.tides[2] }
        t.ok(g:shopLeave(2), "left by the second water")
        local c = tally(g, n + 1)
        t.eq(c["shop skip"], left)
        t.eq(c["tide pick"], 1); t.eq(c["tide skip"], 1)
        t.eq(chosen(g, #g.run.choices)[1], "tide pick " .. waters[2])
        -- (The first deal's offers, each once: one bought, one banished and the
        -- rest passed at the reroll; the second deal passed on leaving.)
        c = tally(g)
        t.eq(c["shop buy"] + c["shop banish"], 2)
        t.eq(c["shop skip"], #row + left)
        t.eq(#row, size - 1)
    end,

    ["a boss's spoils and keystone pick: the one taken, the rest passed over"] = function(t)
        local Shop = require("shop")
        local g = H.started(5)
        g.run.choices = nil
        Shop.openSpoils(g)
        local n = #g.shop.offers
        t.ok(g:shopBuy(1), "taken")
        local c = tally(g)
        t.eq(c["spoils buy"], 1); t.eq(c["spoils skip"], n - 1)
        t.ok(g:shopLeave(), "on")
        t.eq(tally(g)["spoils skip"], n - 1, "nothing more to pass")
        g = H.started(5)
        g.run.choices, g.ranks, g.run.bosses = nil, { ACID = 4 }, 2
        g.keystoneSpoils = true
        Shop.openSpoils(g)
        t.ok(g.shop.keystones, "a keystone pick")
        n = #g.shop.offers
        t.ok(g:shopLeave(), "left untaken")
        t.eq(tally(g)["keystone skip"], n)
    end,

    ["pick screens, the descent's stop and a fusion are logged"] = function(t)
        local g = H.started(5)
        g.run.choices = nil
        H.toDraft(g, nil, 1)
        t.eq(g.draft.kind, "stat")
        local offers = { unpack(g.draft.offers) }
        g.rerolls = 1
        t.ok(g:draftReroll(), "rerolled")
        local c = tally(g)
        t.eq(c["stat skip"], #offers); t.eq(c["stat reroll"], 1)
        local n, now = #g.run.choices, { unpack(g.draft.offers) }
        t.ok(g:draftPick(2), "picked")
        c = tally(g, n + 1)
        t.eq(c["stat pick"], 1); t.eq(c["stat skip"], #now - 1)
        t.eq(chosen(g, n + 1)[1], "stat pick " .. now[2])
        -- A trophy is a pick screen of its own kind.
        g.mode, g.draft = "draft", { kind = "trophy", offers = require("trophies").offers(g, "jelly", g.draftRng), variants = {}, tiers = {} }
        local trophy = g.draft.offers[1]
        n = #g.run.choices
        t.ok(g:draftPick(1), "a trophy taken")
        t.eq(chosen(g, n + 1)[1], "trophy pick " .. trophy)
        -- The descent's stop.
        g.mode, g.descentOffer = "descent", require("descent").offer(g, g.draftRng)
        local stops = { unpack(g.descentOffer) }
        n = #g.run.choices
        t.ok(g:chooseDescent(2), "stopped")
        t.eq(chosen(g, n + 2)[1], "descent pick " .. stops[2])
        t.eq(chosen(g, n + 1)[1], "descent skip " .. stops[1])
        -- A fusion, as its second card reaches III.
        g = H.started(6)
        H.give(g, "venom_streamers"); H.give(g, "acid_lance")
        H.upgrade(g, "venom_streamers"); H.upgrade(g, "venom_streamers"); H.upgrade(g, "acid_lance")
        t.eq(tally(g)["fusion fuse"], nil)
        H.upgrade(g, "acid_lance")
        t.eq(tally(g)["fusion fuse"], 1)
        for _, r in ipairs(g.run.choices) do
            if r.event == "fuse" then t.eq(r.id, "caustic_rot"); t.eq(r.note, "acid_lance+venom_streamers") end
        end
    end,

    ["the choices are written as rows, each once, and kept by a mid-run save"] = function(t)
        local Shop = require("shop")
        local g = H.started(5)
        g.run.choices, g.purse = nil, 1000
        Shop.open(g)
        t.ok(g:shopBuy(1))
        t.ok(g:shopLeave(1))
        local meta = { date = "2026-12-05 12:00", build = "dev", seed = 5, creature = "spitfin", threat = 0 }
        local rows = PaceLog.choiceRows(g.run, meta)
        t.eq(#rows, #g.run.choices)
        t.eq(#PaceLog.choiceRows(g.run, meta, #rows), 1, "from a row on")
        local back = PaceLog.parse(PaceLog.choiceHeader() .. "\n" .. table.concat(rows, "\n"))
        t.eq(back[1].seed, 5); t.eq(back[1].creature, "spitfin"); t.eq(back[1].at, "shop"); t.eq(back[1].event, "buy")
        t.eq(back[1].id, g.run.choices[1].id); t.eq(back[1].price, g.run.choices[1].price)
        local loaded = RunSave.load(assert(RunSave.snapshot(g, "wave", "test")), Game)
        t.eq(#loaded.run.choices, #rows)
    end,

    ["a run with the F1 cheats, and a store build, say so on the run's row"] = function(t)
        local s = fakeState(1)
        local meta = { date = "2026-12-05 12:00", build = "dev", seed = 1, creature = "moray", threat = 0, release = "no" }
        local function row() return PaceLog.parse(PaceLog.runHeader() .. "\n" .. PaceLog.runRow(s.run, meta))[1] end
        t.eq(row().cheats, "no"); t.eq(row().release, "no")
        PaceLog.cheat(s)
        meta.release = "yes"
        t.eq(row().cheats, "yes"); t.eq(row().release, "yes")
        -- The columns before them are as they were.
        t.eq(PaceLog.RUN_COLUMNS[#PaceLog.RUN_COLUMNS - 2], "mAway")
        PaceLog.cheat(nil); PaceLog.cheat({})
    end,

    ["a death ends the wave's record as died"] = function(t)
        local g = H.started(1)
        local w = g.run.paceCur
        for _ = 1, 600 do
            g.player.invulnerable, g.player.dashSafe = 0, 0
            H.shootPlayer(g)
            g:update(DT, {})
            if g.mode ~= "playing" then break end
        end
        t.eq(g.mode, "gameover", "shot until it died")
        t.eq(w.result, "died")
        t.ok(w.layers >= 1, "the layers counted")
    end,
}
