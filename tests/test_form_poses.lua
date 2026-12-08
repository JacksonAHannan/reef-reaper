-- A fish's adult and elder forms play its base fish's poses, facing and body
-- (the owner, 2026-12-05: match by base name). The rules are main.lua's, so
-- it is loaded here without a window, over the manifest's own animations.
local Game = require("game")
local Attackers = require("attackers")
local Sprites = require("sprites")

local function repoRoot()
    local src = love.filesystem.getSource():gsub("[/\\]+$", "")
    return src:match("^(.*)[/\\][^/\\]+$") or "."
end

-- The sheets as Sprites.load makes them, without their pictures.
local function sheets()
    local manifest = assert(loadfile(repoRoot() .. "/assets/sprites/manifest.lua"))()
    local set = setmetatable({ entities = {} }, Sprites)
    for name, m in pairs(manifest) do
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
        for animName, a in pairs(anims) do
            if anims[animName .. "_glow"] then a.glow = animName .. "_glow" end
        end
        set.entities[name] = { anims = anims, faces = m.faces, meta = m }
    end
    return set
end

local function game()
    local f = assert(io.open(repoRoot() .. "/main.lua", "r"))
    local src = f:read("*a")
    f:close()
    assert(loadstring(src, "=main.lua"))()
    local app = require("app")
    local set = sheets()
    app.sprites = set
    return app.fx, set
end

