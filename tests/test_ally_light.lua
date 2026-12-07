-- The creature's allies lit for the dark (art job 35; fx.drawAllyLight in
-- fx_arsenal.lua): drawing runs only in the game, so these read its source and
-- the sprite manifest: the pass comes after the depth light and the Deep Dark,
-- every ally sheet it lights has its glow, and the risen's halo is wired.

local S = love.filesystem.load("source.lua")()

local function manifest()
    return assert(loadstring(S.read("assets/sprites/manifest.lua")))()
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
        t.ok(pass and pass:find('sp:has(e.art, "idle_glow")', 1, true), "the pass adds each ally's glow")
        local src = S.read("clarity.lua"):match("function Clarity%.allies%(state, out%)(.-)\nend")
        t.ok(src, "the allies are listed in clarity.lua")
        local seen = 0
        for name in src:gmatch('art = "([%w_]+)"') do
            seen = seen + 1
            local e = m[name]
            t.ok(e, name .. " is in the manifest")
            t.ok(e.anims.idle and e.anims.idle_glow, name .. " has idle and idle_glow")
            t.eq(e.anims.idle.frames, e.anims.idle_glow.frames, name .. ": the glow has the body's frames")
        end
        t.eq(seen, 7, "the remora, pilot fish, bait fish, anemone, halo jelly, hatchling and louse")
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
