-- The creature's readability and growth (clarity.lua; 2026-12-05): three
-- settings on by default, and the rule that it grows at each molt, drawn
-- bigger and its hurt box half as much.
local Clarity = require("clarity")
local Settings = require("settings")
local Game = require("game")
local RunSave = require("runsave")
local Attackers = require("attackers")
local Hazards = require("hazards")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A run at wave n with nothing acting and the creature open to a hit: no fish
-- but what a test puts in (some still owed, so the wave does not end).
local function open(n, creature)
    local g = H.startAtWave(n, 3, creature)
    H.calm(g)
    g.fireCooldown = math.huge
    g.aliens, g.bullets, g.pickups, g.clouds = {}, {}, {}, {}
    g.budgetLeft = 5
    g.player.invulnerable, g.player.dashSafe = 0, 0
    return g
end
-- The creature's middle.
local function mid(g)
    local p = g.player
    return p.x + p.w / 2, p.y + p.h / 2
end
-- An enemy pellet standing gap px right of the creature's base box.
local function pellet(g, gap)
    local p = g.player
    local _, y = mid(g)
    return { x = p.x + p.w + gap, y = y - 4.5, w = 9, h = 9, owner = "alien", kind = "pellet", vx = 0, vy = 0, from = "drone" }
end
-- True when one tick of g with thing in place hurts it (chitin or health).
local function costs(g, place)
    local before = g.hp + g.chitin
    place(g)
    g:update(DT, {})
    return g.hp + g.chitin < before - 1e-6
end

-- main.lua and its screens read as text: drawing runs only in the game.
local function mainSource(t)
    local src = love.filesystem.load("source.lua")().all()
    t.ok(src:find("love.load", 1, true), "main.lua read")
    return src
end

