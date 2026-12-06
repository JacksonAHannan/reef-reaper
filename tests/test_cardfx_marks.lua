-- The card marks drawn by hand (art/QUEUE.md job 7, art/src/cardfx_marks.lua):
-- the Shadow Twin's ink, Husk Pod's cracks and Pounding Heart's beat replace
-- the code-drawn stand-ins. Drawing runs only in the game, so these read the
-- sprite manifest and the drawing code's source, and drive the game logic that
-- the marks hang on (the twin's burst event, the husk's wait).
local S = love.filesystem.load("source.lua")()
local CardFx = require("cardfx")
local Pool = require("pool")
local Game = require("game")
local Traits = require("traits")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function manifest()
    return assert(loadstring(S.read("assets/sprites/manifest.lua")))()
end

local function with(id, tier)
    local g = H.started(1)
    H.calm(g)
    g.aliens, g.bullets, g.budgetLeft = {}, {}, 99
    g.fireCooldown = math.huge
    Pool.take(g, id)
    for _ = 2, tier or 1 do Pool.upgrade(g, id) end
    Game.applyUpgrades(g)
    return g
end

local function wait(g, seconds) for _ = 1, math.ceil(seconds / DT) do CardFx.hideTick(g, DT) end end

-- The text of a drawing function (or any block) from its opening line to the
-- next line that closes at the same indent.
local function block(src, opening)
    local from = src:find(opening, 1, true)
    assert(from, "not found: " .. opening)
    return src:sub(from, from + 1600)
end

return {
    ["the cardfx_marks sheet has the four marks, each with its glow, 32 px, pivot at the middle"] = function(t)
        local e = manifest().cardfx_marks
        t.ok(e, "cardfx_marks is in the manifest")
        t.eq(e.frameW, 32)
        t.eq(e.frameH, 32)
        t.eq(e.pivot[1], 16)
        t.eq(e.pivot[2], 16)
        local frames = { twin_wisps = 3, twin_burst = 3, husk_crack = 3, beat = 4 }
        for anim, n in pairs(frames) do
            local a, g = e.anims[anim], e.anims[anim .. "_glow"]
            t.ok(a and g, anim .. " has a body and a glow")
            t.eq(a.frames, n, anim .. " frames")
            t.eq(g.frames, n, anim .. "_glow frames")
            t.eq(table.concat(g.durations, ","), table.concat(a.durations, ","), anim .. "_glow durations")
        end
        t.ok(e.anims.twin_wisps.loop, "the wisps loop")
        t.ok(not e.anims.twin_burst.loop and not e.anims.beat.loop, "the burst and the beat play once")
    end,

    ["the Shadow Twin's burst at III sends its ink event marked as the twin's, and only it"] = function(t)
        local g = with("shadow_twin", 3)
        CardFx.gillsTick(g, DT)
        local w = g.cardfx.twin
        g.bullets = { { x = w.x - 3, y = w.y - 3, w = 6, h = 6, owner = "alien", vx = 0, vy = 0, kind = "pellet" } }
        g.events = {}
        CardFx.gillsTick(g, DT)
        local e = H.hasEvent(g, "ink")
        t.ok(e, "the burst emits ink")
        t.ok(e and e.twin, "marked as the twin's, so fx_events lays its burst mark")
        t.eq(e and e.radius, CardFx.G.twin.burstR)
        -- Ink Sac III's ink is not the twin's.
        local g2 = with("evasive", 3)
        g2.events = {}
        Traits.onCrack(g2)
        local e2 = H.hasEvent(g2, "ink")
        t.ok(e2 and not e2.twin, "another card's ink has no twin mark")
    end,

    ["a husk knows the wait it is in: 1 s, then III's 2 s"] = function(t)
        local g = with("husk_pod", 3)
        g.shields = math.max(0, (g.shields or 1) - 1)
        Traits.onCrack(g)
        local h = g.cardfx.husks[1]
        t.ok(h, "a crack leaves a husk")
        t.eq(h.wait, CardFx.H.husk.delay)
        wait(g, CardFx.H.husk.delay + 0.05)
        t.eq(h.wait, CardFx.H.husk.again, "the second wait")
        t.near(h.t, CardFx.H.husk.again - 0.05, 0.05)
        local g1 = with("husk_pod", 1)
        g1.shields = math.max(0, (g1.shields or 1) - 1)
        Traits.onCrack(g1)
        t.eq(g1.cardfx.husks[1].wait, CardFx.H.husk.delay)
    end,

    ["the twin and the husks draw their marks (fx_arsenal.lua), under and over the tinted copies"] = function(t)
        local src = S.read("fx_arsenal.lua")
        local mark = block(src, "local function drawMark(")
        t.ok(mark:find('"cardfx_marks"', 1, true), "drawMark lays the cardfx_marks sheet")
        t.ok(mark:find('anim .. "_glow"', 1, true), "and its glow, added")
        t.ok(mark:find("sp:has(", 1, true), "and does nothing when the art is missing")
        local twin = block(src, "if cf and cf.twin and not cf.twin.gone")
        local wisps = twin:find('drawMark("twin_wisps"', 1, true)
        local tinted = twin:find("app.sprites.tint = fx.INK", 1, true)
        t.ok(wisps and tinted and wisps < tinted, "the wisps are drawn before the ink-tinted copy")
        local husks = block(src, "-- Each husk cracks open as its wait runs out")
        t.ok(husks:find('drawMark("husk_crack"', 1, true), "each husk gets its crack")
        t.ok(husks:find("h.wait", 1, true), "its frame by how much of its wait has passed")
        t.ok(husks:find("math.min(3", 1, true) and husks:find("math.max(1", 1, true), "clamped to frames 1-3")
        local pale = src:find("app.sprites:draw(art, \"idle\", 1, h.x, h.y, false, 0.45, 0)", 1, true)
        local crack = src:find('drawMark("husk_crack"', 1, true)
        t.ok(pale and crack and pale < crack, "the cracks come after the pale copies")
    end,

    ["the twin's burst and the heart's beat lay their marks (fx_events.lua) in place of the old stand-ins"] = function(t)
        local src = S.read("fx_events.lua")
        local ink = block(src, 'elseif kind == "ink" then')
        t.ok(ink:find('if e.twin then Effects.addSprite("cardfx_marks", "twin_burst"', 1, true), "the burst, for the twin's ink only")
        t.ok(ink:find("glow = 0.9", 1, true), "lit")
        local beat = block(src, 'elseif kind == "beat" then')
        local upto = beat:find('elseif kind == "refund"', 1, true)
        beat = beat:sub(1, upto - 1)
        t.ok(beat:find('Effects.addSprite("cardfx_marks", "beat"', 1, true), "the beat mark")
        t.ok(beat:find("k = 2", 1, true), "at twice the art's size, so its rings clear the body")
        t.ok(not beat:find("addRing", 1, true), "no code-drawn ring any more")
        t.ok(beat:find('Sound.play("bombready"', 1, true), "the sound stays")
    end,
}
