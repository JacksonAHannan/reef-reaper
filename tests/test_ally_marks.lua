-- Yours at a glance (W56; clarity.lua Clarity.allies, fx_arsenal.lua
-- fx.drawAllyLight): every kind of friendly unit is found and marked in the
-- creature's mint, nothing of the enemy's is, and the enemies' colours stay
-- away from mint (their music-driven light, the elite rings, the mending).

local Clarity = require("clarity")
local S = love.filesystem.load("source.lua")()

local MINT = { 0.502, 0.878, 0.635 }

-- One of every friendly unit, and the enemy's things beside them.
local function stocked()
    local function at(x) return { x = x, y = 100, heading = 0 } end
    local p = { x = 600, y = 600, w = 15, h = 24 }
    return {
        player = p, world = { scale = 1 },
        familiars = { remora = { x = 1, y = 1, aim = 0 }, pilot = at(2), bait = { fish = { at(3), at(4) } } },
        arsenal = { anemones = { { x = 5, y = 5, life = 3 } }, hatch = { at(6) }, lice = { at(7) },
            orbit = { { kind = "jelly", x = 8, y = 8 }, { kind = "shard", x = 9, y = 9 }, { kind = "bubble", x = 10, y = 10 } } },
        keystone = { thralls = { { x = 11, y = 11, life = 3, type = "grunt", form = 1 } } },
        cardfx = { twin = at(12), ghost = { x = 13, y = 13, t = 1 } },
        cardfx2 = {
            gills = { firefly = at(14), ring = 70, polyps = { list = { at(15) } }, eggs = { at(16) }, urchin = { at(17) },
                puffer = at(18), cucumber = at(19), hare = at(20), lampreys = { at(21) }, cookie = at(22),
                pearls = { at(23) }, turtle = at(24), mist = 60, halo = 50 },
            pods = { { x = 25, y = 25, t = 1 } }, fruits = { { x = 26, y = 26, t = 1 } }, lures = { at(27) },
        },
        -- The enemy's: a fish, a boss, its shots.
        aliens = { { type = "grunt", x = 500, y = 500, cx = 507, cy = 507, w = 15, h = 15 } },
        boss = { kind = "jelly", cx = 640, cy = 200 },
        bullets = { { owner = "alien", x = 300, y = 300, w = 9, h = 9 } },
    }
end

local function hex(s) return { tonumber(s:sub(2, 3), 16) / 255, tonumber(s:sub(4, 5), 16) / 255, tonumber(s:sub(6, 7), 16) / 255 } end

