-- The Whale Fall's carcass (art/src/whale_fall.lua) loads under the names its
-- draw code asks for and is drawn whole above the control bar (the owner,
-- 2026-12-08: "The whalefall asset is not loading properly").
local Game = require("game")
local Sprites = require("sprites")

local function repoRoot()
    local src = love.filesystem.getSource():gsub("[/\\]+$", "")
    return src:match("^(.*)[/\\][^/\\]+$") or "."
end

local function entry()
    return assert(loadfile(repoRoot() .. "/assets/sprites/manifest.lua"))().whale_fall
end

-- The sheet as Sprites.load makes it, without its picture; each draw kept.
local function sheet(m, drawn)
    local anims = {}
    for name, a in pairs(m.anims) do
        local quads, durations, total = {}, {}, 0
        for i = 1, a.frames do
            quads[i], durations[i] = i, a.durations[i] / 1000
            total = total + durations[i]
        end
        anims[name] = { quads = quads, durations = durations, total = total, loop = a.loop and true or false }
    end
    local set = setmetatable({ entities = { whale_fall = { anims = anims, w = m.frameW, h = m.frameH,
        ax = m.pivot[1] + 0.5, ay = m.pivot[2] + 0.5 } } }, Sprites)
    function set:draw(name, anim, frame, x, y)
        local e = assert(self.entities[name], "no sprite " .. name)
        assert(e.anims[anim], "no animation " .. anim)
        assert(e.anims[anim].quads[frame], "no frame " .. tostring(frame) .. " of " .. anim)
        local top = math.floor(y - e.ay * Sprites.SCALE + 0.5)
        drawn[#drawn + 1] = { anim = anim, x = x, top = top, bottom = top + e.h * Sprites.SCALE }
    end
    return set
end

return {
    ["the whale carcass's sheet is there and holds every frame its manifest names"] = function(t)
        local m = entry()
        t.ok(m, "whale_fall in the manifest")
        local f = assert(io.open(repoRoot() .. "/assets/sprites/" .. m.image, "rb"))
        local bytes = f:read("*a")
        f:close()
        local w, h = love.image.newImageData(love.filesystem.newFileData(bytes, m.image)):getDimensions()
        for _, name in ipairs({ "idle", "idle_glow", "bitten", "bitten_glow" }) do
            local a = m.anims[name]
            t.ok(a, "animation " .. name)
            t.ok(a.frames * m.frameW <= w and (a.row + 1) * m.frameH <= h, name .. " lies on the sheet")
        end
    end,

    ["the carcass is drawn, idle and bitten, whole above the control bar at every depth and HUD size"] = function(t)
        local f = assert(io.open(repoRoot() .. "/main.lua", "r"))
        local src = f:read("*a")
        f:close()
        local callbacks = { load = love.load, update = love.update, draw = love.draw }
        assert(loadstring(src, "=main.lua"))()
        for k, v in pairs(callbacks) do love[k] = v end
        local app = require("app")
        local fx, drawn = app.fx, {}
        local saved = { sprites = app.sprites, graphics = love.graphics, hud = app.settings.hudScale,
            view = fx.viewScale, bite = fx.carcassBite }
        app.sprites = sheet(entry(), drawn)
        love.graphics = { setBlendMode = function() end }
        local ok, err = pcall(function()
            for _, scale in ipairs(require("waves").WORLD_SCALE) do
                for _, hud in ipairs(require("settings").HUD_SCALES) do
                    local W = Game.makeWorld(scale)
                    local state = { world = W, carcass = { x = W.w / 2, y = W.bottom - 34 * scale, flip = false } }
                    app.settings.hudScale, fx.viewScale = hud, scale
                    local bar = W.bottom - app.FOOT_H * hud * scale
                    for _, case in ipairs({ { "idle" }, { "bitten", 10 } }) do
                        for i = #drawn, 1, -1 do drawn[i] = nil end
                        fx.carcassBite = case[2]
                        fx.drawCarcass(state, 10.1)
                        t.eq(#drawn, 2, "the body and its light")
                        t.eq(drawn[1].anim, case[1])
                        t.eq(drawn[2].anim, case[1] .. "_glow")
                        for _, d in ipairs(drawn) do
                            local where = d.anim .. " at depth scale " .. scale .. ", HUD " .. hud
                            t.near(d.bottom, bar, 0.5, where .. ": its foot on the bar")
                            t.ok(d.top > W.top, where .. ": in the water")
                        end
                    end
                end
            end
        end)
        app.sprites, love.graphics, app.settings.hudScale = saved.sprites, saved.graphics, saved.hud
        fx.viewScale, fx.carcassBite = saved.view, saved.bite
        assert(ok, err)
    end,

    ["the carcass's light is drawn again over both darks, where its body is"] = function(t)
        local app = require("app")                  -- (main.lua loaded by the test above, or here)
        local fx = app.fx
        if not fx.drawCarcassGlow then
            local callbacks = { load = love.load, update = love.update, draw = love.draw }
            assert(loadfile(repoRoot() .. "/main.lua"))()
            for k, v in pairs(callbacks) do love[k] = v end
        end
        local drawn = {}
        local saved = { sprites = app.sprites, graphics = love.graphics, view = fx.viewScale, bite = fx.carcassBite }
        app.sprites = sheet(entry(), drawn)
        function app.sprites:drawHalo(name, anim, frame, x, y)
            drawn[#drawn + 1] = { anim = anim, halo = true, x = x, top = math.floor(y - self.entities[name].ay * Sprites.SCALE + 0.5) }
        end
        love.graphics = { setBlendMode = function() end }
        local ok, err = pcall(function()
            local W = Game.makeWorld(1)
            local state = { world = W, carcass = { x = W.w / 2, y = W.bottom - 34, flip = true } }
            fx.viewScale = 1
            for _, case in ipairs({ { "idle" }, { "bitten", 10 } }) do
                for i = #drawn, 1, -1 do drawn[i] = nil end
                fx.carcassBite = case[2]
                fx.drawCarcass(state, 10.1)
                fx.drawCarcassGlow(state, 10.1, "halo")
                fx.drawCarcassGlow(state, 10.1, "glow")
                t.eq(#drawn, 4, "body, light, then halo and light over the dark")
                for i = 3, 4 do
                    t.eq(drawn[i].anim, case[1] .. "_glow")
                    t.eq(drawn[i].x, drawn[1].x)
                    t.eq(drawn[i].top, drawn[1].top)
                end
                t.ok(drawn[3].halo and not drawn[4].halo, "the halo under the light")
            end
            for i = #drawn, 1, -1 do drawn[i] = nil end
            fx.drawCarcassGlow({ world = W }, 10.1, "glow")
            t.eq(#drawn, 0, "no carcass, no light")
        end)
        app.sprites, love.graphics = saved.sprites, saved.graphics
        fx.viewScale, fx.carcassBite = saved.view, saved.bite
        assert(ok, err)

        -- Both darks ask for it: the depths' and the Deep Dark tide's.
        local f = assert(io.open(repoRoot() .. "/fx_world.lua", "r"))
        local src = f:read("*a"):gsub("\r\n", "\n")
        f:close()
        local depth = src:match("\nfunction fx%.drawDepthLight%(state%)\n(.-)\nend\n")
        local deep = src:match("\nfunction fx%.drawDark%(state%)\n(.-)\nend\n")
        t.ok(depth and depth:find("multiply.-drawCarcassGlow%(state, t, \"glow\"%)"), "after the depths' dark")
        t.ok(deep and deep:find("rectangle.-drawCarcassGlow%(state, t, \"halo\"%).-drawCarcassGlow%(state, t, \"glow\"%)"),
            "after the Deep Dark")
    end,

    ["every stop between depths has its picture, the whale fall's too"] = function(t)
        local m = assert(loadfile(repoRoot() .. "/assets/sprites/manifest.lua"))().descent_events
        t.ok(m, "descent_events in the manifest")
        local named = {}
        for i, n in ipairs(m.anims.scene.names) do named[n] = i <= m.anims.scene.frames end
        for _, id in ipairs(require("descent").ORDER) do t.ok(named[id], id .. " has a picture") end
    end,
}
