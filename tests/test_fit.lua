-- How the 1280 x 720 view fits a window, fullscreen or not (util.lua
-- Util.fit, used by fx.letterbox): one scale, the view centred, bars at the
-- sides or the top and bottom, never a stretch (the Steam Deck's 16:10, an
-- ultrawide).

local Util = require("util")
local S = love.filesystem.load("source.lua")()

local function check(t, w, h, scale, offX, offY)
    local s, x, y = Util.fit(w, h, 1280, 720)
    t.near(s, scale, 1e-9, w .. "x" .. h .. " scale")
    t.eq(x, offX, w .. "x" .. h .. " x offset")
    t.eq(y, offY, w .. "x" .. h .. " y offset")
    -- the picture lies inside the window, centred to the pixel
    t.ok(x >= 0 and y >= 0, "no negative offset")
    t.ok(x + 1280 * s <= w + 1e-6 and y + 720 * s <= h + 1e-6, "nothing past the window")
    t.ok(x == 0 or y == 0, "a window has bars on one axis only (or none)")
end

return {
    ["a 16:9 window is filled with no bars"] = function(t)
        check(t, 1280, 720, 1, 0, 0)
        check(t, 1920, 1080, 1.5, 0, 0)
        check(t, 854, 480, 2 / 3, 0, 0)
    end,

    ["16:10 (the Steam Deck, 1280x800) gets bars above and below, the pixels square"] = function(t)
        check(t, 1280, 800, 1, 0, 40)
        check(t, 1920, 1200, 1.5, 0, 60)
    end,

    ["21:9 and wider get bars at the sides (3440x1440, 5120x1440)"] = function(t)
        check(t, 3440, 1440, 2, 440, 0)
        check(t, 5120, 1440, 2, 1280, 0)
    end,

    ["4:3 and a tall window get bars above and below"] = function(t)
        check(t, 1024, 768, 0.8, 0, 96)
        check(t, 720, 1280, 0.5625, 0, 437)
    end,

    ["fx.letterbox fits the view with Util.fit, in fullscreen too (no setting stretches it)"] = function(t)
        local src = S.read("fx_world.lua")
        local body = src:match("function fx%.letterbox%(w, h%)(.-)\nend")
        t.ok(body, "fx.letterbox is in fx_world.lua")
        t.ok(body:find("Util%.fit", 1), "fx.letterbox fits with Util.fit")
        t.ok(not body:find("fullscreen", 1, true), "nothing in fx.letterbox reads the fullscreen setting")
    end,
}