-- Machado et al. (2009) at full severity, in linear RGB: how the colour-blind
-- palette is checked (as families.lua's was, with the dataviz validator).
local CVD = {
    deutan = { { 0.367322, 0.860646, -0.227968 }, { 0.280085, 0.672501, 0.047413 }, { -0.011820, 0.042940, 0.968881 } },
    protan = { { 0.152286, 1.052583, -0.204868 }, { 0.114503, 0.786281, 0.099216 }, { -0.003882, -0.048116, 1.051998 } },
}
local function lin(c) return (c <= 0.04045) and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4 end
local function unlin(c)
    c = math.max(0, math.min(1, c))
    return (c <= 0.0031308) and 12.92 * c or 1.055 * c ^ (1 / 2.4) - 0.055
end
local function sim(c, m)
    local l = { lin(c[1]), lin(c[2]), lin(c[3]) }
    local out = {}
    for i = 1, 3 do out[i] = unlin(m[i][1] * l[1] + m[i][2] * l[2] + m[i][3] * l[3]) end
    return out
end

return {
    ["every kind of ally is found, with art or a shape to mark, and nothing else"] = function(t)
        local list = Clarity.allies(stocked())
        local known, seen = {}, {}
        for _, k in ipairs(Clarity.ALLY_KINDS) do known[k] = true end
        for _, e in ipairs(list) do
            t.ok(known[e.kind], tostring(e.kind) .. " is a known kind")
            seen[e.kind] = (seen[e.kind] or 0) + 1
            t.ok(e.art or e.r or e.thrall or e.creature, e.kind .. " has art or a shape")
            t.ok(e.x < 100 or e.kind == "comb_ring", e.kind .. ": an ally's place, not the enemy's")
        end
        for _, k in ipairs(Clarity.ALLY_KINDS) do t.ok(seen[k], k .. " is marked") end
        t.eq(seen.bait, 2, "each bait fish")
        t.eq(seen.halo_jelly, 1, "the jellies, not the shards or bubbles (weapons, not allies)")
        t.eq(#list, #Clarity.ALLY_KINDS + 1)
    end,

    ["no enemy is ever an ally: a state with only the enemy's things has none"] = function(t)
        local s = stocked()
        local enemyOnly = { player = s.player, world = s.world, aliens = s.aliens, boss = s.boss, bullets = s.bullets }
        t.eq(#Clarity.allies(enemyOnly), 0)
        -- a risen fish is an enemy's art drawn as yours: marked as yours
        local list = Clarity.allies({ keystone = s.keystone })
        t.eq(#list, 1); t.eq(list[1].kind, "thrall")
    end,

    ["the allies' art is in the manifest"] = function(t)
        local m = assert(loadstring(S.read("assets/sprites/manifest.lua")))()
        for _, e in ipairs(Clarity.allies(stocked())) do
            if e.art then t.ok(m[e.art] and m[e.art].anims.idle, e.art .. " has idle") end
        end
    end,

    ["the pass marks every ally from the list, over the dark, in the marker's line"] = function(t)
        local src = S.read("fx_arsenal.lua")
        local pass = src:match("function fx%.drawAllyLight%(state%)(.-)\nend")
        t.ok(pass, "the pass is in fx_arsenal.lua")
        t.ok(pass:find("Clarity.allies(state, list)", 1, true), "from Clarity.allies")
        -- the lines after the dark water's block closes: drawn in lit water as in the dark
        local block = pass:find("if dim then", 1, true)
        local closes = pass:find("\n    end", block, true)
        local lines = pass:find("allyLines(state, list, false, t, dim)", 1, true)
        t.ok(block and closes and lines and lines > closes, "lined in lit water as in the dark")
        t.ok(pass:find("allyLines(state, list, true, t, dim)", lines, true), "and the faded layer too")
        t.ok(src:find("fx.ALLY_LINE_SHADER = [[", 1, true), "an outline outside the silhouette")
        t.ok(src:find("local A, C = Clarity.ALLY_A, Clarity.ALLY", 1, true), "in mint")
        local app = S.read("app.lua"):match("app%.MINT%s*=%s*(%b{})")
        local i = 0
        for v in app:gmatch("[%d.]+") do
            i = i + 1
            t.near(Clarity.ALLY[i], tonumber(v), 1e-9, "the ally's colour is the creature's (app.MINT)")
        end
        t.eq(i, 3)
    end,

    ["the enemies' light never takes the hues near mint, in either palette"] = function(t)
        local minN, minCvd = math.huge, math.huge
        for k = 0, 999 do
            local h = k / 1000
            for _, cb in ipairs({ false, true }) do
                local u = Clarity.hostileHue(h, cb)
                local band = cb and Clarity.SKIP_CVD or Clarity.SKIP
                t.ok((u - band[2]) % 1 <= 1 - (band[2] - band[1]) + 1e-9, "outside the band")
                local c = { Clarity.rainbow(u) }
                -- the halo's wash toward white (fx.lightTint), from none to its most
                for _, w in ipairs({ 1, 0.8, 0.5, 0.2 }) do
                    local wc = { 1 + (c[1] - 1) * w, 1 + (c[2] - 1) * w, 1 + (c[3] - 1) * w }
                    local d = Clarity.deltaE(wc, MINT)
                    minN = math.min(minN, d)
                    if cb then
                        for _, m in pairs(CVD) do minCvd = math.min(minCvd, Clarity.deltaE(sim(wc, m), sim(MINT, m))) end
                    end
                end
            end
        end
        t.ok(minN >= Clarity.HOSTILE_MIN_DE, string.format("full colour vision: %.1f apart at the least", minN))
        t.ok(minCvd >= 10, string.format("deuteranopia and protanopia, colour-blind palette: %.1f apart at the least", minCvd))
        -- and the wheel as it was came within 9
        local was = math.huge
        for k = 0, 99 do was = math.min(was, Clarity.deltaE({ Clarity.rainbow(k / 100) }, MINT)) end
        t.ok(was < 9, "the whole wheel passed through mint")
    end,

    ["the enemies' drawn cues keep their distance from mint"] = function(t)
        local src = S.read("fx_enemies.lua")
        local ring = src:match("fx%.ELITE_RING = (%b{})")
        t.ok(ring and ring:find("parasitic = fx.SICK", 1, true), "the elite rings")
        local cues = {}
        for h in ring:gmatch('hex%("(#%x+)"%)') do cues[#cues + 1] = h end
        for _, name in ipairs({ "SICK", "CRUST", "EMBER", "MEND", "MEND_CVD" }) do
            local h = src:match("fx%." .. name .. ' = hex%("(#%x+)"%)')
            t.ok(h, "fx." .. name)
            cues[#cues + 1] = h
        end
        cues[#cues + 1] = S.read("fx_shots.lua"):match('fx%.SHOT_GLOW = hex%("(#%x+)"%)')
        t.ok(#cues >= 9, "the rings, the named cues and the enemies' shots")
        for _, h in ipairs(cues) do
            t.ok(Clarity.deltaE(hex(h), MINT) >= Clarity.HOSTILE_MIN_DE, h .. " is not mint")
        end
        -- the mending's art is rose (art job 43: no mint step in its rows),
        -- recoloured for the colour-blind palette, and its drawn line too
        local rows = 0
        for row in S.read("art/src/mend_motes.lua"):gmatch('"([.%w]+)",%s') do
            if #row == 15 then                          -- (a 15x15 frame's row, not an anim's name)
                rows = rows + 1
                t.ok(not row:find("[abcde]"), "mend_motes has no mint: " .. row)
            end
        end
        t.ok(rows > 0, "mend_motes' rows read")
        t.ok(src:find("app.settings.colourblind and fx.recolor()", 1, true), "recoloured only when colour-blind")
        t.ok(src:find("app.sprites.tint = fx.mendColour()", 1, true))
        t.ok(not src:find("MINT[1], MINT[2], MINT[3], 0.85)\n                fx.tellLine(a.cx, a.cy, pt.cx", 1, true))
    end,

    ["every enemy light goes round the hostile wheel"] = function(t)
        for _, file in ipairs({ "fx_enemies.lua", "fx_bosses.lua", "fx_world.lua" }) do
            local src = S.read(file)
            local n = 0
            for _ in src:gmatch("fx%.rainbow%(") do n = n + 1 end
            t.eq(n, (file == "fx_enemies.lua") and 1 or 0, file .. ": fx.rainbow only inside fx.hostileRainbow")
        end
    end,
}
