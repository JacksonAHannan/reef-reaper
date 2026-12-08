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
}
