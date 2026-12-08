-- W78: damage you can feel (dmgfeed.lua): the damage numbers' pool, its
-- merging and cap, the size steps, the setting's three modes, the fish bars,
-- the hit-stop's rate limit, the shop's DAMAGE line and its LAST WAVE list.
local H = love.filesystem.load("helpers.lua")()
local S = love.filesystem.load("source.lua")()
local Game = require("game")
local DmgFeed = require("dmgfeed")
local Settings = require("settings")
local Traits = require("traits")

-- fn with the pool empty and the numbers in mode, ticks gathered (as in
-- play: DmgFeed.live); the pool, mode and live put back after (the rest of
-- the suite keeps none).
local function with(mode, fn)
    DmgFeed.clear()
    DmgFeed.mode, DmgFeed.live = mode, true
    local ok, err = xpcall(fn, debug.traceback)
    DmgFeed.clear()
    DmgFeed.mode, DmgFeed.live = "off", false
    assert(ok, err)
end

local STATE = { stats = { damage = 1 } }
local function fish(extra)
    local a = { type = "drone", cx = 100, cy = 100, h = 20, w = 20, hp = 2, maxHp = 2 }
    for k, v in pairs(extra or {}) do a[k] = v end
    return a
end

return {
    ["the size steps against your normal damage: plain, big at 2x, huge at 4x"] = function(t)
        t.eq(DmgFeed.step(1, 1), 1); t.eq(DmgFeed.step(1.99, 1), 1)
        t.eq(DmgFeed.step(2, 1), 2); t.eq(DmgFeed.step(3.9, 1), 2)
        t.eq(DmgFeed.step(4, 1), 3); t.eq(DmgFeed.step(40, 1), 3)
        t.eq(DmgFeed.step(2, 1.5), 1, "against a stronger creature's normal hit, 2 is plain")
        t.eq(DmgFeed.step(6, 1.5), 3)
        t.eq(DmgFeed.shown(1), 10, "a plain hit shows 10"); t.eq(DmgFeed.shown(1.26), 13); t.eq(DmgFeed.shown(0.04), 0)
        t.ok(DmgFeed.LIFE[3] > DmgFeed.LIFE[1], "a huge number stays a little longer")
    end,

    ["hits on one fish within the merge window are one number that ticks up; later ones are new"] = function(t)
        with("all", function()
            local a = fish()
            DmgFeed.hit(STATE, a, 100, 90, 1)
            DmgFeed.update(0.1)
            DmgFeed.hit(STATE, a, 100, 90, 1)
            t.eq(DmgFeed.count(), 1, "merged")
            t.near(DmgFeed.val[1], 2, 1e-9, "its number ticks up")
            DmgFeed.update(DmgFeed.MERGE + 0.05)
            DmgFeed.hit(STATE, a, 100, 90, 1)
            t.eq(DmgFeed.count(), 2, "past the window: a new number")
            DmgFeed.hit(STATE, fish(), 50, 50, 1)
            t.eq(DmgFeed.count(), 3, "another fish: its own number")
            DmgFeed.update(2)
            t.eq(DmgFeed.count(), 0, "all gone once their life is over")
            -- (Under steady fire a number gathers MERGE_MAX s at most, then rises.)
            DmgFeed.clear()
            local most = 0
            for _ = 1, 60 do
                DmgFeed.hit(STATE, a, 100, 90, 1); DmgFeed.update(0.1)
                most = math.max(most, DmgFeed.count())
                for i = 1, DmgFeed.count() do t.ok(DmgFeed.val[i] <= 5 + 1e-9, "each gathers MERGE_MAX s at most") end
            end
            t.ok(most >= 2, "steady fire: new numbers, not one stuck over the fish")
        end)
    end,

    ["a merged number takes the biggest step in it, so a big hit in a burst still shows big"] = function(t)
        with("big", function()
            local a = fish()
            DmgFeed.hit(STATE, a, 100, 90, 1)
            t.eq(DmgFeed.count(), 0, "big hits only: a plain hit alone shows nothing")
            DmgFeed.hit(STATE, a, 100, 90, 3)
            DmgFeed.hit(STATE, a, 100, 90, 1)
            t.eq(DmgFeed.count(), 1); t.eq(DmgFeed.peak[1], 2)
            t.near(DmgFeed.val[1], 4, 1e-9, "the plain hit after it joins the big one's number")
            t.ok(DmgFeed.visible(1))
        end)
    end,

    ["poison and bleed gather a fish and tick each TICK_EVERY s: a number in BIG HITS and ALL (W86)"] = function(t)
        for _, mode in ipairs({ "big", "all" }) do
            with(mode, function()
                local a = fish()
                -- (as in play: a sliver each moment, the clock running)
                for _ = 1, 20 do DmgFeed.hit(STATE, a, 100, 90, 0.02, "poison"); DmgFeed.update(1 / 60) end
                t.eq(DmgFeed.count(), 0, mode .. ": nothing before the first tick")
                for _ = 1, 15 do DmgFeed.hit(STATE, a, 100, 90, 0.02, "poison"); DmgFeed.update(1 / 60) end
                t.eq(DmgFeed.count(), 1, mode .. ": one tick for the half second")
                t.eq(DmgFeed.tick[1], DmgFeed.KIND.poison, "poison's")
                t.ok(DmgFeed.val[1] > 0.55 and DmgFeed.val[1] < 0.7, "what it gathered: " .. DmgFeed.val[1])
                t.ok(DmgFeed.visible(1), mode .. ": shown")
                t.eq(DmgFeed.life(1), DmgFeed.TICK_LIFE)
                local tg, kind = DmgFeed.nextTick()
                t.eq(tg, a); t.eq(kind, DmgFeed.KIND.poison, "its pulse")
                -- Bleed on the same fish: its own number, its own kind.
                for _ = 1, 40 do DmgFeed.hit(STATE, a, 100, 90, 0.02, "bleed"); DmgFeed.update(1 / 60) end
                local bleeds = 0
                for i = 1, DmgFeed.count() do if DmgFeed.tick[i] == DmgFeed.KIND.bleed then bleeds = bleeds + 1 end end
                t.eq(bleeds, 1, mode .. ": bleed ticks apart")
                DmgFeed.hit(STATE, a, 100, 90, 5)
                local hits = 0
                for i = 1, DmgFeed.count() do if DmgFeed.tick[i] == false then hits = hits + 1 end end
                t.eq(hits, 1, "a hit is apart from the ticks")
            end)
        end
        -- OFF: no number, the pulse still; and a tick too small to read is not drawn.
        with("off", function()
            local a = fish()
            DmgFeed.hit(STATE, a, 0, 0, 0.3, "bleed"); DmgFeed.update(DmgFeed.TICK_EVERY + 0.01)
            DmgFeed.hit(STATE, a, 0, 0, 0.3, "bleed")
            t.eq(DmgFeed.count(), 0, "off: no number")
            local tg, kind = DmgFeed.nextTick()
            t.eq(tg, a); t.eq(kind, DmgFeed.KIND.bleed, "off: its pulse")
            t.eq(DmgFeed.nextTick(), nil, "one tick, seen once")
        end)
        with("all", function()
            DmgFeed.tickOut(fish(), 0, 0, 0.04, 1)
            t.eq(DmgFeed.count(), 0, "a tick under 1 shown is no number")
        end)
    end,

    ["ticks are gathered only in play, never for the tests, the lab or the bot; a long gap starts afresh"] = function(t)
        with("all", function()
            DmgFeed.live = false
            local a = fish()
            for _ = 1, 90 do DmgFeed.hit(STATE, a, 0, 0, 0.05, "poison"); DmgFeed.update(1 / 60) end
            t.eq(DmgFeed.count(), 0); t.eq(DmgFeed.nextTick(), nil, "nothing gathered")
            DmgFeed.live = true
            DmgFeed.hit(STATE, a, 0, 0, 5, "poison")                -- (a sliver long ago)
            DmgFeed.update(3)
            DmgFeed.hit(STATE, a, 0, 0, 0.05, "poison")
            t.eq(DmgFeed.nextTick(), nil, "poison back after a gap: a new gathering, not old damage at once")
            DmgFeed.update(DmgFeed.TICK_EVERY + 0.01)
            DmgFeed.hit(STATE, a, 0, 0, 0.05, "poison")
            t.near(DmgFeed.val[1], 0.1, 1e-9, "only the new")
        end)
    end,

    ["tick numbers: TICK_CAP alive at most, never taking a hit's place; their pulses all go out"] = function(t)
        with("big", function()
            for i = 1, DmgFeed.TICK_CAP + 10 do DmgFeed.tickOut(fish({ id = i }), i, 0, 0.5, 1 + i % 2) end
            t.eq(DmgFeed.tickCount(), DmgFeed.TICK_CAP, "the cap")
            t.eq(DmgFeed.count(), DmgFeed.TICK_CAP)
            local pulses = 0
            while DmgFeed.nextTick() do pulses = pulses + 1 end
            t.eq(pulses, DmgFeed.TICK_CAP + 10, "every tick pulses, numbered or not")
            for i = 1, 5 do DmgFeed.hit(STATE, fish({ id = -i }), 0, 0, 5) end
            t.eq(DmgFeed.count(), DmgFeed.TICK_CAP + 5, "hits still come in")
            DmgFeed.update(DmgFeed.TICK_LIFE + 0.01)
            t.eq(DmgFeed.tickCount(), 0, "and the ticks' numbers go, counted")
        end)
    end,

    ["the setting's three modes: off keeps no number, big keeps the big, all keeps every hit"] = function(t)
        for _, case in ipairs({ { "off", 0, 0 }, { "big", 0, 1 }, { "all", 1, 1 } }) do
            with(case[1], function()
                DmgFeed.hit(STATE, fish(), 0, 0, 1)
                t.eq(DmgFeed.count(), case[2], case[1] .. ": a plain hit")
                DmgFeed.clear()
                DmgFeed.hit(STATE, fish(), 0, 0, 5)
                t.eq(DmgFeed.count(), case[3], case[1] .. ": a huge hit")
            end)
        end
        -- (Off still lights the fish bars and the big hits' feel.)
        with("off", function()
            local a = fish({ elite = "armoured" })
            DmgFeed.hit(STATE, a, 0, 0, 5)
            t.eq(DmgFeed.barAlpha(a), 1, "its bar")
            local tg, _, _, st = DmgFeed.nextBig()
            t.eq(tg, a); t.eq(st, 3, "and its big hit, for the flash and the hit-stop")
        end)
    end,

    ["the pool never holds more than its cap: a full pool drops a tick first, then the smallest, oldest"] = function(t)
        with("all", function()
            local ticker = fish()
            DmgFeed.tickOut(ticker, 0, 0, 0.5, 1)
            t.eq(DmgFeed.tickCount(), 1)
            for i = 1, DmgFeed.CAP + 20 do
                DmgFeed.hit(STATE, fish({ id = i }), i, 0, 1)
                DmgFeed.update(0.001)
            end
            t.eq(DmgFeed.count(), DmgFeed.CAP, "at the cap")
            local ticks = 0
            for i = 1, DmgFeed.count() do if DmgFeed.tick[i] then ticks = ticks + 1 end end
            t.eq(ticks, 0, "the tick went first")
            t.eq(DmgFeed.tickCount(), 0, "counted out")
            -- A huge hit into a full pool of plain ones: one plain one goes, the oldest.
            local oldest = 0
            for i = 1, DmgFeed.count() do oldest = math.max(oldest, DmgFeed.age[i]) end
            local huge = fish()
            DmgFeed.hit(STATE, huge, 0, 0, 9)
            t.eq(DmgFeed.count(), DmgFeed.CAP)
            local found, maxAge = false, 0
            for i = 1, DmgFeed.count() do
                if DmgFeed.tgt[i] == huge then found = true end
                maxAge = math.max(maxAge, DmgFeed.age[i])
            end
            t.ok(found, "the huge hit is in"); t.ok(maxAge < oldest, "the oldest plain one made room")
            -- A tick into a full pool is dropped, never pushing a hit out.
            DmgFeed.tickOut(fish(), 0, 0, 0.5, 1)
            local any = false
            for i = 1, DmgFeed.count() do if DmgFeed.tick[i] then any = true end end
            t.ok(not any, "no room for a tick")
        end)
    end,

    ["a hit in steady state makes no garbage: merging, counting down, the strings kept"] = function(t)
        with("all", function()
            local list = {}
            for i = 1, 40 do list[i] = fish({ id = i, elite = (i % 4 == 0) and "armoured" or nil, hp = 1e9, maxHp = 1e9 }) end
            -- (as in play: hits and ticks on a school, the numbers rising and
            -- going, their values those a fight shows over and over)
            local f = 0
            local function round()
                f = f + 1
                for i = 1, 40 do
                    if (f + i) % 3 == 0 then DmgFeed.hit(STATE, list[i], i, 0, (i % 5 == 0) and 4.2 or 1.3) end
                    DmgFeed.hit(STATE, list[i], i, 0, 0.01, (i % 2 == 0) and "bleed" or "poison")
                end
                DmgFeed.update(1 / 60)
                while DmgFeed.nextTick() do end                -- (the pulses, as fx_damage.lua drains them)
                for i = 1, DmgFeed.count() do DmgFeed.text(DmgFeed.shown(DmgFeed.val[i])) end
            end
            for _ = 1, 600 do round() end                    -- (warm: the strings made once, the traces compiled)
            -- (The least of five: a trace compiled late can make a little, once.
            -- After the suite's first 60 files even the W78 build's three
            -- rounds read 0.5-9 KB in two of them, 0 in one; W86's ticks
            -- add branches that make a round with none rarer, so five.)
            local least = math.huge
            for _ = 1, 5 do
                collectgarbage("collect"); collectgarbage("stop")
                local k0 = collectgarbage("count")
                for _ = 1, 300 do round() end                -- (16,000 hits and ticks)
                least = math.min(least, collectgarbage("count") - k0)
                collectgarbage("restart")
            end
            t.ok(least < 0.5, string.format("%.2f KB for 300 frames of 40 fish hit", least))
            t.ok(DmgFeed.text(13) == DmgFeed.text(13), "a value's string is made once")
        end)
    end,

    ["fish bars: only an elite, an elder, a heavy or a champion; never a school fish or a boss part"] = function(t)
        t.ok(not DmgFeed.barred(fish()), "a plain fish of the school")
        t.ok(DmgFeed.barred(fish({ elite = "venomous" })), "an elite")
        t.ok(DmgFeed.barred(fish({ form = 3 })), "an elder")
        t.ok(not DmgFeed.barred(fish({ form = 2 })), "an adult is not")
        t.ok(DmgFeed.barred(fish({ champion = "tyrant" })), "a champion")
        t.ok(not DmgFeed.barred({ bossPart = true, boss = true, hp = 5 }), "a boss part: the HUD has its bar")
        -- The heavies: a fish of HEAVY_HP or more at its base (game.lua
        -- ENEMY_TYPES, handed over as it loads).
        t.ok(DmgFeed.barred(fish({ type = "plated" })), "a Bonehelm (5)")
        t.ok(DmgFeed.barred(fish({ type = "brooder" })), "a Brooder (8)")
        t.ok(not DmgFeed.barred(fish({ type = "drone" })), "a drone (2)")
        t.ok(not DmgFeed.barred(fish({ type = "sniper" })), "a sniper (4)")
        t.ok(not DmgFeed.barred(fish({ type = "fry" })), "a fry (1)")
        t.ok(Game ~= nil)
    end,

    ["a fish bar lights on a hit, holds, then fades and is gone; a big hit's chunk trails"] = function(t)
        with("off", function()
            local a = fish({ elite = "armoured", hp = 10, maxHp = 10 })
            t.eq(DmgFeed.barAlpha(a), 0, "unhit: no bar")
            a.hp = 4
            DmgFeed.hit(STATE, a, 0, 0, 6)
            t.eq(DmgFeed.barAlpha(a), 1)
            DmgFeed.update(0.1)
            t.ok(DmgFeed.barLag[a] > DmgFeed.share(a), "the chunk the hit took still shows")
            DmgFeed.update(DmgFeed.BAR_HOLD)
            t.near(DmgFeed.barLag[a], DmgFeed.share(a), 1e-9, "and runs down to the health")
            t.ok(DmgFeed.barAlpha(a) < 1 and DmgFeed.barAlpha(a) > 0, "fading")
            DmgFeed.update(DmgFeed.BAR_FADE)
            t.eq(DmgFeed.barAlpha(a), 0, "gone")
            t.eq(DmgFeed.barAt[a], nil, "and forgotten")
            local b = fish({ elite = "armoured" })
            DmgFeed.hit(STATE, b, 0, 0, 1)
            b.dead = true
            DmgFeed.update(0.01)
            t.eq(DmgFeed.barAt[b], nil, "a dead fish's bar goes")
        end)
    end,

    ["in play: a hit on a heavy fish lights its bar, one on a school fish none"] = function(t)
        with("big", function()
            local g = H.startAtWave(3)
            H.run(g, 4)
            local heavy, plain
            for _, a in ipairs(g.aliens) do
                if not a.dead and a.hp > 0.5 then
                    if DmgFeed.barred(a) and not heavy then heavy = a end
                    if not DmgFeed.barred(a) and not plain then plain = a end
                end
            end
            t.ok(plain, "a school fish")
            if not heavy then                                    -- (none came yet: one made an elite)
                for _, a in ipairs(g.aliens) do
                    if a ~= plain and not a.dead and a.hp > 0.5 then a.elite = "armoured"; heavy = a; break end
                end
            end
            t.ok(heavy, "and a fish that wears a bar")
            Traits.api().damageFish(g, heavy, 0.1)
            Traits.api().damageFish(g, plain, 0.1)
            t.eq(DmgFeed.barAlpha(heavy), 1, heavy.type)
            t.eq(DmgFeed.barAlpha(plain), 0, plain.type)
            -- A huge hit on it is a number, and the hit event carries what it dealt.
            for i = #g.events, 1, -1 do g.events[i] = nil end
            heavy.hp, heavy.maxHp = 50, 50
            Traits.api().damageFish(g, heavy, g.stats.damage * 5)
            local any = false
            for i = 1, DmgFeed.count() do if DmgFeed.tgt[i] == heavy then any = true end end
            t.ok(any, "its number")
        end)
    end,

    ["boss parts and champions show numbers"] = function(t)
        with("big", function()
            local g = H.startAtWave(4)
            g.aliens, g.bullets = {}, {}
            Game.startBoss(g, "bloom")
            local b = g.boss
            b.entering = 0
            local part
            for _, p in ipairs(b.list) do if not p.dead and not require("boss").shielded(b, p) then part = p; break end end
            t.ok(part, "an open part")
            Traits.api().damageFish(g, Game.partTarget(b, part), g.stats.damage * 6)
            t.eq(DmgFeed.count(), 1, "the part's number"); t.eq(DmgFeed.tgt[1], part)
            t.eq(DmgFeed.barAlpha(part), 0, "no bar over a boss part: the HUD's bar is its")
        end)
    end,

    ["the hit-stop: only a huge hit, at most one each STOP_GAP s, none with reduced motion, scaled by MOTION"] = function(t)
        DmgFeed.stopAt = -math.huge
        local on = { reducedMotion = false, motion = 1 }
        t.eq(DmgFeed.stopFor(2, 10, on), 0, "a big hit: no stop")
        t.near(DmgFeed.stopFor(3, 10, on), DmgFeed.STOP, 1e-9, "a huge one stops")
        t.eq(DmgFeed.stopFor(3, 10 + DmgFeed.STOP_GAP / 2, on), 0, "a chain of them never stutters")
        t.near(DmgFeed.stopFor(3, 10 + DmgFeed.STOP_GAP, on), DmgFeed.STOP, 1e-9, "after the gap, again")
        t.ok(DmgFeed.STOP <= 0.05, "a few ms")
        DmgFeed.stopAt = -math.huge
        t.eq(DmgFeed.stopFor(3, 20, { reducedMotion = true, motion = 1 }), 0, "REDUCED MOTION: none")
        t.eq(DmgFeed.stopFor(3, 30, { reducedMotion = false, motion = 0 }), 0, "MOTION 0%: none")
        t.near(DmgFeed.stopFor(3, 40, { reducedMotion = false, motion = 0.5 }), DmgFeed.STOP / 2, 1e-9, "MOTION 50%: half")
        t.ok(DmgFeed.PITCH[3] < DmgFeed.PITCH[2] and DmgFeed.PITCH[2] < DmgFeed.PITCH[1] and DmgFeed.PITCH[1] == 1,
            "a bigger hit sounds lower; a plain one as it was")
        DmgFeed.stopAt = -math.huge
    end,

    ["the setting: BIG HITS by default and for an older file; kept, read safely and stepped"] = function(t)
        t.eq(Settings.defaults().damageNumbers, "big")
        t.eq(Settings.parse("hudScale = 1\n").damageNumbers, "big", "an older file")
        for _, v in ipairs({ "off", "big", "all" }) do
            t.eq(Settings.parse(Settings.serialize({ hudScale = 1, damageNumbers = v })).damageNumbers, v)
        end
        t.eq(Settings.parse("damageNumbers = loud").damageNumbers, "big", "an unknown value keeps the default")
        t.eq(Settings.parse(Settings.serialize({ hudScale = 1 })).damageNumbers, "big", "none set: the default written")
        t.eq(Settings.stepDamageNumbers("big", 1), "all"); t.eq(Settings.stepDamageNumbers("big", -1), "off")
        t.eq(Settings.stepDamageNumbers("all", 1), "all"); t.eq(Settings.stepDamageNumbers("off", -1), "off")
        local Lang = require("lang")
        for _, v in ipairs(Settings.DAMAGE_NUMBERS) do t.ok(Lang.has("setting.value." .. v), v .. "'s words") end
        t.ok(S.read("ui_settings.lua"):find('"motion", "damageNumbers", "fishBars", "smoothFrames", "smoothMotion", "back"', 1, true), "on the VIDEO tab")
        -- FISH HEALTH BARS (the owner, 2026-12-08): on by default and for an older file; it round-trips.
        t.eq(Settings.defaults().fishBars, true)
        t.eq(Settings.parse("hudScale = 1\n").fishBars, true, "an older file")
        t.eq(Settings.parse(Settings.serialize({ hudScale = 1, fishBars = false })).fishBars, false)
        t.eq(Settings.parse(Settings.serialize({ hudScale = 1 })).fishBars, true)
        -- SMOOTH FRAME PACING (W79; the owner, 2026-12-08): off by default and for an older file.
        t.eq(Settings.defaults().smoothFrames, false)
        t.eq(Settings.parse("hudScale = 1\n").smoothFrames, false, "an older file")
        t.eq(Settings.parse(Settings.serialize({ hudScale = 1, smoothFrames = true })).smoothFrames, true)
    end,

    ["the wave's damage by source: credited as it is dealt, its top three and their shares"] = function(t)
        local run = { waves = { { wave = 1, bySrc = { spit = 30, poison = 10 } }, { wave = 2, bySrc = { spit = 50, poison = 30, static_spit = 15, other = 5 } } } }
        local L = DmgFeed.lastWave(run)
        t.eq(#L, 3); t.eq(L.wave, 2)
        t.eq(L[1].src, "spit"); t.eq(L[1].pct, 50)
        t.eq(L[2].src, "poison"); t.eq(L[2].pct, 30)
        t.eq(L[3].src, "static_spit"); t.eq(L[3].pct, 15)
        t.eq(DmgFeed.lastWave({ waves = {} }), nil, "no wave yet: none")
        t.eq(DmgFeed.lastWave({ waves = { { wave = 1, bySrc = { spit = 999 } }, { wave = 2 } } }).wave, 1,
            "a wave with nothing dealt is passed over")
        t.eq(DmgFeed.lastWave({ waves = { { bySrc = { spit = 999, poison = 1 } } } })[2].pct, "<1", "a sliver")
        -- In play: every hit credited to the wave being played, by source.
        local g = H.startAtWave(3)
        H.run(g, 6)
        local rec = g.run.paceCur
        t.ok(rec and rec.bySrc, "the wave keeps its damage by source")
        local sum = 0
        for _, v in pairs(rec.bySrc) do sum = sum + v end
        t.near(sum, rec.dealt, 1e-6, "all of what it dealt")
        t.ok((rec.bySrc.spit or 0) > 0, "the spit's")
    end,

    ["the shop: a card in focus that changes your damage says from what to what; LAST WAVE lists three"] = function(t)
        assert(loadstring(S.read("main.lua"), "=main.lua"))()
        local app = require("app")
        local SH, ui = app.SH, app.ui
        local g = H.startAtWave(3)
        H.run(g, 6)
        require("pacelog").endWave(g, "cleared")
        Game.applyUpgrades(g)
        g.mode = "shop"
        g.shop = { rerolls = 0, offers = { "static_spit", "seed_pod" }, variants = { "holo" }, tiers = { 1, 1 }, gifts = {}, tides = {} }
        local was = app.game
        app.game = g
        local ok, err = xpcall(function()
            local before = DmgFeed.perHit(g.stats)
            t.eq(before, 10, "a bare creature: 10 a hit")
            local p = SH.offerPreview(g, "offer1")
            t.ok(p and p.stats, "the Iridescent card's preview")
            t.eq(DmgFeed.perHit(p.stats), 12, "IRIDESCENT: +20% damage")
            t.eq(SH.damageLine(g, p.stats), "DAMAGE 10 > 12 A HIT")
            local row
            for _, r in ipairs(p.rows) do if r[3] == "damage" then row = r end end
            t.eq(row[2], "12/HIT", "the stats' row lit with it")
            t.eq(SH.damageLine(g, SH.offerPreview(g, "offer2").stats), nil, "a card that changes no damage: no line")
            t.eq(SH.offerPreview(g, "tide1"), nil, "not an offer: none")
            t.eq(g.items.static_spit, nil, "the run is left as it was")
            t.near(g.stats.damage, 1, 1e-9)
            -- (in the pane for the offer in focus, first)
            local info = SH.paneFor(g, { kind = "offer", i = 1, key = "offer1" })
            t.eq(info.lines[1].text, "DAMAGE 10 > 12 A HIT")
            -- LAST WAVE: the wave just played's three.
            g.run.waves[#g.run.waves].bySrc = { spit = 60, poison = 25, static_spit = 10, other = 5 }
            local rows = SH.lastWaveRows(g)
            t.eq(#rows, 3)
            t.eq(rows[1].text, "SPIT 60%"); t.ok(rows[1].lead)
            t.eq(rows[2].text, "POISON 25%")
            t.eq(rows[3].text, "STATIC SPIT 10%")
            t.ok(not rows[2].lead)
            t.ok(ui.damageSourceName("rank:VENOM") ~= "RANK:VENOM", "a family rule by its name")
        end, debug.traceback)
        app.game = was
        assert(ok, err)
    end,

    ["the stat pick shows damage a hit, before and after"] = function(t)
        assert(loadstring(S.read("main.lua"), "=main.lua"))()
        local ui = require("app").ui
        local g = H.startAtWave(2)
        g.draft = { kind = "stat", offers = { "sharper" } }
        local p = ui.statPreview(g, "sharper")
        local ch
        for _, c in ipairs(p.changes) do if c[1] == "DAMAGE" then ch = c end end
        t.ok(ch, "SHARPER changes the damage row")
        t.eq(ch[2], "10/HIT"); t.eq(ch[3], "11/HIT")
    end,

    ["a big hit's sparks reuse finished sprite entries, and cap a frame"] = function(t)
        local Effects = require("effects")
        local was, wasList, wasPool = Effects.sprites, Effects.list, Effects.spritePool
        local ok, err = xpcall(function()
            Effects.list, Effects.spritePool = {}, {}
            Effects.sprites = {                     -- (a stand-in set: every anim is one frame of 0.1 s)
                has = function() return true end,
                frameAt = function(_, _, _, tt) return 1, tt >= 0.1 end,
            }
            Effects.addSprite("hit_spark", "spark", 1, 2, false, nil, { k = 2, alpha = 0.5 })
            local e = Effects.list[1]
            Effects.updateSprites(0.2)
            t.eq(#Effects.list, 0); t.eq(Effects.spritePool[1], e, "the finished entry pooled")
            Effects.addSprite("hit_spark", "spark", 3, 4, false, nil, nil)
            t.eq(Effects.list[1], e, "reused, not a new table")
            t.eq(e.x, 3); t.eq(e.t, 0); t.eq(e.k, nil); t.eq(e.alpha, nil)
            -- Ten big hits in one frame: three throw sparks, all ten flash.
            require("fx_damage"); local fx = require("app").fx
            fx.hitFlash = fx.hitFlash or setmetatable({}, { __mode = "k" })
            Effects.list = {}
            local fishes = {}
            for i = 1, 10 do fishes[i] = fish(); DmgFeed.big(fishes[i], 100, 100, 2) end
            fx.feelBigHits()
            t.eq(#Effects.list, fx.BIG_BURSTS)
            for i = 1, 10 do t.ok((fx.hitFlash[fishes[i]] or 0) >= fx.BIG_FLASH[2], "each flashes") end
        end, debug.traceback)
        Effects.sprites, Effects.list, Effects.spritePool = was, wasList, wasPool
        assert(ok, err)
    end,
}
