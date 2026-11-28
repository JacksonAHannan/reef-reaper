local Controls = require("controls")

local function len(x, y) return math.sqrt(x * x + y * y) end

return {
    ["small stick drift is ignored"] = function(t)
        local x, y = Controls.stick(0.2, -0.1)
        t.eq(x, 0); t.eq(y, 0)
    end,

    ["stick output ramps from zero to full"] = function(t)
        local dz = Controls.DEADZONE
        local x1 = Controls.stick(dz + 0.01, 0)
        t.ok(x1 > 0 and x1 < 0.05, "just past the deadzone is slow: " .. x1)
        local x2 = Controls.stick(1, 0)
        t.near(x2, 1, 1e-9, "full tilt is full speed")
        local hx, hy = Controls.stick(0.9, 0.9)          -- corner of a square gate
        t.near(len(hx, hy), 1, 1e-9, "never faster than full speed")
        t.ok(hx > 0 and hy > 0, "keeps the direction")
    end,

    ["face buttons dash and bomb during play"] = function(t)
        local key, dash, bomb = Controls.button("a", "playing")
        t.eq(key, nil); t.eq(dash, true); t.eq(bomb, false)
        key, dash, bomb = Controls.button("b", "rescue")
        t.eq(key, nil); t.eq(dash, false); t.eq(bomb, true)
        _, dash = Controls.button("rightshoulder", "playing"); t.eq(dash, true)
        _, _, bomb = Controls.button("leftshoulder", "playing"); t.eq(bomb, true)
    end,

    ["start starts, pauses and resumes"] = function(t)
        t.eq((Controls.button("start", "title")), "return")
        t.eq((Controls.button("a", "title")), "return")
        t.eq((Controls.button("start", "playing")), "p")
        t.eq((Controls.button("start", "paused")), "p")
        t.eq((Controls.button("back", "playing")), "p")
    end,

    ["only start restarts after game over"] = function(t)
        t.eq((Controls.button("start", "gameover")), "return")
        for _, b in ipairs({ "a", "b", "back", "leftshoulder", "rightshoulder" }) do
            t.eq((Controls.button(b, "gameover")), nil, b .. " must not restart")
        end
    end,

    ["playstation pads get playstation prompts"] = function(t)
        t.eq(Controls.family("PS4 Controller"), "playstation")
        t.eq(Controls.family("DualSense Wireless Controller"), "playstation")
        t.eq(Controls.family("Xbox Series X Controller"), "xbox")
        t.eq(Controls.family(nil), "xbox")
        for _, fam in ipairs({ "keyboard", "xbox", "playstation" }) do
            local p = Controls.PROMPTS[fam]
            for _, k in ipairs({ "move", "dash", "bomb", "bombShort", "pause", "start", "restart" }) do
                t.ok(type(p[k]) == "string", fam .. "." .. k)
            end
        end
    end,
}
