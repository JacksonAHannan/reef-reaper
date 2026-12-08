-- The creature's allies lit for the dark (art job 35; fx.drawAllyLight in
-- fx_arsenal.lua): drawing runs only in the game, so these read its source and
-- the sprite manifest: the pass comes after the depth light and the Deep Dark,
-- every ally sheet it lights has its glow, and the risen's halo is wired.

local S = love.filesystem.load("source.lua")()

local function manifest()
    return assert(loadstring(S.read("assets/sprites/manifest.lua")))()
end

-- The game's fx with the sheets as Sprites.load makes them, without their
-- pictures (as tests/test_form_poses.lua does), each drawScaled recorded as
-- { name, anim, frame, x, y }; love.graphics stubbed, the clock held at now.
local function drawn(state, now, draw)
    local Sprites = require("sprites")
    local set = setmetatable({ entities = {} }, Sprites)
    for name, m in pairs(manifest()) do
        local anims = {}
        for animName, a in pairs(m.anims or {}) do
            local quads, durations, total = {}, {}, 0
            for i = 1, a.frames do quads[i] = i end
            for i, ms in ipairs(a.durations or {}) do
                durations[i] = ms / 1000
                total = total + ms / 1000
            end
            anims[animName] = { quads = quads, durations = durations, total = total, loop = a.loop and true or false }
        end
        set.entities[name] = { anims = anims, faces = m.faces, meta = m }
    end
    local log = {}
    function set:drawScaled(name, anim, f, x, y)
        log[#log + 1] = { name = name, anim = anim, frame = f, x = x, y = y }
    end
    function set:draw() end
    assert(loadstring(S.read("main.lua"), "=main.lua"))()
    local app = require("app")
    local was = { graphics = love.graphics, getTime = love.timer.getTime, sprites = app.sprites,
        shaders = app.ui.shaders, dark = app.fx.dark }
    love.graphics = setmetatable({}, { __index = function() return function() end end })
    love.timer.getTime = function() return now end
    app.sprites, app.ui.shaders, app.fx.dark = set, {}, 1
    local ok, err = pcall(draw, app.fx)
    love.graphics, love.timer.getTime, app.sprites, app.ui.shaders, app.fx.dark =
        was.graphics, was.getTime, was.sprites, was.shaders, was.dark
    assert(ok, err)
    return log
end

return {
    ["the allies' light is drawn after the depth light and the Deep Dark, and only when the creature is shown"] = function(t)
        local world = S.read("fx_world.lua")
        local depth = world:find("fx.drawDepthLight(state)", 1, true)
        local dark = world:find("if fx.dark > 0.01 then fx.drawDark(state) end", 1, true)
        local ally = world:find("if shown then fx.drawAllyLight(state) end", 1, true)
        t.ok(depth and dark and ally, "drawWorld calls the three")
        t.ok(depth < dark and dark < ally, "in that order")
        local marker = world:find('fx.drawCreatureMarker(state, "body")', ally, true)
        t.ok(marker, "and before the creature marker, which stays over the allies")
    end,

    ["every ally the pass lights has an idle and an idle_glow sheet"] = function(t)
        -- (W56: the pass lights what clarity.lua Clarity.allies lists with
        -- its art.)
        local m = manifest()
        local pass = S.read("fx_arsenal.lua"):match("function fx%.drawAllyLight%(state%)(.-)\nend")
        t.ok(pass and pass:find('"idle_glow"', 1, true) and pass:find("sp:has(e.art, glow)", 1, true),
            "the pass adds each ally's glow, the glow of the pose shown")
        local src = S.read("clarity.lua"):match("function Clarity%.allies%(state, out%)(.-)\nend")
        t.ok(src, "the allies are listed in clarity.lua")
        -- (Art job 47: all fourteen companions' sheets, art job 43, are lit,
        -- and their idles animated, about 3 to 4 frames.)
        local seen, lit, companions = 0, 0, 0
        for name in src:gmatch('art = "([%w_]+)"') do
            seen = seen + 1
            local e = m[name]
            t.ok(e, name .. " is in the manifest")
            t.ok(e.anims.idle, name .. " has idle")
            t.ok(e.anims.idle_glow, name .. " has idle_glow")
            if e.anims.idle_glow then lit = lit + 1 end
            if name:match("^ally_") then
                companions = companions + 1
                t.ok(e.anims.idle.frames >= 3 and e.anims.idle.loop, name .. ": idle loops, 3 frames or more")
            end
            -- every glow has its body's frames (idle_glow, puff_glow, squirt_glow)
            for anim, a in pairs(e.anims) do
                local body = anim:match("^(.+)_glow$")
                if body and e.anims[body] then
                    t.eq(e.anims[body].frames, a.frames, name .. ": " .. anim .. " has the body's frames")
                end
            end
        end
        t.ok(m.ally_puffer.anims.puff_glow and m.ally_hare.anims.squirt_glow, "the Puffer's puff and the Sea Hare's squirt are lit too")
        t.eq(companions, 14, "the fourteen companions (art job 43)")
        t.eq(lit, 21, "every ally the pass lights has its glow")
        t.eq(seen, 21, "the seven older allies and the fourteen companions")
    end,

    -- Art job 47's follow-up (the owner, 2026-12-08): two of a kind no longer
    -- swim in lockstep, each on its own beat (Clarity.allyPhase, by its place
    -- in its list), and each one's glow stays on its own body's frame.
    ["two companions of a kind keep their own beat, each glow on its body's frame"] = function(t)
        local p = { x = 300, y = 300, w = 20, h = 20 }
        local state = { player = p, cardfx2 = { gills = {
            polyps = { list = { { x = 100, y = 100 }, { x = 140, y = 100 } } },
            eggs = { { x = 100, y = 160 }, { x = 140, y = 160 } },
            lampreys = { { x = 100, y = 220 }, { x = 140, y = 220 } },
        } } }
        local kinds = { ally_polyp = true, ally_egg = true, ally_lamprey = true }
        local apart = {}
        -- (A spread of moments through the loops, frame edges included.)
        for step = 0, 23 do
            local now = 1000 + step * 0.055
            local log = drawn(state, now, function(fx)
                fx.drawExpansion(state)
                fx.drawAllyLight(state)
            end)
            local body, glow = {}, {}
            for _, d in ipairs(log) do
                if kinds[d.name] then
                    local key = d.name .. "@" .. d.x .. "," .. d.y
                    if d.anim == "idle" then body[key] = d.frame
                    elseif d.anim == "idle_glow" then glow[key] = d.frame end
                end
            end
            local n = 0
            for key, f in pairs(body) do
                n = n + 1
                t.eq(glow[key], f, key .. " at " .. now .. ": the glow on the body's frame")
            end
            t.eq(n, 6, "two polyps, two eggs and two lampreys drawn")
            for name in pairs(kinds) do
                local a, b = body[name .. "@100," .. (name == "ally_polyp" and 100 or name == "ally_egg" and 160 or 220)],
                    body[name .. "@140," .. (name == "ally_polyp" and 100 or name == "ally_egg" and 160 or 220)]
                if a ~= b then apart[name] = true end
            end
        end
        for name in pairs(kinds) do t.ok(apart[name], name .. ": the two are on different frames") end
        -- (Deterministic: the same moment draws the same frames.)
        local once = drawn(state, 1000.3, function(fx) fx.drawExpansion(state) end)
        local again = drawn(state, 1000.3, function(fx) fx.drawExpansion(state) end)
        for i, d in ipairs(once) do t.eq(again[i].frame, d.frame, d.name .. ": the same frame each time") end
    end,

    ["the risen wear risen_glow in three sizes, and the pass redraws them"] = function(t)
        local m = manifest()
        local e = m.risen_glow
        t.ok(e, "risen_glow is in the manifest")
        for _, size in ipairs({ "small", "medium", "large" }) do
            t.ok(e.anims[size] and e.anims[size].loop, size .. " loops")
        end
        local src = S.read("fx_arsenal.lua")
        local thralls = src:match("function fx%.drawThralls%(state%)(.-)\nend")
        t.ok(thralls and thralls:find("risen_glow", 1, true), "drawThralls draws it")
        local pass = src:match("function fx%.drawAllyLight%(state%)(.-)\nend")
        t.ok(pass:find("fx.drawThralls(state)", 1, true), "the pass draws the risen again")
        t.ok(pass:find("if dark then fx.drawSporesLit(state) end", 1, true), "and the spores, in the Deep Dark only")
    end,
}
