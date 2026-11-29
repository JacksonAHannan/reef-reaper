-- Reef Reaper -- bosses: part-based fights that close each depth (Phase 4).
-- Pure Lua 5.1 / LuaJIT: no LOVE calls. game.lua owns the boss and calls in;
-- main.lua draws it. Designs: research/enemy-design.md 2.7; art contract:
-- art/STYLE.md, "Bosses (part-based)".
--
-- A boss is a set of parts on one sprite sheet. Guard parts fire their own
-- telegraphed attacks and shield the core while any of them lives; armour
-- parts only soak hits. Once the guards are gone the core runs its moves,
-- cycling through one list per phase (phases switch at core HP fractions).
-- Every attack has a tell first. Mirrored parts (`mirror`) reuse a left
-- part's box flipped about the sheet's centre column.

local Boss = {}
-- Art px to world px. A boss also grows with its depth's world (world.scale):
-- the camera pulls back at each depth, and a deeper boss should loom larger
-- on screen, not shrink.
Boss.SCALE = 3
Boss.ENTER_TIME = 2.0
Boss.ORDER = { "bloom", "shellwarden", "tidemother" }   -- by depth

-- Part boxes are art px on the sheet (they mirror the manifest's meta.parts;
-- tests/test_boss.lua keeps them in step). Attack speeds multiply the base
-- pellet speed game.lua passes in. HP is sized for fights of roughly 45-70 s
-- at the damage a run usually has by each depth: an estimate to playtest.
-- `draw` is the manifest's layer order (back to front).
Boss.DEFS = {
    -- Shallows: a coral-anemone mother; two petal arms guard the bulb.
    bloom = {
        name = "Bloom Matriarch", art = "boss_bloom", frameW = 47, frameH = 32, pivot = { 23, 13 },
        draw = { "arm_l", "arm_r", "core" },
        meat = 18, score = 2000,
        parts = {
            { id = "arm_l", art = "arm", box = { 0, 17, 11, 10 }, hp = 35, guard = true,
              attack = { kind = "fan", n = 3, spread = 0.26, every = 2.6, offset = 0, tell = 0.6, speed = 1 } },
            { id = "arm_r", art = "arm", mirror = "arm_l", hp = 35, guard = true,
              attack = { kind = "fan", n = 3, spread = 0.26, every = 2.6, offset = 1.3, tell = 0.6, speed = 1 } },
            { id = "core", art = "core", box = { 14, 4, 19, 19 }, hp = 140, core = true },
        },
        core = {
            { above = 0.34, moves = {
                { kind = "spiral", arms = 2, spin = 1.7, every = 0.12, time = 5, speed = 0.75 },
                { kind = "ring", n = 16, tell = 0.8, speed = 0.9 } } },
            { above = 0, moves = {
                { kind = "wall", gap = 140, tell = 0.5, volleys = 4, every = 1.4, speed = 0.8 },
                { kind = "spiral", arms = 2, spin = -1.4, every = 0.16, time = 3, speed = 0.7 } } },
        },
    },
    -- Twilight: an armoured hermit-nautilus; claws guard, plates soak hits.
    shellwarden = {
        name = "Shellwarden", art = "boss_shellwarden", frameW = 55, frameH = 40, pivot = { 27, 17 },
        draw = { "turret_l", "turret_r", "core", "plate_l", "plate_r" },
        meat = 26, score = 4000,
        parts = {
            { id = "plate_l", art = "plate", box = { 11, 2, 10, 12 }, hp = 40, armor = true },
            { id = "plate_r", art = "plate", mirror = "plate_l", hp = 40, armor = true },
            { id = "turret_l", art = "turret", box = { 7, 12, 9, 16 }, hp = 50, guard = true,
              attack = { kind = "fan", n = 5, spread = 0.2, every = 2.2, offset = 0, tell = 0.7, speed = 1.05 } },
            { id = "turret_r", art = "turret", mirror = "turret_l", hp = 50, guard = true,
              attack = { kind = "fan", n = 5, spread = 0.2, every = 2.2, offset = 1.1, tell = 0.7, speed = 1.05 } },
            { id = "core", art = "core", box = { 14, 4, 27, 26 }, hp = 220, core = true },
        },
        core = {
            { above = 0.34, moves = {
                { kind = "fan", n = 7, spread = 0.17, tell = 0.6, speed = 1.0, volleys = 3, every = 0.9 },
                { kind = "ring", n = 14, tell = 0.8, speed = 0.8 } } },
            { above = 0, moves = {
                { kind = "spiral", arms = 3, spin = 1.2, every = 0.14, time = 4, speed = 0.8 },
                { kind = "wall", gap = 130, tell = 0.5, volleys = 3, every = 1.2, speed = 0.9 } } },
        },
    },
    -- Abyss: a leviathan angler-siphon; wings and tendrils guard the core.
    tidemother = {
        name = "Tidemother", art = "boss_tidemother", frameW = 63, frameH = 48, pivot = { 31, 20 },
        draw = { "wing_l", "wing_r", "tendril_l", "tendril_r", "core" },
        meat = 36, score = 7000,
        parts = {
            { id = "wing_l", art = "wing", box = { 2, 9, 23, 28 }, hp = 70, guard = true,
              attack = { kind = "ring", n = 10, every = 3.4, offset = 0, tell = 0.8, speed = 0.8 } },
            { id = "wing_r", art = "wing", mirror = "wing_l", hp = 70, guard = true,
              attack = { kind = "ring", n = 10, every = 3.4, offset = 1.7, tell = 0.8, speed = 0.8 } },
            { id = "tendril_l", art = "tendril", box = { 13, 5, 13, 12 }, hp = 50, guard = true,
              attack = { kind = "fan", n = 3, spread = 0.12, every = 1.6, offset = 0.4, tell = 0.5, speed = 1.3 } },
            { id = "tendril_r", art = "tendril", mirror = "tendril_l", hp = 50, guard = true,
              attack = { kind = "fan", n = 3, spread = 0.12, every = 1.6, offset = 1.2, tell = 0.5, speed = 1.3 } },
            { id = "core", art = "core", box = { 22, 8, 19, 30 }, hp = 380, core = true },
        },
        core = {
            { above = 0.34, moves = {
                { kind = "spiral", arms = 3, spin = 1.5, every = 0.1, time = 5, speed = 0.8 },
                { kind = "ring", n = 18, tell = 0.8, speed = 0.85 } } },
            { above = 0, moves = {
                { kind = "fan", n = 9, spread = 0.15, tell = 0.6, speed = 1.0, volleys = 3, every = 0.8 },
                { kind = "wall", gap = 120, tell = 0.45, volleys = 4, every = 1.1, speed = 1.0 } } },
        },
    },
}