return {
    ["the three readability settings are on by default, kept when off, and an older file gets them on"] = function(t)
        local d = Settings.defaults()
        local n = 0
        for k in pairs(Settings.CLARITY) do n = n + 1; t.eq(d[k], true, k .. " on by default") end
        t.eq(n, 3)
        for _, k in ipairs({ "creatureMarker", "fadeOwnFx", "chitinPips" }) do t.ok(Settings.CLARITY[k], k) end
        local s = Settings.defaults()
        for k in pairs(Settings.CLARITY) do s[k] = false end
        local back = Settings.parse(Settings.serialize(s))
        for k in pairs(Settings.CLARITY) do t.eq(back[k], false, k .. " kept off") end
        local old = Settings.parse("hudScale = 1\n")
        for k in pairs(Settings.CLARITY) do t.eq(old[k], true, k .. " on in an older file") end
        t.eq(Settings.parse("chitinPips = maybe\n").chitinPips, true, "a bad value: the default")
        local one = Settings.defaults()
        one.fadeOwnFx = false
        local b1 = Settings.parse(Settings.serialize(one))
        t.eq(b1.fadeOwnFx, false); t.eq(b1.creatureMarker, true); t.eq(b1.chitinPips, true)
    end,

    ["growing at each molt is the game's rule, no setting"] = function(t)
        t.eq(Settings.CLARITY.growAtMolts, nil)
        t.eq(Settings.defaults().growAtMolts, nil)
        local old = Settings.parse("growAtMolts = false\n")          -- (a trial file's switch: ignored)
        t.eq(old.growAtMolts, nil)
        t.ok(not Settings.serialize(Settings.defaults()):find("growAtMolts", 1, true))
    end,

    ["the hurt box grows half as much as the drawing at each depth, about the same middle"] = function(t)
        local want = { { wave = 1, k = 1, w = 15, h = 24 }, { wave = 5, k = 1.16, w = 17.4, h = 27.84 },
            { wave = 9, k = 1.3712, w = 20.568, h = 32.9088 } }
        for _, d in ipairs(want) do
            local g = open(d.wave)
            local p = g.player
            t.near(Clarity.hurtK(g.world.scale), d.k, 1e-9, "wave " .. d.wave .. ": half the drawing's growth")
            t.near(Clarity.hurtK(g.world.scale), 1 + (Clarity.growK(g.world.scale) - 1) / 2, 1e-12)
            local b = Clarity.hurtBox(g)
            t.near(b.w, d.w, 1e-9, "wave " .. d.wave .. ": wide"); t.near(b.h, d.h, 1e-9, "tall")
            t.near(b.x + b.w / 2, p.x + p.w / 2, 1e-9, "the same middle"); t.near(b.y + b.h / 2, p.y + p.h / 2, 1e-9)
            t.near(Clarity.hurtRadius(g), d.w * 0.35, 1e-9, "the round the lines and clouds test")
            t.eq(p.w, 15, "the base box keeps its size"); t.eq(p.h, 24)
        end
    end,

    ["a shot just past the base box hits from the second depth, not in the first"] = function(t)
        for _, d in ipairs({ { 1, 0.5, false }, { 5, 0.5, true }, { 5, 1.5, false }, { 9, 2.5, true }, { 9, 3.0, false } }) do
            local g = open(d[1])
            t.eq(costs(g, function(s) s.bullets = { pellet(s, d[2]) } end), d[3], "wave " .. d[1] .. ", " .. d[2] .. " px out")
        end
    end,

    ["a fish's touch, a Latcher, a cloud and a ray's line read the hurt box too"] = function(t)
        local function fish(g, kind, gap)
            local e = require("swarm").newEnemy(g, kind, nil)
            local p = g.player
            local x, y = mid(g)
            e.state, e.cx, e.cy, e.vx, e.vy = "crawling", p.x + p.w + gap + e.w / 2, y, 0, 0
            e.crawl = 0
            e.x, e.y = e.cx - e.w / 2, e.cy - e.h / 2
            g.aliens = { e }
            return e
        end
        for _, d in ipairs({ { 1, false }, { 5, true } }) do
            local wave, hit = d[1], d[2]
            t.eq(costs(open(wave), function(g) fish(g, "drone", 0.5) end), hit, "wave " .. wave .. ": a ram")
            local g = open(wave)
            local l = fish(g, "latcher", 0.5)
            g:update(DT, {})
            t.eq(l.state == "latched", hit, "wave " .. wave .. ": a latch")
            -- (A venom cloud armed, its edge 5.6 px from the middle: the base round is 5.25, the second depth's 6.09.)
            t.eq(costs(open(wave), function(s)
                local x, y = mid(s)
                local C = Hazards.CLOUD.venom
                s.clouds = { { kind = "venom", x = x + C.r * s.world.scale + 5.6, y = y, r = C.r * s.world.scale,
                    t = C.arm, life = C.life, arm = C.arm } }
            end), hit, "wave " .. wave .. ": a cloud")
            t.eq(costs(open(wave), function(s)
                local _, y = mid(s)
                local R = Attackers.RAY
                s.rayLines = { { y = y - R.WIDTH / 2 - 5.6 - R.SPEED * DT, hit = false, speed = R.SPEED } }
            end), hit, "wave " .. wave .. ": a ray's line")
        end
    end,

    ["a Latcher clings at the hurt box's edge"] = function(t)
        for _, wave in ipairs({ 1, 5, 9 }) do
            local g = open(wave)
            local e = require("swarm").newEnemy(g, "latcher", nil)
            local x, y = mid(g)
            e.state, e.latchT, e.latchA, e.cx, e.cy = "latched", 0, 0, x, y
            g.aliens = { e }
            g:update(DT, {})
            x, y = mid(g)
            local _, hh = Clarity.hurtSize(g)
            t.near(e.cx - x, hh / 2 + 9, 1e-6, "wave " .. wave)
        end
    end,

    -- (Drawing runs only in the game, so the drawing's order is read.)
    ["a clinging Latcher and its bite arc are drawn once, over the body and under the shots"] = function(t)
        local src = mainSource(t)
        local world = src:match("local function drawWorld%(state%).-\nend")
        t.ok(world, "drawWorld found")
        local body = world:find('fx.drawCreatureMarker(state, "body")', 1, true)
        local cling = world:find("fx.drawClinging(state)", 1, true)
        local hazards = world:find("fx.drawBossHazards(state)", 1, true)
        local shots = world:find("fx.drawEnemyShots(state)", 1, true)
        t.ok(body and cling and hazards and shots and body < cling and cling < hazards and cling < shots, "the order")
        t.ok(src:find("a.state ~= \"queued\" and not fx.clingsOver(a) then fx.drawEnemyBody(a, t)", 1, true), "its body left out of the swarm's pass")
        t.ok(src:find("not fx.statusShine(a) and not fx.clingsOver(a)", 1, true), "and its light")
        t.ok(src:match("function fx%.drawClinging.-\nend"):find("fx.drawLatchTell(a)", 1, true), "its bite arc with it")
    end,

    ["the meat is taken from as near as before at the third depth"] = function(t)
        local g = open(9)
        local x, y = mid(g)
        local r = g.stats.pickupRadius
        g.pickups = { { kind = "meat", cx = x + r + 2, cy = y, vx = 0, vy = 0, t = 0, phase = 0 } }
        g:update(DT, {})
        t.eq(#g.pickups, 1, "just past the pickup's reach: left (the hurt box does not widen it)")
    end,

    ["a run saved in the second depth comes back its size there"] = function(t)
        for _, wave in ipairs({ 5, 6 }) do                  -- (5: the checkpoint is taken before the depth's first wave)
            local snap
            Game.onCheckpoint = function(state, kind)
                if state.wave == wave then snap = assert(RunSave.snapshot(state, kind, "test")) end
            end
            local a = H.startAtWave(wave, 7)
            Game.onCheckpoint = nil
            t.ok(snap, "a checkpoint at wave " .. wave)
            local b, kind = RunSave.load(snap, Game)
            Game.resumeCheckpoint(b, kind)
            t.near(b.world.scale, 1.2, 1e-9, "wave " .. wave .. ": the second depth's water")
            t.near(Clarity.growK(b.world.scale), 1.32, 1e-9, "drawn as grown")
            local w, h = Clarity.hurtSize(b)
            t.near(w, 17.4, 1e-9, "its hurt box"); t.near(h, 27.84, 1e-9)
            local aw, ah = Clarity.hurtSize(a)
            t.near(w, aw, 1e-12); t.near(h, ah, 1e-12)
        end
    end,

    ["the Jaw's stalk starts at the grown maw"] = function(t)
        local g = open(1)
        local p = g.player
        local x, y = Clarity.maw(p, Clarity.growK(1))
        t.near(x, p.x + p.w / 2, 1e-9); t.near(y, p.y, 1e-9, "wave 1: the maw it launches from")
        local mx, my = mid(g)
        for _, scale in ipairs({ 1.2, 1.44 }) do
            local k = Clarity.growK(scale)
            x, y = Clarity.maw(p, k)
            t.near(x, mx, 1e-9)
            t.near(my - y, p.h / 2 * k, 1e-9, "scale " .. scale .. ": out with the drawing")
            t.ok(y < p.y, "ahead of the base box's top")
        end
        local src = mainSource(t)
        local jaw = src:match("drawOneJaw = function.-\nend")
        t.ok(jaw and jaw:find("Clarity.maw(p, fx.growK)", 1, true), "the drawn Jaw uses it")
    end,

    ["spit, shells, spines and the Jaw leave from the grown maw at each depth"] = function(t)
        for _, wave in ipairs({ 1, 5, 9 }) do
            local at = "wave " .. wave .. ": "
            local function ready(creature, card)
                local g = open(wave, creature)
                if card then H.give(g, card) end
                g.stats.bulletSpeed = 0                 -- (the globs stay where they left from)
                g.bullets, g.fireCooldown = {}, 0
                return g, Clarity.mouthOut(g)
            end
            local function mine(g)
                local list = {}
                for _, b in ipairs(g.bullets) do if b.owner == "player" then list[#list + 1] = b end end
                return list
            end
            local g, out = ready("spitfin")
            t.near(out, g.player.h / 2 * (Clarity.growK(g.world.scale) - 1), 1e-9)
            if wave == 1 then t.eq(out, 0, "wave 1: the base box's top") end
            g:update(DT, { aimX = 0, aimY = -1 })
            local b = mine(g)[1]
            t.near(b.y + b.h, g.player.y - out, 1e-6, at .. "spit, straight up")
            g, out = ready("spitfin")
            g:update(DT, { aimX = 1, aimY = 0 })
            b = mine(g)[1]
            t.near(b.x + b.w / 2, mid(g) + 18 + out, 1e-6, at .. "spit, aimed")
            g, out = ready("deepshell")
            g.shellCharges = 1
            g:update(DT, { aimX = 0, aimY = -1 })
            b = mine(g)[1]
            t.ok(b.shell, at .. "a shell")
            t.near(b.y + b.h, g.player.y - out, 1e-6, at .. "a shell")
            g, out = ready("spitfin", "spine_burst")
            g:update(DT, { aimX = 0, aimY = -1 })
            b = mine(g)[1]
            local x, y = mid(g)
            t.near(math.sqrt((b.x + b.w / 2 - x) ^ 2 + (b.y - y) ^ 2), 24 + out, 1e-6, at .. "Spine Burst")
            g, out = ready("moray")
            g.bombCharges = 1
            g:update(DT, { bomb = true, aimX = 0, aimY = -1, fire = false })
            t.ok(g.jaw, at .. "the Jaw out")
            t.near(g.jaw.oy, g.player.y - out, 1e-6, at .. "the Jaw")
            local _, drawn = Clarity.maw(g.player, Clarity.growK(g.world.scale))
            t.near(g.jaw.oy, drawn, 1e-9, at .. "where its stalk is drawn from")
        end
    end,

    ["your effects thin to the floor at the creature and are whole from 80 screen px"] = function(t)
        t.eq(Clarity.FADE_RADIUS, 80)
        t.near(Clarity.fadeAt(0), Clarity.FADE_FLOOR, 1e-9, "at the creature")
        t.near(Clarity.fadeAt(Clarity.FADE_INNER), Clarity.FADE_FLOOR, 1e-9, "inside the inner ring")
        t.near(Clarity.fadeAt(80), 1, 1e-9, "at the radius")
        t.near(Clarity.fadeAt(500), 1, 1e-9, "far away")
        local a, b = Clarity.fadeAt(40), Clarity.fadeAt(60)
        t.ok(a > Clarity.FADE_FLOOR and a < b and b < 1, "rising between")
        t.near(Clarity.fadeAt(160, 160), 1, 1e-9, "a wider radius (a grown creature)")
        t.near(Clarity.fadeAt(Clarity.FADE_INNER * 2, 160), Clarity.FADE_FLOOR, 1e-9, "its inner ring widens with it")
    end,

    ["grown at each molt, the creature reads bigger on screen, never smaller"] = function(t)
        local Waves = require("waves")
        t.near(Clarity.growK(1), 1, 1e-9, "wave 1: its own size")
        local last = 1
        for d, scale in ipairs(Waves.WORLD_SCALE) do
            local on = Clarity.onScreen(scale)
            t.ok(on >= last - 1e-9, "depth " .. d .. ": no smaller on screen than the depth before")
            t.ok(Clarity.growK(scale) >= scale - 1e-9, "depth " .. d .. ": drawn at least the camera's pull-back")
            last = on
        end
        t.near(Clarity.onScreen(1.2), 1.1, 1e-6, "the first molt: 10% bigger on screen")
        t.near(Clarity.onScreen(1.44), 1.21, 1e-6, "the second: 21%")
    end,

    ["the bars: faint at rest, lit and flashing on a hit, lit by a heal, then faint again"] = function(t)
        local P = Clarity.newPips()
        Clarity.stepPips(P, 1 / 60, 20, 100)
        t.near(Clarity.pipAlpha(P, 100, 100), Clarity.REST_A, 1e-9, "faint at rest")
        t.eq(Clarity.flashOn(P, 0, 1), false, "no flash at rest")
        Clarity.stepPips(P, 1 / 60, 5, 100)
        t.near(P.crack, Clarity.CRACK - 1 / 60, 1e-9, "the chitin cracked: the flash runs")
        t.near(Clarity.pipAlpha(P, 100, 100), 1, 1e-9, "the bars lit")
        local seen = {}
        for i = 0, 15 do seen[Clarity.flashOn(P, i / 32, 1)] = true end
        t.ok(seen[true] and seen[false], "the hit flashes")
        t.eq(Clarity.flashOn(P, 1 / 32, 0), true, "reduced flashes: steady")
        for _ = 1, math.ceil(Clarity.ALERT * 60) + 1 do Clarity.stepPips(P, 1 / 60, 5, 100) end
        t.eq(Clarity.flashOn(P, 0, 1), false, "the flash ran out")
        t.near(Clarity.pipAlpha(P, 100, 100), Clarity.REST_A, 1e-9, "faint again")
        Clarity.stepPips(P, 1 / 60, 15, 100)
        t.near(Clarity.pipAlpha(P, 100, 100), Clarity.REST_A, 1e-9, "the chitin regrowing lights nothing")
        Clarity.stepPips(P, 1 / 60, 15, 80)
        t.ok(P.crack > 0, "a hit to the health flashes too")
        for _ = 1, math.ceil(Clarity.ALERT * 60) + 1 do Clarity.stepPips(P, 1 / 60, 15, 80) end
        Clarity.stepPips(P, 1 / 60, 15, 100)
        t.ok(Clarity.pipAlpha(P, 100, 100) > Clarity.REST_A, "a heal lights them")
        t.eq(P.crack, 0, "and flashes nothing")
    end,

    ["low health is never faint: below half, and critical"] = function(t)
        local P = Clarity.newPips()
        Clarity.stepPips(P, 5, 20, 100)
        t.eq(Clarity.low(100, 100), 0); t.eq(Clarity.low(51, 100), 0)
        t.eq(Clarity.low(50, 100), 1, "half: low (Health.LOW)"); t.eq(Clarity.low(26, 100), 1)
        t.eq(Clarity.low(25, 100), 2, "a quarter: critical (Health.CRITICAL)"); t.eq(Clarity.low(0, 100), 2)
        t.eq(Clarity.low(0, 0), 0, "no health to show")
        t.near(Clarity.pipAlpha(P, 40, 100), 1, 1e-9, "low: lit")
        t.near(Clarity.pipAlpha(P, 10, 100), 1, 1e-9, "critical: lit")
        t.near(Clarity.pipAlpha(P, 60, 100), Clarity.REST_A, 1e-9, "above half: faint at rest")
    end,

    -- The drawn core and pips (art job 38): where they go, which anim, which crack frame.
    ["the core's frame middle lands on the hitbox's middle at every depth"] = function(t)
        for _, v in ipairs({ 1, 1.2, 1.44 }) do
            local k = 3 * v
            local x, y = Clarity.corePlace(100.4, 60.7, k)
            t.eq(x, math.floor(100.4 - 2 * k + 0.5)); t.eq(y, math.floor(60.7 - 2 * k + 0.5))
            t.eq(x, math.floor(x), "on a whole world unit"); t.eq(y, math.floor(y))
            t.near(x + 2 * k, 100.4, 0.5 + 1e-9, "its middle is the creature's")
            t.near(y + 2 * k, 60.7, 0.5 + 1e-9)
        end
    end,

    ["the bars are centred, the chitin's one art pixel over the health's, their bottom on the line"] = function(t)
        for _, v in ipairs({ 1, 1.2, 1.44 }) do
            local k = 3 * v
            local x, hy, chy, w, hh, ch = Clarity.barPlace(k, 200.3, 80)
            t.eq(w, math.floor(Clarity.BAR_W * k + 0.5), "BAR_W art px wide")
            t.near(x + w / 2, 200.3, 0.5 + 1e-9, "centred")
            t.eq(hy + hh, 80, "the health bar's bottom on the line")
            t.eq(hh, math.floor(Clarity.HP_H * k + 0.5)); t.eq(ch, math.floor(Clarity.CHITIN_H * k + 0.5))
            t.eq(hy - (chy + ch), math.floor(k + 0.5), "an art pixel apart")
            for _, n in ipairs({ x, hy, chy, w, hh, ch }) do t.eq(n, math.floor(n), "whole world units") end
        end
    end,

    -- (Drawing runs only in the game, so the code is read: the sprites, and the rectangles as the fallback.)
    ["the core is drawn from its sprite, the rectangles kept as the fallback; the bars are rectangles"] = function(t)
        local src = mainSource(t)
        local marker = src:match("function fx%.drawCreatureMarker.-\nend")
        t.ok(marker, "drawCreatureMarker found")
        t.ok(marker:find('fx.readabilityArt("creature_core", { "core" })', 1, true), "the core's sprite")
        t.ok(marker:find("Clarity.corePlace(cx, cy, k)", 1, true), "placed by Clarity")
        local drawn, fallback = marker:find("love.graphics.draw(art.image", 1, true), marker:find('rectangle("fill", x - rim', 1, true)
        t.ok(drawn and fallback and drawn < fallback, "the rectangles follow, for a missing sprite")
        t.ok(marker:find("fx.MARK_RIM", 1, true), "the rim is still drawn from the rig's mesh")
        local pips = src:match("function fx%.drawChitinPips.-\nend")
        t.ok(pips, "drawChitinPips found")
        t.ok(pips:find("Clarity.barPlace(k, cx, bottom)", 1, true), "the bars placed by Clarity")
        t.ok(pips:find("Clarity.flashOn(P, t, fx.flickerK())", 1, true), "the hit's flash from Clarity, steady when reduced")
        t.ok(pips:find("state.hp", 1, true) and pips:find("state.chitin", 1, true), "health and chitin both drawn")
        local helper = src:match("function fx%.readabilityArt.-\nend")
        t.ok(helper and helper:find("if not e then return nil end", 1, true), "a missing entity gives nil")
        t.ok(helper:find("not (e.anims[a] and e.anims[a].quads[1])", 1, true), "and so does a missing anim")
    end,
}