-- Every enemy form in the manifest: { name, base, form }.
local function forms(set)
    local out = {}
    for name in pairs(set.entities) do
        for form, suffix in pairs({ [2] = "_adult", [3] = "_elder" }) do
            local base = name:sub(-#suffix) == suffix and name:sub(1, -#suffix - 1)
            if base and Game.ENEMY_TYPES[base] then out[#out + 1] = { name = name, base = base, form = form } end
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

local T = 3.0

local function fish(kind, form, fields)
    local a = { type = kind, form = form, state = "formation", cx = 300, cy = 200, w = 33, h = 33, vx = 40, vy = 90,
        hp = 3, maxHp = 3 }
    for k, v in pairs(fields or {}) do a[k] = v end
    return a
end

-- Each fish's poses: the animation its rule should play, and what sets it.
local POSES = {
    latcher = {
        { "cling", { state = "latched", latchA = 0.7 } },
        { "flung", { state = "flung" } },
    },
    shieldback = {
        { "idle", { face = 1.1 } },                                  -- (turned to its face)
        { "cracked", { face = 2.3, shellOpen = 1 } },
        { "block", { face = -0.6 }, flash = true },
    },
    coiler = { { "rear", { state = "coilrear", rearT = 0.2 } } },
    chainjelly = { { "live", { state = "chaindrift" }, chain = true } },
    eray = { { "charge", { rayT = 0.4 } } },
    wrasse = { { "idle", { state = "mending" } } },                  -- (no pose of its own)
    drone = { { "flight", { state = "diving" } } },
    diver = { { "windup", { state = "windup", windup = 0.1 } }, { "flight", { state = "diving" } } },
    plated = { { "idle_intact", {} }, { "idle_broken", { hp = 0.5 } } },
    sniper = { { "charge", { charge = 0.2 } }, { "recoil", { recoil = 0.1 } } },
    mothership = { { "fly", { state = "feeding" } } },
}

local function pose(fx, kind, form, p)
    local a = fish(kind, form, p[2])
    if p.chain then
        local mate = fish(kind, form, p[2])
        a.drift = { a = a, b = mate, t = Attackers.CHAIN.WARN + 0.01 }
    end
    if p.flash then fx.shellFlash[a] = T - 0.05 end
    local name, anim, frame, _, _, flip, rot = fx.enemyPose(a, T)
    return { name = name, anim = anim, frame = frame, flip = flip, rot = rot }, a
end

return {
    ["every form in the manifest plays its base fish's poses from its own sheet, facing the same way"] = function(t)
        local fx, set = game()
        local list = forms(set)
        t.ok(#list >= 22, "the forms found (" .. #list .. ")")
        for _, f in ipairs(list) do
            local poses = POSES[f.base]
            t.ok(poses, f.base .. " has its poses listed here")
            for _, p in ipairs(poses) do
                local base = pose(fx, f.base, 1, p)
                local got = pose(fx, f.base, f.form, p)
                local what = f.name .. " " .. p[1]
                t.eq(base.name, f.base, what .. ": the base's sheet")
                t.eq(base.anim, p[1], what .. ": the base's pose")
                t.eq(got.name, f.name, what .. ": its own sheet")
                t.eq(got.anim, p[1], what)
                t.ok(set:has(got.name, got.anim), what .. " exists")
                t.near(got.rot or 0, base.rot or 0, 1e-9, what .. ": turned as the base")
                t.eq(got.flip, base.flip, what .. ": mirrored as the base")
            end
        end
    end,

    ["every animation a base fish has resolves for each of its forms"] = function(t)
        local fx, set = game()
        for _, f in ipairs(forms(set)) do
            for anim in pairs(set.entities[f.base].anims) do
                local sheet = fx.sheetFor(f.name, anim)
                t.ok(sheet and set:has(sheet, anim), f.name .. " " .. anim)
            end
        end
    end,

    ["a form lacking a pose plays the base's, still by the base's rule"] = function(t)
        local fx, set = game()
        set.entities.latcher_elder.anims.cling = nil
        set.entities.shieldback_adult.anims.block = nil
        set.entities.coiler_elder.anims.rear = nil
        local got = pose(fx, "latcher", 3, POSES.latcher[1])
        t.eq(got.name, "latcher")
        t.eq(got.anim, "cling")
        t.near(got.rot, 0.7 + math.pi / 2, 1e-9, "pressed to the creature")
        got = pose(fx, "shieldback", 2, POSES.shieldback[3])
        t.eq(got.name, "shieldback")
        t.eq(got.anim, "block")
        got = pose(fx, "coiler", 3, POSES.coiler[1])
        t.eq(got.name, "coiler")
        t.eq(got.anim, "rear")
        -- A pose played without asking (a Sniper's charge) too.
        set.entities.sniper_adult.anims.charge = nil
        got = pose(fx, "sniper", 2, POSES.sniper[1])
        t.eq(got.name, "sniper")
        t.eq(got.anim, "charge")
    end,

    ["the champions' new moves play their own poses (art job 44)"] = function(t)
        local fx, set = game()
        local Champions = require("champions")
        local function champ(id, kind, fields)
            local a = fish(kind, 1, fields)
            a.champion, a.champArt = id, Champions.ART[id]
            local name, anim, frame, _, _, _, rot = fx.enemyPose(a, T)
            return name, anim, frame, rot
        end
        -- The Bellwether's peal (a toll that peals), its toll otherwise.
        local P = Champions.PEAL.TELL
        local name, anim, frame = champ("bellwether", "bellshell", { tollT = 0.01, tollTell = P, peal = true })
        t.eq(name, "champ_bellwether"); t.eq(anim, "peal")
        t.eq(frame, #set.entities.champ_bellwether.anims.peal.quads, "ends on its last frame")
        name, anim = champ("bellwether", "bellshell", { tollT = 0.5, tollTell = Champions.TOLL.TELL })
        t.eq(anim, "toll")
        -- The Lantern Tyrant's brake: a chained rush's snap, turned to its aim.
        local L = Champions.LUNGE
        local rot
        name, anim, frame, rot = champ("tyrant", "lanternfish", { state = "lungetell", lungeTell = L.SNAP, lungeT = L.SNAP, lungeAim = 0.4 })
        t.eq(name, "champ_tyrant"); t.eq(anim, "brake"); t.eq(frame, 1)
        t.near(rot, 0.4 + math.pi / 2, 1e-9, "turned as the lunge")
        name, anim = champ("tyrant", "lanternfish", { state = "lungetell", lungeTell = L.TELL, lungeT = L.TELL, lungeAim = 0.4 })
        t.eq(anim, "lunge", "a first rush's tell keeps the lunge")
        -- The Great Coiler's spit as its ring closes: wide on the spit.
        local C = Champions.COIL
        name, anim, frame = champ("greatcoiler", "coiler", { state = "coiling", spitT = 0.01 })
        t.eq(name, "champ_coiler"); t.eq(anim, "spit")
        t.eq(frame, #set.entities.champ_coiler.anims.spit.quads, "wide on the spit")
        name, anim, frame = champ("greatcoiler", "coiler", { state = "coiling", spitT = C.SPIT })
        t.eq(frame, 1, "jaws closed just after one")
    end,

    ["the Coiler's body is its form's when drawn, else the base's"] = function(t)
        local fx, set = game()
        local function body(form, fields)
            local a = fish("coiler", form, fields)
            return fx.coilBody(a)
        end
        -- (Whatever of each form's body the manifest holds, it exists.)
        for form = 1, 3 do
            local seg, tail = body(form)
            t.ok(set:has(seg, "segment") and set:has(tail, "tail"), "form " .. form)
            t.eq(fx.baseName(seg), "coiler_body")
        end
        local base = set.entities.coiler_body
        set.entities.coiler_body_adult = nil
        set.entities.coiler_body_elder = nil
        t.eq(body(3), "coiler_body", "none drawn: the base's")
        set.entities.coiler_body_adult = base
        t.eq(body(2), "coiler_body_adult")
        t.eq(body(3), "coiler_body_adult", "an elder takes the adult's, as its head would")
        t.eq(body(1), "coiler_body", "a juvenile keeps its own")
        set.entities.coiler_body_elder = { anims = { segment = base.anims.segment }, meta = base.meta }
        local seg, tail = body(3)
        t.eq(seg, "coiler_body_elder")
        t.eq(tail, "coiler_body", "a tail it lacks: the base's")
        t.eq(body(3, { champArt = "champ_coiler" }), "coiler_body", "the Great Coiler keeps the base's")
    end,
}
