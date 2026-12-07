-- Reef Reaper -- the grafts' rules (grafts.lua holds their texts). Pure Lua:
-- no LOVE calls. Hooks from game.lua (a hit, the stats), cardfx.lua (a dash
-- bite, a kill, a dash's end) and traits.lua (a shell loaded).
--
-- Three shared mechanics, each creature's numbers and effects its own:
--   * the bell (defence): it takes hits before your chitin, then refills
--     (by dash bites; the Eel's by kills in a chain; the Deepshell's by
--     shells loaded; the Moray's barnacles grow a bite at a time);
--   * the overcharge (the lantern, risk): three dash bites within 3 s
--     overcharge you for 3 s;
--   * the lash (the tentacle, offence): on a dash.
-- Every number is an Estimate.

local GraftFx = {}

local function Grafts() return require("grafts") end
local function api() return require("traits").api() end

GraftFx.N = {
    bellInk = 2.5, bellInkR = 200,        -- the Ink and Murk Bells: the ink a hit spreads
    snapR = 150, snapMul = 5,             -- a snapping bell: its bite
    snapPoison = 6,                       -- the Medusa's
    stingR = 150, sting = 3,              -- the Medusa's plated bell: its sting
    invuln = 1.0,                         -- s safe after a bell takes a hit
    ringGlobs = 6,                        -- the Moray's plated barnacles: a ring when one breaks
    glowWider = 1.2,                      -- the Anglerfish's plated bell: its glow, while lit
    flashPara = 1,                        -- the Anglerfish's snapping bell: its flash's paralysis
}

-- The bell's rules for the run's graft: { max, refill = "bites" | "chain"
-- | "shells" | "barnacle", need, plated, snapping }, or nil.
function GraftFx.bellRules(state)
    local _, path, v = Grafts().current(state)
    if path ~= "bell" then return nil end
    local c = state.creatureId
    local r = { max = (v == "a") and 2 or 1, plated = v == "a", snapping = v == "b" }
    if c == "harpoon_eel" then r.refill, r.need = "chain", (v == "b") and 15 or 10
    elseif c == "deepshell" then r.refill, r.need = "shells", (v == "b") and 5 or 3
    elseif c == "moray" then
        r.refill, r.max = "barnacle", (v == "a") and 4 or 3
        r.need = (v == "b") and 2 or 1                  -- (bites a barnacle)
    else r.refill, r.need = "bites", (v == "b") and 6 or 4 end
    return r
end

-- A graft taken (grafts.lua take, from game.lua): the bell set up, full
-- (the Moray's barnacles start bare).
function GraftFx.setup(state)
    local r = GraftFx.bellRules(state)
    if not r then state.bell = nil; return end
    state.bell = { charges = (r.refill == "barnacle") and 0 or r.max, progress = 0 }
end

-- Stat modifiers (game.lua upgradeMods): the bell's chitin (a layer's
-- worth, 10: game.lua keeps a layer's), the variants' costs.
function GraftFx.mods(state)
    local out = {}
    local _, path, v = Grafts().current(state)
    if not path then return out end
    local c = state.creatureId
    if path == "bell" then out[#out + 1] = { stat = "chitinMax", add = -require("health").LAYER } end
    if path == "tentacle" and v == "b" then
        if c == "spitfin" then out[#out + 1] = { stat = "fireCooldown", mul = 1.1 }
        elseif c == "moray" then out[#out + 1] = { stat = "jawRegen", mul = 1.2 }
        elseif c == "anglerfish" then out[#out + 1] = { stat = "lureOrbit", mul = 0.9 }
        else out[#out + 1] = { stat = "dashCooldown", mul = 1.2 } end
    end
    return out
end

local function damage(state) return state.stats.damage * require("traits").damageMul(state) end

-- A hit on you (game.lua hurtPlayer, before the chitin): the bell takes it.
-- True when it did. (The chain ends as a crack's would, but for the Eel's
-- plated bell.)
function GraftFx.bellHit(state)
    local b, r = state.bell, GraftFx.bellRules(state)
    if not (b and r and b.charges > 0) then return false end
    local A, Marks = api(), require("marks")
    local x, y = A.playerCenter(state)
    local c = state.creatureId
    -- (The Deepshell's plated bell loads a shell for each hit it takes, while
    -- it still holds that charge, so these shells never rebuild it: the
    -- owner's pick, 2026-12-03, after a run it carried, refilling from its
    -- own hits with Clamshell Lip loading the rest. GraftFx.shellLoaded.)
    if c == "deepshell" and r.plated then require("cardfx2").loadShell(state, x, y) end
    b.charges = b.charges - 1
    b.progress = 0
    local p = state.player
    p.invulnerable = math.max(p.invulnerable or 0, GraftFx.N.invuln)
    if not (c == "harpoon_eel" and r.plated) then state.chain, state.chainTimer = 0, 0 end
    -- what a hit on it does
    if c == "spitfin" or c == "harpoon_eel" then
        local R = (c == "spitfin" and r.plated) and 9999 or GraftFx.N.bellInkR
        require("cardfx2").near(state, x, y, R, function(o) Marks.ink(state, o, GraftFx.N.bellInk) end)
    elseif c == "glass_medusa" and r.plated then
        require("cardfx2").near(state, x, y, GraftFx.N.stingR, function(o) Marks.poison(state, o, GraftFx.N.sting) end)
    elseif c == "moray" and r.plated then
        local speed = state.stats.bulletSpeed
        for k = 1, GraftFx.N.ringGlobs do
            local ang = k / GraftFx.N.ringGlobs * 2 * math.pi
            local g = A.addGlob(state, x, y, math.sin(ang) * speed, -math.cos(ang) * speed, "spread", 1)
            if g then g.src = "graft" end
        end
    end
    if b.charges <= 0 and r.snapping and c ~= "moray" then GraftFx.snap(state, x, y) end
    A.emit(state, "bellhit", x, y, { charges = b.charges, broke = b.charges <= 0 })
    return true
end

-- A snapping bell breaks at (x, y).
function GraftFx.snap(state, x, y)
    local A, Marks = api(), require("marks")
    local c = state.creatureId
    local N = GraftFx.N
    if c == "deepshell" then                                    -- every loaded shell, in a ring, at 2x
        local n = state.shellCharges or 0
        state.shellCharges = 0
        local speed = state.stats.bulletSpeed
        for k = 1, n do
            local ang = k / math.max(1, n) * 2 * math.pi
            local g = A.addGlob(state, x, y, math.sin(ang) * speed, -math.cos(ang) * speed, "spread",
                require("game").SHELL_DAMAGE * 2)
            if g then g.src, g.pierce, g.hits = "graft", 99, {} end
        end
    elseif c == "anglerfish" then                               -- a flash through the glow
        local reach = require("game").auraReach(state)
        local burn = require("game").auraBurn(state) * N.snapMul
        require("cardfx2").near(state, x, y, reach, function(o)
            A.damageFish(state, o, burn)
            if not o.dead then Marks.paralyse(state, o, N.flashPara) end
        end)
    else
        local d = damage(state) * N.snapMul
        require("cardfx2").near(state, x, y, N.snapR, function(o)
            A.damageFish(state, o, d)
            if not o.dead then
                if c == "harpoon_eel" then require("cardfx2").bleed(state, o, "graft", 3) end
                if c == "glass_medusa" then Marks.poison(state, o, N.snapPoison) end
            end
        end)
    end
    A.emit(state, "bellsnap", x, y, { radius = N.snapR })
end

-- A dash bit fish a (cardfx.lua dashBit): the bell's refill, the barnacles.
function GraftFx.dashBit(state, a)
    local b, r = state.bell, GraftFx.bellRules(state)
    if b and r then
        if r.refill == "bites" and b.charges <= 0 then
            b.progress = b.progress + 1
            if b.progress >= r.need then b.charges, b.progress = r.max, 0; GraftFx.lit(state) end
        elseif r.refill == "barnacle" then
            if r.snapping and b.charges >= 3 then                 -- spend them: the bite
                b.charges, b.progress = 0, 0
                local x, y = api().playerCenter(state)
                local d = damage(state) * GraftFx.N.snapMul
                require("cardfx2").near(state, x, y, GraftFx.N.snapR, function(o) api().damageFish(state, o, d) end)
                api().emit(state, "bellsnap", x, y, { radius = GraftFx.N.snapR })
            elseif b.charges < r.max then
                b.progress = b.progress + 1
                if b.progress >= r.need then b.charges, b.progress = b.charges + 1, 0; GraftFx.lit(state) end
            end
        end
    end
    if GraftFx.lanternBite then GraftFx.lanternBite(state, a) end
    if GraftFx.lashBite then GraftFx.lashBite(state, a) end
end

-- A kill (cardfx.lua onKill): the Eel's bell refills on its chain.
function GraftFx.onKill(state, a)
    local b, r = state.bell, GraftFx.bellRules(state)
    if b and r and r.refill == "chain" and b.charges <= 0 and (state.chain or 0) > 0
        and (state.chain % r.need) == 0 then
        b.charges, b.progress = r.max, 0
        GraftFx.lit(state)
    end
end

-- A shell loaded (traits.lua onShellLoaded): the Deepshell's bell rebuilds.
function GraftFx.shellLoaded(state)
    local b, r = state.bell, GraftFx.bellRules(state)
    if b and r and r.refill == "shells" and b.charges <= 0 then
        b.progress = b.progress + 1
        if b.progress >= r.need then b.charges, b.progress = r.max, 0; GraftFx.lit(state) end
    end
end

function GraftFx.lit(state)
    local x, y = api().playerCenter(state)
    api().emit(state, "belllit", x, y, { charges = state.bell.charges })
end

-- The Anglerfish's plated bell: its glow wider while lit (game.lua auraReach).
function GraftFx.auraMul(state)
    local b, r = state.bell, GraftFx.bellRules(state)
    if b and r and r.plated and state.creatureId == "anglerfish" and b.charges > 0 then return GraftFx.N.glowWider end
    return 1
end

-- ---------------------------------------------------------------------------
-- The overcharge (the lantern): three dash bites within WINDOW s overcharge
-- you for TIME s (the Rift variant: four to start, and each bite then keeps
-- it going). While overcharged your attack's hits paralyse, and each
-- creature's own: the Spitfin spits twice as fast; the Eel's bursts are
-- twice as wide; the Moray's Jaw gets each strike's charge back; the
-- Medusa's touch burns; the Deepshell loads a shell a second; the
-- Anglerfish's glow pulses twice as fast.

GraftFx.L = { bites = 3, riftBites = 4, window = 3, time = 3, para = 0.4, swallowR = 90,
              touchR = 50, touchMul = 3, shellEvery = 1, darts = 2 }

local function lanternRules(state)
    local _, path, v = Grafts().current(state)
    if path ~= "lantern" then return nil end
    return { rift = v == "b", gulp = v == "a" }
end
GraftFx.lanternRules = lanternRules

local function L(state)
    state.lantern = state.lantern or { clock = 0, bites = {}, untilT = -1, shellT = 0 }
    return state.lantern
end

-- Whether the run's creature is overcharged now.
function GraftFx.over(state)
    local l = state.lantern
    return (l and lanternRules(state) and l.clock < l.untilT) and true or false
end

-- Whether the Moray's Jaw is the overcharged gulping one (it swallows every
-- shot in its bite; the plain Jaw only its devoured fish's: game.lua).
function GraftFx.gulps(state)
    if state.creatureId ~= "moray" or not GraftFx.over(state) then return false end
    local lr = lanternRules(state)
    return (lr and lr.gulp) and true or false
end

-- A dash bite (from dashBit): count it; overcharge on the third (fourth).
function GraftFx.lanternBite(state, a)
    local r = lanternRules(state)
    if not r then return end
    local l = L(state)
    if r.rift and GraftFx.over(state) then                    -- (Rift: biting keeps it going)
        l.untilT = l.clock + GraftFx.L.time
        return
    end
    local keep = {}
    for _, t in ipairs(l.bites) do if l.clock - t <= GraftFx.L.window then keep[#keep + 1] = t end end
    keep[#keep + 1] = l.clock
    l.bites = keep
    if not GraftFx.over(state) and #keep >= (r.rift and GraftFx.L.riftBites or GraftFx.L.bites) then
        l.bites, l.untilT, l.shellT = {}, l.clock + GraftFx.L.time, 0
        local x, y = api().playerCenter(state)
        api().emit(state, "overcharge", x, y, { time = GraftFx.L.time })
    end
end

-- Each tick (cardfx.lua tick: playing and the meat phase alike).
function GraftFx.tick(state, dt)
    if GraftFx.lashTick then GraftFx.lashTick(state, dt) end
    local l = state.lantern
    if not l then return end
    l.clock = l.clock + dt
    if not GraftFx.over(state) then return end
    local c = state.creatureId
    local A = api()
    if c == "glass_medusa" then                               -- the touch burns
        local x, y = A.playerCenter(state)
        local d = damage(state) * GraftFx.L.touchMul * dt
        require("cardfx2").near(state, x, y, GraftFx.L.touchR, function(o) A.damageFish(state, o, d) end)
    elseif c == "deepshell" then                              -- a shell a second
        l.shellT = l.shellT + dt
        if l.shellT >= GraftFx.L.shellEvery then
            l.shellT = l.shellT - GraftFx.L.shellEvery
            local x, y = A.playerCenter(state)
            require("cardfx2").loadShell(state, x, y)
        end
    end
end

-- The attack's numbers while overcharged (game.lua).
function GraftFx.fireMul(state)                               -- the Spitfin's spit
    return (state.creatureId == "spitfin" and GraftFx.over(state)) and 0.5 or 1
end
function GraftFx.burstMul(state)                              -- the Eel's burst
    return (state.creatureId == "harpoon_eel" and GraftFx.over(state)) and 2 or 1
end
function GraftFx.pulseMul(state)                              -- the Anglerfish's glow
    return (state.creatureId == "anglerfish" and GraftFx.over(state)) and 0.5 or 1
end

local ATTACK = { attack = true, burst = true, jaw = true, aura = true }

-- A hit of yours (cardfx.lua onHit): an overcharged attack paralyses; a
-- graft's poison dart lands.
function GraftFx.onHit(state, a, src, glob)
    if not a or a.dead then return end
    if GraftFx.lashHit then GraftFx.lashHit(state, a, src, glob) end
    if glob and glob.graftPoison then require("marks").poison(state, a, glob.graftPoison) end
    if ATTACK[src] and GraftFx.over(state) then require("marks").paralyse(state, a, GraftFx.L.para) end
end

-- Shots near (x, y) swallowed at the next tick (a hit may be inside the
-- shot pass); then_(n) with how many.
local function gulp(state, x, y, r, then_)
    require("cardfx2").wipeLater(state, x, y, r, nil, then_)
end

local function spitAt(state, x, y, n, look, dmg, mark)
    local A = api()
    local speed = state.stats.bulletSpeed
    for _ = 1, n do
        local o = A.nearestFish(state, x, y, 4000)
        if not o then return end
        local dx, dy = o.cx - x, o.cy - y
        local d = math.max(1, math.sqrt(dx * dx + dy * dy))
        local g = A.addGlob(state, x, y, dx / d * speed, dy / d * speed, look, dmg)
        if g then g.src = "graft"; if mark then mark(g) end end
    end
end

-- A dash started at (x, y) (cardfx.lua onDash): the gulping variants.
function GraftFx.onDash(state, x, y)
    GraftFx.tongue(state, x, y)                               -- (the Spitfin's tentacle path)
    local r = lanternRules(state)
    if not (r and r.gulp and GraftFx.over(state)) then return end
    local c = state.creatureId
    if c == "spitfin" then
        gulp(state, x, y, GraftFx.L.swallowR, function(n)
            for _ = 1, n do require("cardfx2").loadShell(state, x, y) end
        end)
    elseif c == "glass_medusa" then
        gulp(state, x, y, GraftFx.L.swallowR, function(n)
            spitAt(state, x, y, n, "spread", 0.5, function(g) g.graftPoison = GraftFx.L.darts end)
        end)
    end
end

-- A dash ended at (x, y) (cardfx.lua dashEnd): the Eel's gulping burst.
function GraftFx.dashEnd(state, fx, fy, x, y)
    local r = lanternRules(state)
    if r and r.gulp and GraftFx.over(state) and state.creatureId == "harpoon_eel" then
        gulp(state, x, y, GraftFx.L.swallowR * 1.4, function(n) spitAt(state, x, y, n, "basic", 1) end)
    end
    if GraftFx.lash then GraftFx.lash(state, fx, fy, x, y) end   -- (the tentacles)
end

-- The Moray's Jaw struck at (x, y), radius r (game.lua jawDevour): an
-- overcharged strike's charge comes back; the gulping one swallows the
-- shots in its bite, each loading a shell.
-- (swallowed: the shots its bite cleared)
function GraftFx.jawStrike(state, x, y, r, echo, swallowed)
    if GraftFx.jawTentacle then GraftFx.jawTentacle(state, x, y, r, echo) end   -- (the Moray's tentacle path)
    if echo or state.creatureId ~= "moray" or not GraftFx.over(state) then return end
    api().addBombCharge(state, 1)
    local lr = lanternRules(state)
    if lr and lr.gulp then
        for _ = 1, (swallowed or 0) do require("cardfx2").loadShell(state, x, y) end
    end
end

-- A shot swallowed (game.lua, the Deepshell's swallow): the gulping lantern
-- spits it straight back as a shell.
function GraftFx.onSwallow(state)
    local lr = lanternRules(state)
    if not (lr and lr.gulp and GraftFx.over(state) and state.creatureId == "deepshell") then return end
    local x, y = api().playerCenter(state)
    spitAt(state, x, y, 1, "spread", require("game").SHELL_DAMAGE, function(g) g.pierce, g.hits = 99, {} end)
end

-- The Anglerfish's pulse at (x, y), reach r (game.lua updateAura): the
-- gulping glow swallows the shots inside it.
function GraftFx.pulse(state, x, y, r)
    local lr = lanternRules(state)
    if lr and lr.gulp and GraftFx.over(state) and state.creatureId == "anglerfish" then gulp(state, x, y, r) end
end

-- ---------------------------------------------------------------------------
-- The lash (the tentacle, offence): each creature's own, on a dash. The oar
-- variants (a) sweep all round you; the lure variants (b) draw fish in.

GraftFx.T = { tongueR = 250, tongueMul = 3, tongueCorrode = 2, oarR = 120, ahead = 120, width = 32,
              medusaStacks = 3, oarStacks = 4, shellCorrode = 2, oarCorrode = 3, seed = 2,
              pull = 60, lureR = 150, tipBehind = 60, tipSting = 2, anglerPullR = 200, anglerPull = 40,
              eelLureR = 120, eelLureTime = 2, jawLureTime = 2, jawLureR = 150, jawLureHit = 60,
              echoDelay = 0.3, bleed = 3 }

local function tentacle(state)
    local _, path, v = Grafts().current(state)
    if path ~= "tentacle" then return nil end
    return { oar = v == "a", lure = v == "b" }
end
GraftFx.tentacleRules = tentacle

-- Fish within w of the segment (x1, y1)-(x2, y2).
local function alongPath(state, x1, y1, x2, y2, w, fn)
    local A = api()
    local dx, dy = x2 - x1, y2 - y1
    local len2 = math.max(1e-6, dx * dx + dy * dy)
    for _, o in ipairs(state.aliens) do
        if not o.dead and A.isSolid(o) then
            local u = math.max(0, math.min(1, ((o.cx - x1) * dx + (o.cy - y1) * dy) / len2))
            local px, py = x1 + dx * u, y1 + dy * u
            if (o.cx - px) ^ 2 + (o.cy - py) ^ 2 <= (w + math.max(o.w, o.h) / 2) ^ 2 then fn(o) end
        end
    end
end

-- Move fish o a step toward (x, y).
local function drawToward(o, x, y, step)
    local dx, dy = x - o.cx, y - o.cy
    local d = math.sqrt(dx * dx + dy * dy)
    if d < 8 then return end
    local s = math.min(step, d - 8)
    o.cx, o.cy = o.cx + dx / d * s, o.cy + dy / d * s
    o.x, o.y = o.cx - o.w / 2, o.cy - o.h / 2
end

-- A dash started (onDash): the Spitfin's tongue; the Moray's once-a-dash
-- regrowth resets.
function GraftFx.tongue(state, x, y)
    state.graftDash = {}
    local t = tentacle(state)
    if not t or state.creatureId ~= "spitfin" then return end
    local A, Marks, T = api(), require("marks"), GraftFx.T
    local d = damage(state) * T.tongueMul
    if t.oar then
        require("cardfx2").near(state, x, y, T.oarR, function(o)
            A.damageFish(state, o, d)
            if not o.dead then Marks.corrode(state, o, T.tongueCorrode) end
        end)
    else
        local o = A.nearestFish(state, x, y, T.tongueR)
        if o then
            A.damageFish(state, o, d)
            if not o.dead then
                Marks.corrode(state, o, T.tongueCorrode)
                if t.lure then drawToward(o, x, y, 9999); o.graftLure = true end   -- reeled in, marked
            end
        end
    end
    A.emit(state, "lash", x, y, { r = t.oar and T.oarR or T.tongueR })
end

-- A dash ended at (x, y), from (fx, fy) (dashEnd): the lashes.
function GraftFx.lash(state, fx, fy, x, y)
    local t = tentacle(state)
    if not t then return end
    local c, A, Marks, T = state.creatureId, api(), require("marks"), GraftFx.T
    local X = require("cardfx2")
    if c == "spitfin" or c == "moray" then return end
    if t.oar then                                               -- all round you
        X.near(state, x, y, T.oarR, function(o)
            if c == "harpoon_eel" then A.damageFish(state, o, damage(state) * 2); if not o.dead then X.bleed(state, o, "graft", T.bleed) end
            elseif c == "glass_medusa" then Marks.poison(state, o, T.oarStacks)
            elseif c == "deepshell" then A.damageFish(state, o, damage(state) * 2); if not o.dead then Marks.corrode(state, o, T.oarCorrode) end
            elseif c == "anglerfish" then o.infected = math.max(o.infected or 0, T.seed); o.graftSeeded = true end
        end)
        A.emit(state, "lash", x, y, { r = T.oarR })
        return
    end
    local dx, dy = x - fx, y - fy
    local len = math.sqrt(dx * dx + dy * dy)
    if c == "harpoon_eel" then                                  -- ahead of the dash's end
        if len < 1 then return end
        local ex, ey = x + dx / len * T.ahead, y + dy / len * T.ahead
        alongPath(state, x, y, ex, ey, T.width, function(o)
            A.damageFish(state, o, damage(state))
            if not o.dead then X.bleed(state, o, "graft", T.bleed) end
        end)
        A.emit(state, "lash", x, y, { tx = ex, ty = ey })
    else                                                        -- along the dash's path
        alongPath(state, fx, fy, x, y, T.width, function(o)
            if c == "glass_medusa" then Marks.poison(state, o, T.medusaStacks)
            elseif c == "deepshell" then Marks.corrode(state, o, T.shellCorrode)
            elseif c == "anglerfish" then o.infected = math.max(o.infected or 0, T.seed) end
        end)
        if c == "deepshell" then                                -- the shots it touches, swallowed
            local k = math.max(1, math.floor(len / 40))
            for i = 0, k do
                local u = i / k
                X.wipeLater(state, fx + dx * u, fy + dy * u, T.width, nil, t.lure and function(n)
                    for _ = 1, n do X.loadShell(state, x, y) end
                end or nil)
            end
        end
        A.emit(state, "lash", fx, fy, { tx = x, ty = y })
    end
end

-- The Moray's Jaw struck (jawStrike): its tentacle path.
function GraftFx.jawTentacle(state, x, y, r, echo)
    local t = tentacle(state)
    if not t or state.creatureId ~= "moray" or echo then return end
    local T = GraftFx.T
    if t.oar then                                               -- it swings back: a second strike
        state.graftEchoes = state.graftEchoes or {}
        state.graftEchoes[#state.graftEchoes + 1] = { t = T.echoDelay, x = x, y = y, r = r }
    elseif t.lure then
        local L0 = state.jawLure
        if L0 and (x - L0.x) ^ 2 + (y - L0.y) ^ 2 <= T.jawLureHit ^ 2 then   -- the strike there: twice
            state.graftEchoes = state.graftEchoes or {}
            state.graftEchoes[#state.graftEchoes + 1] = { t = 0.05, x = x, y = y, r = r }
            state.jawLure = nil
        else
            state.jawLure = { x = x, y = y, t = T.jawLureTime }
        end
    end
end

-- A hit (onHit): the Moray's Jaw makes fish bleed; the Spitfin's reeled
-- fish takes the 2x once. (The Eel's snap lures: GraftFx.snapHit.)
function GraftFx.lashHit(state, a, src, glob)
    local t = tentacle(state)
    if not t then return end
    local c = state.creatureId
    if c == "moray" and src == "jaw" then require("cardfx2").bleed(state, a, "graft", GraftFx.T.bleed)
    elseif c == "spitfin" and src == "attack" and a.graftLure then a.graftLure = nil end
end

-- The Eel's snap bit fish a (cardfx2.lua snapHit): its lure takes it (the
-- harpoon's did, before the snap).
function GraftFx.snapHit(state, a)
    local t = tentacle(state)
    if t and t.lure and state.creatureId == "harpoon_eel" and not a.dead then a.graftLureT = GraftFx.T.eelLureTime end
end

-- What a hit on fish a is worth (traits.lua hitMul): the reeled fish, 2x.
function GraftFx.hitMul(state, a)
    return (a.graftLure and state.creatureId == "spitfin") and 2 or 1
end

-- What the glow does to fish a (game.lua updateAura): seeded, 2x (the
-- Anglerfish's oar tentacle).
function GraftFx.auraMulFor(state, a)
    local t = tentacle(state)
    return (t and t.oar and a.infected and state.creatureId == "anglerfish") and 2 or 1
end

-- A dash bit fish a (dashBit): the Moray's bleeding prey regrows a charge.
function GraftFx.lashBite(state, a)
    local t = tentacle(state)
    if not t or state.creatureId ~= "moray" then return end
    state.graftDash = state.graftDash or {}
    if a.bleed and not state.graftDash.regrown then
        state.graftDash.regrown = true
        api().addBombCharge(state, 1)
    end
end

-- Each tick: the lures draw fish in; the Moray's second strikes land.
function GraftFx.lashTick(state, dt)
    local t = tentacle(state)
    if not t then return end
    local c, A, T = state.creatureId, api(), GraftFx.T
    local X = require("cardfx2")
    if state.graftEchoes then
        for i = #state.graftEchoes, 1, -1 do
            local e = state.graftEchoes[i]
            e.t = e.t - dt
            if e.t <= 0 then
                table.remove(state.graftEchoes, i)
                A.jawEcho(state, e.x, e.y, e.r, "jaw")
            end
        end
    end
    if not t.lure then return end
    local step = T.pull * dt
    if c == "harpoon_eel" then
        for _, a in ipairs(state.aliens) do
            if a.graftLureT and a.graftLureT > 0 and not a.dead then
                a.graftLureT = a.graftLureT - dt
                X.near(state, a.cx, a.cy, T.eelLureR, function(o) drawToward(o, a.cx, a.cy, step) end, a)
            end
        end
    elseif c == "moray" and state.jawLure then
        local L0 = state.jawLure
        L0.t = L0.t - dt
        if L0.t <= 0 then state.jawLure = nil
        else X.near(state, L0.x, L0.y, T.jawLureR, function(o) drawToward(o, L0.x, L0.y, step) end) end
    elseif c == "glass_medusa" then
        local x, y = A.playerCenter(state)
        local tx, ty = x, y + T.tipBehind
        X.near(state, tx, ty, T.lureR, function(o)
            drawToward(o, tx, ty, step)
            if (o.cx - tx) ^ 2 + (o.cy - ty) ^ 2 <= 40 * 40 then
                o.graftStingT = (o.graftStingT or 0) + dt
                if o.graftStingT >= 1 / T.tipSting then
                    o.graftStingT = 0
                    require("marks").poison(state, o, 1)
                end
            end
        end)
    elseif c == "anglerfish" then
        local x, y = A.playerCenter(state)
        X.near(state, x, y, T.anglerPullR, function(o) drawToward(o, x, y, T.anglerPull * dt) end)
    end
end

return GraftFx
