-- The Dread Squid reworked (dreadsquid.lua), the final boss in three acts,
-- behind Boss.DREAD (the owner's picks, 2026-12-02; research/squid-rework.md,
-- local).
local Boss = require("boss")
local Dread = require("dreadsquid")
local Kit = require("bosskit")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function world()
    return { w = 1280, h = 720, top = 40, bottom = 680, zoneBottom = 680, scale = 1 }
end
local function ctxFor(W, px, py)
    local fired = {}
    local ctx = { world = W, pelletSpeed = 300, px = px or 640, py = py or 560, live = 0, fired = fired,
        fire = function(x, y, ang, speed, pat) fired[#fired + 1] = { x = x, y = y } end,
        emit = function() end }
    return ctx
end
local function arrived(W)
    local b = H.switched({ DREAD = true }, Boss.new, "squid", W)
    b.entering = 0
    return b
end
local function run(b, ctx, seconds)
    for _ = 1, math.floor(seconds / DT + 0.5) do Boss.update(b, DT, ctx) end
end
local function force(b, kind)
    Kit.ready(b)
    b.move, b.restT, b.stunned, b.recover = nil, 0, 0, 0
    for si, str in ipairs(Dread.T.strings[b.phase]) do
        for pos, k in ipairs(str) do
            if k == kind then b.strIdx, b.strPos = si, pos - 1; b.chaseT = 99; return end
        end
    end
    error("no " .. kind .. " in act " .. b.phase)
end
local function eyeTo(b, f) b.parts.eye.hp = b.parts.eye.max * f end
local function toAct(b, ctx, act)
    if act >= 2 then eyeTo(b, 0.69); run(b, ctx, Dread.T.rise + 0.1) end
    if act >= 3 then eyeTo(b, 0.34); run(b, ctx, Dread.T.abyss + 0.1) end
end

return {
    ["the switch: on, the squid boss is the Dread Squid (by default); off, the old squid"] = function(t)
        local b = arrived(world())
        t.eq(b.rig, Dread, "the rework")
        t.eq(b.kind, "squid", "with the squid's kind")
        for _, id in ipairs({ "eye", "beak", "mantle", "arm1", "arm2", "club1", "club2" }) do t.ok(b.parts[id], id) end
        t.eq(b.parts.core, b.parts.eye, "the eye is its core")
        t.eq(Boss.new("squid", world()).rig, Dread, "on by default (shipped, 2026-12-06)")
        t.eq(H.switched({ DREAD = false }, Boss.new, "squid", world()).rig, require("squid"), "off: the old squid")
    end,

    ["the prelude: the eye opens in the dark, untouchable"] = function(t)
        local b = H.switched({ DREAD = true }, Boss.new, "squid", world())
        local ctx = ctxFor(world())
        t.ok(b.entering > 0 and Dread.shielded(b, b.parts.eye), "untouchable")
        run(b, ctx, 1.0)
        local mid = b.eyeOpen
        run(b, ctx, Dread.T.prelude)
        t.ok(b.eyeOpen == 1 and mid < 1, "the eye opens")
        t.ok(not Dread.shielded(b, b.parts.eye), "then it can be hurt")
    end,

    -- The owner, 2026-12-06: broken armor stays off until the boss's next big
    -- move or phase; the Dread Squid's phases are its acts.
    ["its armor, broken, stays off through an act and comes back whole as the next act begins"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W)
        run(b, ctx, 0.2)
        Boss.damage(b, b.parts.eye, b.armorMax)
        t.eq(b.armor, 0, "broken")
        b.restT = 99
        run(b, ctx, 10)
        t.eq(b.armor, 0, "still off ten seconds on")
        toAct(b, ctx, 2)
        t.eq(b.act, 2)
        t.near(b.armor, b.armorMax, 1e-9, "the Grapple: whole again")
        Boss.damage(b, b.parts.eye, b.armorMax)
        eyeTo(b, 0.34)
        run(b, ctx, Dread.T.abyss + 0.2)
        t.eq(b.act, 3)
        t.near(b.armor, b.armorMax, 1e-9, "Last Light: whole again")
    end,

    ["the acts: It Rises at 70% (its arms grip the walls), Into the Abyss at 35%, the Embrace at 10%"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W)
        run(b, ctx, 0.2)
        t.eq(b.act, 1)
        t.ok(b.dark >= 1, "the Watcher: in the dark")
        eyeTo(b, 0.69)
        run(b, ctx, 0.1)
        t.ok(b.trans and b.trans.kind == "rise", "it rises")
        t.ok(Dread.shielded(b, b.parts.eye), "untouchable while it does")
        run(b, ctx, Dread.T.rise)
        t.eq(b.act, 2, "the Grapple")
        t.ok(b.arena and b.arena.left > 0 and b.arena.right < W.w, "the arena narrowed")
        t.ok(b.dark < 1, "in view")
        eyeTo(b, 0.34)
        run(b, ctx, 0.1)
        t.ok(b.trans and b.trans.kind == "abyss", "into the abyss")
        run(b, ctx, Dread.T.abyss)
        t.eq(b.act, 3, "Last Light")
        t.ok(not b.arena, "it let go of the walls")
        t.ok(b.dark > 1, "the deepest dark")
        eyeTo(b, 0.09)
        run(b, ctx, 0.1)
        t.ok(b.embrace and b.embraceRing, "the Embrace")
        t.ok(Dread.shielded(b, b.parts.eye), "only the three bites end it")
    end,

    ["the Embrace: three bites on the eye, and the finale beats it"] = function(t)
        local W = world()
        local b = arrived(W)
        local finished = false
        local ctx = ctxFor(W)
        ctx.finish = function() finished = true end
        toAct(b, ctx, 3)
        eyeTo(b, 0.09)
        run(b, ctx, 0.2)
        t.ok(b.embrace, "the Embrace")
        for _ = 1, Kit.T.channel.bites do Dread.onBite(b, b.parts.eye) end
        t.ok(b.finale and not b.embrace, "the finale")
        run(b, ctx, 0.5)
        t.ok(finished, "it asked the game to beat it")
    end,

    ["the Embrace closing: a heavy hit, the eye heals a little, again"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W)
        toAct(b, ctx, 3)
        eyeTo(b, 0.05)
        run(b, ctx, 0.2)
        local hp = b.parts.eye.hp
        local slammed = false
        for _ = 1, math.floor((Dread.T.embrace.time + 0.2) / DT) do
            Boss.update(b, DT, ctx)
            for _, z in ipairs(b.hazards) do if z.kind == "slam" and z.move == "embrace" then slammed = true end end
        end
        t.ok(slammed, "it closed: a heavy hit")
        t.ok(b.parts.eye.hp > hp, "the eye healed a little")
        t.ok(b.parts.eye.hp <= b.parts.eye.max * Dread.T.acts[3] + 1e-9, "never past the Embrace's start")
        t.ok(b.embrace and b.embraceRing.r > Dread.T.embrace.to * b.k * 2, "and the ring starts again, far out")
    end,

    ["the Gaze: its light rests on you, two arms slam there; three parries sever an arm"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W, 700, 520)
        for parry = 1, Dread.T.gaze.parries do
            force(b, "gaze")
            local struck = false
            for _ = 1, math.floor(4 / DT) do
                Boss.update(b, DT, ctx)
                if b.arms[1] and b.arms[1].lodged then struck = true; break end
            end
            t.ok(struck, "the arms slammed")
            local a = b.arms[1]
            t.ok(math.abs(a.x1 - 700) < 30 and math.abs(a.y1 - 520) < 30, "where the light rested")
            t.eq(Dread.onBite(b, b.parts.arm1), Dread.T.parry.mul, "a parry")
            run(b, ctx, 1.0)
        end
        t.ok(b.parts.arm1.dead, "three parries: severed")
        t.ok(not b.parts.arm2.dead, "the other still there")
    end,

    ["the Beak: its pull, and a dash bite as it closes stuns it"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W, 640, 400)
        toAct(b, ctx, 2)
        force(b, "beak")
        local m
        for _ = 1, math.floor(4 / DT) do
            Boss.update(b, DT, ctx)
            m = b.move
            if m and m.kind == "beak" and m.stage == "tell" and m.t >= m.tell - 0.2 then break end
        end
        t.ok(b.pull, "it draws you in")
        t.eq(Dread.onBite(b, b.parts.beak), Dread.T.parry.mul, "a parry")
        t.ok(Kit.stunned(b) and b.open > 0, "stunned, open")
    end,

    ["a severed gripping arm lets its side of the water go"] = function(t)
        local W = world()
        local b = arrived(W)
        local ctx = ctxFor(W)
        toAct(b, ctx, 2)
        t.ok(b.arena.left > 0, "the left wall in")
        b.parts.arm1.hp, b.parts.arm1.dead = 0, true
        run(b, ctx, 0.1)
        t.eq(b.arena.left, 0, "the left side open")
        t.ok(b.arena.right < W.w, "the right still held")
    end,

    ["every move in every act runs and ends"] = function(t)
        for act = 1, 3 do
            local W = world()
            local b = arrived(W)
            local ctx = ctxFor(W, 600, 500)
            toAct(b, ctx, act)
            t.eq(b.act, act)
            for _, str in ipairs(Dread.T.strings[act]) do
                for _, kind in ipairs(str) do
                    force(b, kind)
                    local done = false
                    for _ = 1, math.floor(12 / DT) do
                        Boss.update(b, DT, ctx)
                        if b.lastMove == kind and not b.move then done = true; break end
                    end
                    t.ok(done, "act " .. act .. ": " .. kind .. " ends")
                    b.parts.eye.hp = b.parts.eye.max * ({ 1, 0.6, 0.3 })[act]
                end
            end
        end
    end,

    -- The lab's boss step (2026-12-02) crashed here: the finale beat it in its
    -- own update, and the venom on its parts then hit a boss that was gone.
    ["in a run: the finale with venom on its parts"] = function(t)
        local g = H.startAtWave(12, 3, "glass_medusa")
        H.switched({ DREAD = true }, function()
            g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
            g:update(DT, {}); g.waveTimer = 0; g:update(DT, {})
        end)
        local b = g.boss
        b.entering = 0
        b.act, b.phase = 3, 3                              -- (Last Light)
        for _, part in ipairs(b.list) do part.venom, part.venomStacks, part.venomDps = 5, 3, 1 end
        b.parts.eye.hp = b.parts.eye.max * 0.09
        H.run(g, 0.3, {})
        t.ok(b.embrace, "the Embrace")
        for _ = 1, Kit.T.channel.bites do Dread.onBite(b, b.parts.eye) end
        H.run(g, 1.0, {})
        t.ok(not g.boss, "beaten, no crash")
    end,

    -- The game's side (game.lua: the arena's walls, ctx.finish).
    ["in a run: the walls keep the creature in; the whole fight runs to its finale"] = function(t)
        local g = H.startAtWave(12, 3, "spitfin")
        H.switched({ DREAD = true }, function()
            g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
            g:update(DT, {}); g.waveTimer = 0; g:update(DT, {})
        end)
        local b = g.boss
        t.eq(b.rig, Dread, "the rework")
        local p = g.player
        local acts = {}
        for i = 1, math.floor(150 / DT) do
            if not g.boss then break end
            p.invulnerable = 1
            if g.mode == "rescue" then g.mode = "playing" end
            if i % 240 == 0 and not b.trans and not b.embrace and b.entering <= 0 then
                b.parts.eye.hp = b.parts.eye.hp - b.parts.eye.max * 0.08         -- hurry it along
            end
            acts[b.act] = true
            if b.arena then
                t.ok(p.x >= b.arena.left, "inside the left wall")
                t.ok(p.x + p.w <= b.arena.right, "inside the right wall")
            end
            if b.embrace then
                for _ = 1, Kit.T.channel.bites do Dread.onBite(b, b.parts.eye) end
            end
            g:update(DT, { moveX = math.sin(i * 0.013), moveY = 0.2, dash = (i % 97 == 0) })
        end
        t.ok(acts[1] and acts[2] and acts[3], "every act")
        t.ok(not g.boss, "beaten: the finale")
    end,
}