-- The boss for a depth (1-3).
function Boss.forDepth(depth)
    return Boss.ORDER[math.max(1, math.min(#Boss.ORDER, depth))]
end

-- A part's box on its sheet, mirrored if it is a mirror part.
function Boss.artBox(def, p)
    if p.box then return p.box[1], p.box[2], p.box[3], p.box[4] end
    for _, q in ipairs(def.parts) do
        if q.id == p.mirror then
            local x, y, w, h = q.box[1], q.box[2], q.box[3], q.box[4]
            return def.frameW - x - w, y, w, h
        end
    end
    error("Boss: part " .. tostring(p.id) .. " has no box")
end

-- A new boss of kind entering from above the world (game.lua's world table).
function Boss.new(kind, world)
    local def = assert(Boss.DEFS[kind], "unknown boss " .. tostring(kind))
    local k = world.scale or 1
    local S = Boss.SCALE * k
    local b = { kind = kind, def = def, k = k, S = S, t = 0, sway = 0, cx = world.w / 2,
        cy = -def.frameH * S, targetY = world.top + 56 + def.pivot[2] * S,
        entering = Boss.ENTER_TIME, parts = {}, list = {},
        move = 1, moveT = 0, phase = 1, fired = 0, spin = 0, wallX = world.w / 2, wallDir = 1 }
    for _, p in ipairs(def.parts) do
        local bx, by, bw, bh = Boss.artBox(def, p)
        local part = { id = p.id, art = p.art, hp = p.hp, max = p.hp, guard = p.guard, armor = p.armor,
            core = p.core, attack = p.attack, bx = bx, by = by, bw = bw, bh = bh, dead = false,
            flip = p.mirror ~= nil,
            timer = p.attack and (p.attack.every + (p.attack.offset or 0)) or 0, tell = false, tellT = 0 }
        b.parts[p.id] = part
        b.list[#b.list + 1] = part
    end
    return b
end

-- A part's box in the world.
function Boss.box(b, part)
    local S = b.S
    local ax, ay = b.def.pivot[1] + 0.5, b.def.pivot[2] + 0.5
    return b.cx + (part.bx - ax) * S, b.cy + (part.by - ay) * S, part.bw * S, part.bh * S
end

function Boss.guardsAlive(b)
    for _, p in ipairs(b.list) do
        if p.guard and not p.dead then return true end
    end
    return false
end

-- Whether a part takes no damage right now (entering, or the core while any
-- guard lives).
function Boss.shielded(b, part)
    if b.entering > 0 then return true end
    return part.core and Boss.guardsAlive(b)
end

function Boss.alive(b)
    return not b.parts.core.dead
end

-- The part a box overlaps, armour and guards before the core (they sit over
-- it), or nil.
function Boss.hitTest(b, x, y, w, h)
    local core
    for _, p in ipairs(b.list) do
        if not p.dead then
            local px, py, pw, ph = Boss.box(b, p)
            if x < px + pw and px < x + w and y < py + ph and py < y + h then
                if p.core then core = p else return p end
            end
        end
    end
    return core
end

-- The part nearest (x, y) that can take damage, within range, or nil.
function Boss.nearestVulnerable(b, x, y, range)
    local best, bestD = nil, range * range
    for _, p in ipairs(b.list) do
        if not p.dead and not Boss.shielded(b, p) then
            local px, py, pw, ph = Boss.box(b, p)
            local dx = math.max(px - x, 0, x - (px + pw))
            local dy = math.max(py - y, 0, y - (py + ph))
            local d = dx * dx + dy * dy
            if d <= bestD then best, bestD = p, d end
        end
    end
    return best
end

-- Damage a part. Returns "blocked", "hit", "part" (it broke) or "dead" (the
-- core broke: the boss is beaten). quiet: no hit flash (venom eating at it).
function Boss.damage(b, part, amount, quiet)
    if part.dead then return "blocked" end
    if Boss.shielded(b, part) then return "blocked" end
    part.hp = part.hp - amount
    if not quiet then part.flash = 0.08 end
    if part.hp > 1e-9 then return "hit" end
    part.hp, part.dead, part.tell = 0, true, false
    return part.core and "dead" or "part"
end

-- Attacks ---------------------------------------------------------------------
-- ctx: { px, py (the creature's centre), world, pelletSpeed,
--        fire(x, y, angle, speed), emit(kind, x, y, extra) }

local function partCentre(b, part)
    local x, y, w, h = Boss.box(b, part)
    return x + w / 2, y + h
end

local function aimAt(x, y, ctx)
    return math.atan2(ctx.py - y, ctx.px - x)
end

local function fan(ctx, x, y, n, spread, speed)
    local base = aimAt(x, y, ctx)
    for k = 1, n do
        ctx.fire(x, y, base + (k - (n + 1) / 2) * spread, speed)
    end
end

local function ring(ctx, x, y, n, speed, phase)
    for k = 0, n - 1 do
        ctx.fire(x, y, (phase or 0) + k / n * 2 * math.pi, speed)
    end
end

-- A horizontal wall of shots across the world with one gap at gapX.
local function wall(ctx, y, gapX, gap, speed)
    local w = ctx.world.w
    for x = 18, w - 18, 34 do
        if math.abs(x - gapX) > gap / 2 then ctx.fire(x, y, math.pi / 2, speed) end
    end
end

local function runAttack(b, a, ctx, x, y)
    local v = ctx.pelletSpeed * (a.speed or 1)
    if a.kind == "fan" then
        fan(ctx, x, y, a.n, a.spread, v)
    elseif a.kind == "ring" then
        ring(ctx, x, y, a.n, v, b.t * 0.7)
    end
end

-- The core's current move list (by phase).
local function coreMoves(b)
    local core = b.parts.core
    local frac = core.hp / core.max
    for i, ph in ipairs(b.def.core) do
        if frac > ph.above then return ph.moves, i end
    end
    local n = #b.def.core
    return b.def.core[n].moves, n
end

local function nextMove(b, moves)
    b.move = b.move % #moves + 1
    b.moveT, b.fired = 0, 0
end

local function updateCore(b, dt, ctx)
    local moves, phase = coreMoves(b)
    if phase ~= b.phase then
        b.phase, b.move, b.moveT, b.fired = phase, 1, 0, 0
        ctx.emit("bossphase", b.cx, b.cy, { phase = phase })
    end
    local m = moves[b.move]
    local core = b.parts.core
    local x, y = partCentre(b, core)
    b.moveT = b.moveT + dt
    if m.kind == "spiral" then
        core.tell = false
        b.spin = b.spin + m.spin * dt
        local due = math.floor(b.moveT / m.every)
        while b.fired < due do
            b.fired = b.fired + 1
            ring(ctx, x, y, m.arms, ctx.pelletSpeed * m.speed, b.spin)
        end
        if b.moveT >= m.time then nextMove(b, moves) end
    else
        -- Volleyed moves: a tell, then volleys `every` apart.
        local volleys, every = m.volleys or 1, m.every or 0
        local t = b.moveT - m.tell
        core.tell = t < 0
        if t >= 0 then
            local due = math.min(volleys, math.floor(t / math.max(every, 1e-6)) + 1)
            while b.fired < due do
                b.fired = b.fired + 1
                if m.kind == "ring" then
                    ring(ctx, x, y, m.n, ctx.pelletSpeed * m.speed, b.t)
                elseif m.kind == "fan" then
                    fan(ctx, x, y, m.n, m.spread, ctx.pelletSpeed * m.speed)
                elseif m.kind == "wall" then
                    wall(ctx, y, b.wallX, m.gap, ctx.pelletSpeed * m.speed)
                    -- The gap moves one step per volley, bouncing at the edges.
                    b.wallX = b.wallX + b.wallDir * 110
                    if b.wallX < 120 or b.wallX > ctx.world.w - 120 then
                        b.wallDir = -b.wallDir
                        b.wallX = math.max(120, math.min(ctx.world.w - 120, b.wallX))
                    end
                end
            end
            if b.fired >= volleys and t >= (volleys - 1) * every + 0.6 then nextMove(b, moves) end
        end
    end
end

function Boss.update(b, dt, ctx)
    b.t = b.t + dt
    for _, p in ipairs(b.list) do
        if p.flash then
            p.flash = p.flash - dt
            if p.flash <= 0 then p.flash = nil end
        end
        p.tellT = p.tell and (p.tellT + dt) or 0
    end
    if b.entering > 0 then
        b.entering = math.max(0, b.entering - dt)
        local k = 1 - b.entering / Boss.ENTER_TIME
        local e = 1 - (1 - k) * (1 - k)
        b.cy = -b.def.frameH * b.S + (b.targetY + b.def.frameH * b.S) * e
        return
    end
    -- A slow sway across the top of the arena (from the centre, where it
    -- entered).
    b.sway = b.sway + dt
    b.cx = ctx.world.w / 2 + math.sin(b.sway * 0.4) * ctx.world.w * 0.18
    b.cy = b.targetY + math.sin(b.sway * 0.9) * 6

    for _, p in ipairs(b.list) do
        local a = p.attack
        if a and not p.dead then
            p.timer = p.timer - dt
            if not p.tell and p.timer <= a.tell then
                p.tell = true
                local x, y = partCentre(b, p)
                ctx.emit("bosstell", x, y, { part = p.id })
            end
            if p.timer <= 0 then
                p.tell = false
                p.timer = p.timer + a.every
                local x, y = partCentre(b, p)
                runAttack(b, a, ctx, x, y)
            end
        end
    end
    if not Boss.guardsAlive(b) then updateCore(b, dt, ctx) end
end

-- The boss's health as a fraction of all its parts' health (for the HUD).
function Boss.healthFraction(b)
    local hp, max = 0, 0
    for _, p in ipairs(b.list) do hp, max = hp + p.hp, max + p.max end
    return max > 0 and hp / max or 0
end

return Boss
