-- The gulper (gulper.lua), the eel boss reworked behind Boss.GULPER (the
-- owner's picks, 2026-12-02: a jaw that unhinges, lengthens and balloons;
-- swallowed, you bite your way out; research/gulper-rework.md, local).
local Boss = require("boss")
local Gulper = require("gulper")
local Kit = require("bosskit")
local Game = require("game")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function world()
    return { w = 1280, h = 720, top = 40, bottom = 680, zoneBottom = 680, scale = 1 }
end
local function ctxFor(W, px, py)
    local fired = {}
    local ctx = { world = W, pelletSpeed = 300, px = px or 900, py = py or 400, live = 0, fired = fired,
        fire = function(x, y, ang, speed, pat) fired[#fired + 1] = { x = x, y = y, ang = ang, speed = speed, pat = pat } end,
        emit = function() end }
    return ctx
end
local function arrived(W)
    local b = H.switched({ GULPER = true }, Boss.new, "eel", W)
    b.entering, b.cy = 0, b.targetY
    return b
end
local function run(b, ctx, seconds)
    for _ = 1, math.floor(seconds / DT + 0.5) do Boss.update(b, DT, ctx) end
end
local function force(b, kind)
    Kit.ready(b)
    b.move, b.restT, b.stunned, b.recover = nil, 0, 0, 0
    for si, str in ipairs(Gulper.T.strings[b.phase]) do
        for pos, k in ipairs(str) do
            if k == kind then b.strIdx, b.strPos = si, pos - 1; b.chaseT = 99; return end
        end
    end
    error("no " .. kind .. " in phase " .. b.phase)
end
local function atPhase(b, f) for _, p in ipairs(b.list) do p.hp = p.max * f end end
-- Run until the move kind reaches stage (true), or give up (false).
local function untilStage(b, ctx, kind, stage, max)
    for _ = 1, math.floor((max or 6) / DT) do
        Boss.update(b, DT, ctx)
        local m = b.move
        if m and m.kind == kind and m.stage == stage then return true end
    end
    return false
end

return {
    -- The lab (2026-12-02): shots that hit the drawn head passed through
    -- outside the skull's touch circle, so ranged creatures took longest here.
    ["the head's whole drawn frame takes a shot as the maw, turned with it"] = function(t)
        local W = world()
        for _, tilt in ipairs({ 0, 0.5, -0.4 }) do
            local b = arrived(W)
            b.tilt = tilt
            local T = Gulper.T
            local hits = 0
            for _, a in ipairs({ { -36, -16 }, { -36, 16 }, { 30, -16 }, { 0, 17 } }) do
                local x, y = Gulper.at(b, a[1], a[2])
                local part = Gulper.hitTest(b, x - 2, y - 2, 4, 4)
                t.ok(part, "art (" .. a[1] .. ", " .. a[2] .. ") is inside the head: something takes it")
                if part == b.parts.maw then hits = hits + 1 end
            end
            t.ok(hits >= 2, "the head's corners soak as the maw (tilt " .. tilt .. ")")
            local x, y = Gulper.at(b, 0, T.head.h / 2 + 14)
            t.ok(Gulper.hitTest(b, x - 2, y - 2, 4, 4) ~= b.parts.maw, "below the frame: not the maw")
        end
    end,

    ["the switch: on, the eel boss is the gulper (by default); off, the old eel"] = function(t)
        local b = arrived(world())
        t.eq(b.rig, Gulper, "the gulper")
        t.eq(b.kind, "eel", "with the eel's kind (its sounds, hazards, light)")
        for _, id in ipairs({ "maw", "jaw", "plate", "coil1", "coil2", "coil3", "lure" }) do t.ok(b.parts[id], id) end
        t.eq(Boss.new("eel", world()).rig, Gulper, "on by default (shipped, 2026-12-06)")
        t.eq(H.switched({ GULPER = false }, Boss.new, "eel", world()).rig, require("eel"), "off: the old eel")
    end,

    ["shut, the jaw folds under the snout; open, it drops and lengthens"] = function(t)
        local b = arrived(world())
        local _, _, _, _, tx0, ty0 = Gulper.jawArt(b)
        local reach0 = math.sqrt((tx0 - Gulper.T.hinge[1]) ^ 2 + (ty0 - Gulper.T.hinge[2]) ^ 2)
        t.ok(math.abs(tx0 - Gulper.T.snout[1]) < 10 and math.abs(ty0 - Gulper.T.snout[2]) < 8, "its tip at the snout")
        t.ok(not Gulper.inMouth(b, b.cx + 100, b.cy + 60), "shut: no mouth")
        b.gape, b.unfold, b.inflate = Gulper.T.jaw.gape, 1, 1
        local _, _, _, _, tx1, ty1 = Gulper.jawArt(b)
        local reach1 = math.sqrt((tx1 - Gulper.T.hinge[1]) ^ 2 + (ty1 - Gulper.T.hinge[2]) ^ 2)
        t.ok(reach1 > reach0 * 1.15, "unfolded, it reaches further")
        t.ok(ty1 > ty0 + 30, "and hangs open below")
        local mx, my = Gulper.mouthCentre(b)
        t.ok(Gulper.inMouth(b, mx, my), "the pouch's middle is in the mouth")
    end,

    ["every move runs and ends, at every phase"] = function(t)
        for _, f in ipairs({ 1, 0.5, 0.2 }) do
            local W = world()
            local b = arrived(W)
            atPhase(b, f)
            local ctx = ctxFor(W, 700, 450)
            run(b, ctx, 0.1)
            for _, str in ipairs(Gulper.T.strings[b.phase]) do
                for _, kind in ipairs(str) do
                    force(b, kind)
                    local done = false
                    for _ = 1, math.floor(10 / DT) do
                        Boss.update(b, DT, ctx)
                        if b.lastMove == kind and not b.move then done = true; break end
                    end
                    t.ok(done, "phase " .. b.phase .. ": " .. kind .. " ends")
                end
            end
        end
    end,

    ["the lash: the outer bone kills while it swings, the hinge pocket does not; a dash bite on it parries"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W, b.cx + 160, b.cy + 120)
        force(b, "lash")
        t.ok(untilStage(b, ctx, "lash", "out"), "it swings")
        Boss.update(b, DT * 3, ctx)
        t.ok(b.jawArmed, "armed")
        local Hx, Hy, Jx, Jy, Tx, Ty = Gulper.jawPoints(b)
        local mx, my = (Jx + Tx) / 2, (Jy + Ty) / 2
        local hit, what = Gulper.hurts(b, mx - 4, my - 4, 8, 8)
        t.ok(hit and what == "lash", "the outer bone: the lash")
        local px, py = Hx + (Jx - Hx) * 0.3, Hy + (Jy - Hy) * 0.3
        local sx, sy = Gulper.at(b, 0, 0)
        if (px - sx) ^ 2 + (py - sy) ^ 2 > (Gulper.T.skull * b.S + 6) ^ 2 then
            t.ok(not Gulper.hurts(b, px - 3, py - 3, 6, 6), "the hinge's bone is safe")
        end
        local k = Gulper.onBite(b, b.parts.jaw)
        t.eq(k, Gulper.T.parry.mul, "a parry: the bite times five")
        t.ok(b.open > 0, "the throat opens")
    end,

    ["the engulf: it balloons and pulls, then the snap swallows a creature in its mouth"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W, b.cx + 260, b.cy + 140)
        local asked
        ctx.swallow = function(what) asked = what; return true end
        force(b, "engulf")
        t.ok(untilStage(b, ctx, "engulf", "balloon"), "it balloons")
        Boss.update(b, DT, ctx)
        t.ok(b.pull, "pulling the water in")
        t.ok(b.inflate > 0, "the pouch filling")
        -- hold the creature in its mouth for the snap
        for _ = 1, math.floor(3 / DT) do
            local mx, my = Gulper.mouthCentre(b)
            ctx.px, ctx.py = mx, my
            Boss.update(b, DT, ctx)
            if b.swallow then break end
        end
        t.eq(asked, "engulf", "the snap asked to swallow it")
        t.ok(b.swallow, "swallowed")
        local x, y = Gulper.inside(b)
        t.ok(x and y, "a bulge in its throat")
    end,

    ["the engulf misses a creature outside its mouth, and it breathes the water out"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W, b.cx + 260, b.cy + 140)
        local asked = false
        ctx.swallow = function() asked = true; return true end
        force(b, "engulf")
        t.ok(untilStage(b, ctx, "engulf", "snap", 8) or untilStage(b, ctx, "engulf", "after", 8), "it snaps")
        ctx.px, ctx.py = 40, W.top + 20                       -- far away
        run(b, ctx, 1.0)
        t.ok(not asked and not b.swallow, "nothing swallowed")
        t.ok(#ctx.fired >= Gulper.T.engulf.jets, "the gill jets")
        t.ok((b.enraged or 0) > 0, "its channel done: it enrages")
    end,

    ["three dash bites on the ballooning pouch break the engulf"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W, b.cx + 260, b.cy + 140)
        ctx.swallow = function() return true end
        force(b, "engulf")
        t.ok(untilStage(b, ctx, "engulf", "balloon"), "it balloons")
        for _ = 1, Kit.T.channel.bites do Gulper.onBite(b, b.parts.maw) end
        t.ok(Kit.stunned(b), "stunned")
        run(b, ctx, 0.1)
        t.ok(not b.swallow and not b.pull, "no snap, no pull")
    end,

    ["swallowed: three bites from inside burst out, stunning it open; or it digests and spits"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W)
        b.swallow = { t = 0, bites = 0 }
        local x0, y0 = Gulper.inside(b)
        run(b, ctx, 1.0)
        local x1, y1 = Gulper.inside(b)
        t.ok((x1 - x0) ^ 2 + (y1 - y0) ^ 2 > 25, "the bulge slides down its throat")
        t.ok(not Gulper.biteInside(b, ctx), "one bite")
        t.ok(not Gulper.biteInside(b, ctx), "two")
        local out, ox, oy = Gulper.biteInside(b, ctx)
        t.ok(out and ox and oy, "three: out")
        t.ok(Kit.stunned(b) and b.open > 0 and b.armor == 0, "stunned, open, its armor gone")
        t.ok(not b.swallow, "nothing inside")
        -- digested
        local b2 = arrived(W)
        local ctx2 = ctxFor(W)
        b2.swallow = { t = 0, bites = 0 }
        run(b2, ctx2, Gulper.T.swallow.digest + 0.1)
        t.ok(Gulper.digested(b2), "digested")
        local sx, sy = Gulper.spit(b2, ctx2)
        t.ok(sx and sy and not b2.swallow, "spat out")
        t.ok(#ctx2.fired >= Gulper.T.engulf.jets, "with the water")
    end,

    ["its jaw broken: no lash, engulf or scoops; it still lunges"] = function(t)
        local W = world()
        local b = arrived(W)
        b.parts.jaw.dead, b.parts.jaw.hp = true, 0
        local ctx = ctxFor(W, b.cx + 500, b.cy)
        for _, kind in ipairs({ "lash", "engulf", "scoops" }) do
            force(b, kind)
            run(b, ctx, 0.05)
            t.ok(not (b.move and b.move.kind == kind), kind .. ": not without its jaw")
        end
        force(b, "lungefeed")
        run(b, ctx, 0.05)
        t.ok(b.move and b.move.kind == "lungefeed", "the lunge")
    end,

    -- The game's side (game.lua: ctx.swallow, Game.swallowedTick).
    ["in a run: swallowed is a hit; dashes from inside bite the throat, the third bursts out"] = function(t)
        local g = H.startAtWave(8, 3, "spitfin")
        H.switched({ GULPER = true }, function()
            g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
            g:update(DT, {}); g.waveTimer = 0; g:update(DT, {})
        end)
        local b = g.boss
        t.eq(b.rig, Gulper, "the gulper")
        b.entering, b.cy = 0, b.targetY
        H.whole(g)
        local p = g.player
        p.invulnerable, p.dashSafe, p.dashTimer = 0, 0, 0
        local life = H.life(g)
        local heavy = require("health").damageFor(g, { kind = "boss", move = "swallow" })
        t.ok(g.bossCtx.swallow("engulf"), "swallowed")
        b.swallow = { t = 0, bites = 0 }
        t.near(H.life(g), life - heavy, 1e-6, "a heavy blow for the swallow")
        g.dashCharges = 3
        local hp0 = b.parts.maw.hp
        for _ = 1, 3 do
            g:update(DT, { dash = true })
            g:update(DT, {})
        end
        t.ok(b.parts.maw.hp < hp0, "the bites hurt its throat")
        t.ok(not g.swallowed and not b.swallow, "burst out")
        t.ok(Kit.stunned(b), "it is stunned")
        t.ok(p.invulnerable > 0, "a moment untouchable")
    end,

    ["in a run: not out in time, digested: spat out, another heavy blow"] = function(t)
        local g = H.startAtWave(8, 3, "spitfin")
        H.switched({ GULPER = true }, function()
            g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
            g:update(DT, {}); g.waveTimer = 0; g:update(DT, {})
        end)
        local b = g.boss
        b.entering, b.cy = 0, b.targetY
        H.whole(g)
        g.hp = 100          -- (the two blows, 96 at this depth, are more than a base creature's 50 health and 20 chitin: W70)
        local p = g.player
        p.invulnerable, p.dashSafe, p.dashTimer = 0, 0, 0
        local life = H.life(g)
        local heavy = require("health").damageFor(g, { kind = "boss", move = "digest" })
        t.ok(g.bossCtx.swallow("engulf"), "swallowed")
        b.swallow = { t = 0, bites = 0 }
        g.dashCharges = 0
        H.run(g, Gulper.T.swallow.digest + 0.3, {})
        t.ok(not g.swallowed, "out")
        t.near(H.life(g), life - 2 * heavy, 1e-6, "two heavy blows in all")
        t.eq(g.mode, "playing", "and still alive")
    end,

    ["in a run: a dash through the snap is untouchable (and a close dodge)"] = function(t)
        local g = H.startAtWave(8, 3, "spitfin")
        H.switched({ GULPER = true }, function()
            g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
            g:update(DT, {}); g.waveTimer = 0; g:update(DT, {})
        end)
        local b = g.boss
        b.entering = 0
        g.player.dashTimer, g.player.dashSafe = 0.1, 0.2
        t.ok(not g.bossCtx.swallow("engulf"), "not swallowed")
        t.ok(not g.swallowed, "free")
        t.ok(b.open > 0, "a close dodge opens its throat")
    end,

    ["a whole fight runs, the creature untouchable, without error"] = function(t)
        local g = H.startAtWave(8, 5, "anglerfish")
        H.switched({ GULPER = true }, function()
            g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
            g:update(DT, {}); g.waveTimer = 0; g:update(DT, {})
            local b = g.boss
            for i = 1, math.floor(40 / DT) do
                if not g.boss then break end
                g.player.invulnerable = 1
                if i % 300 == 0 then for _, part in ipairs(b.list) do part.hp = part.hp * 0.8 end end
                g:update(DT, { dash = (i % 50 == 0), moveX = math.sin(i * 0.01), moveY = 0.3 })
            end
        end)
        t.ok(true)
    end,
}
