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
--
-- The rework (the user's playtest notes, 2026-11-29: "bosses are samey and
-- boring... rework them into dynamic attackers with complex bullet hell
-- patterns"): each boss moves with purpose (roaming between places, a
-- telegraphed charge down a lane, a dive and re-emergence), and fires
-- layered patterns whose shots curve, brake and re-aim, weave and split
-- (a shot's `pat`, moved by Boss.moveShot). Each boss has its own voice:
-- the Bloom Matriarch petals and pollen, the Shellwarden turret streams,
-- rotating beams and splitting shells, the Tidemother vortices, tides and
-- dives. Three phases each, faster and denser as the core weakens.

local Lang = require("lang")

local Boss = {}

-- Rigged bosses (the boss rework, 2026-11-30): a def with `rig` names a
-- module (jelly.lua) that builds the boss and answers its geometry, hits,
-- contact, shielding and update; the rest of this module (damage, health,
-- the nearest part) works on its parts as on any boss's.
-- Art px to world px. A boss also grows with its depth's world (world.scale):
-- the camera pulls back at each depth, and a deeper boss should loom larger
-- on screen, not shrink.
Boss.SCALE = 3
Boss.ENTER_TIME = 2.0
-- (The boss rework, 2026-11-30: the jellyfish, the eel and the squid
-- replace the Bloom, the Shellwarden and the Tidemother. The old bosses stay
-- defined for the part-boss engine's tests.)
Boss.ORDER = { "jelly", "eel", "squid" }   -- by depth
Boss.SHOT_CAP = 220            -- enemy shots in the water at once, at most, in a boss fight

-- Part boxes are art px on the sheet (they mirror the manifest's meta.parts;
-- tests/test_boss.lua keeps them in step). Attack speeds multiply the base
-- pellet speed game.lua passes in. HP is sized for fights of roughly 45-70 s
-- at the damage a run usually has by each depth: an estimate to playtest.
-- `draw` is the manifest's layer order (back to front).
--
-- Patterns (a guard's `attack`, a core move): every one tells first (`tell`
-- s), then fires. Volleyed ones fire `volleys` volleys `every` s apart;
-- streamed ones fire every `every` s for `time` s.
--   fan      n aimed shots `spread` rad apart
--   ring     n shots all round, turning with time
--   petals   a fan of n slow shots that curve (`curve` rad/s) as they fly
--   flower   `arms` shots all round in `layers` rings, each layer a little
--            slower and curving the other way: petals unfolding
--   pollen   a ring of n that brakes to a stop (`stop` s), hangs, and at
--            `wait` s turns on the creature and flies (`go` x speed)
--   shells   n big aimed orbs that burst into rings of `into` at `split` s
--   wall     a row across the water with one gap (`gap` px) `shift` px
--            beside the creature, on alternate sides volley by volley
--   spiral   (streamed) `arms` shots turning `spin` rad/s; `curve` bends them
--   vortex   (streamed) two spirals turning opposite ways, curving apart
--   stream   (streamed) shots at the creature, swaying `sweep` rad
--   rain     (streamed) shots falling from the top across the water,
--            weaving (`wave` = { px, rad/s })
--   charge   the boss draws a lane at the creature (`tell` s), lunges down
--            it, bursts (`burst` shots all round) and swims home
--   dive     the boss sinks out of sight, crosses, and rises elsewhere,
--            bursting as it arrives
-- A boss roams between its `roam` anchors (fractions of the water's width,
-- px below its place) every `every` s, or `orbit`s, when not charging or
-- diving.
Boss.DEFS = {
    -- The boss rework (2026-11-30): the giant jellyfish (jelly.lua), rigged:
    -- a bell, four whip tentacles and two oral arms on chains. Not in the
    -- depth order until its art and its playtest; Boss.new("jelly") builds it.
    -- (Its name is a working name.)
    jelly = { rig = "jelly", meat = 18, score = 2000 },
    eel = { rig = "eel", meat = 24, score = 3000 },     -- (working name)
    squid = { rig = "squid", meat = 30, score = 4000 },  -- (working name)
    -- Shallows: a coral-anemone mother; two petal arms guard the bulb. It
    -- drifts between three places, petals crossing from its arms; the bulb
    -- unfolds flowers, spirals and pollen, and at the last uproots and
    -- lunges. (No walls: the first boss teaches the curving shots.)
    bloom = {
        art = "boss_bloom", frameW = 47, frameH = 32, pivot = { 23, 13 },
        draw = { "arm_l", "arm_r", "core" },
        meat = 18, score = 2000,
        roam = { every = 4.5, glide = 1.3, anchors = { { 0.5, 0 }, { 0.3, 14 }, { 0.7, 14 }, { 0.5, -4 } } },
        parts = {
            { id = "arm_l", art = "arm", box = { 0, 17, 11, 10 }, hp = 35, guard = true,
              attack = { kind = "petals", n = 4, spread = 0.34, curve = 0.55, every = 2.8, offset = 0, tell = 0.6, speed = 0.85 } },
            { id = "arm_r", art = "arm", mirror = "arm_l", hp = 35, guard = true,
              attack = { kind = "petals", n = 4, spread = 0.34, curve = -0.55, every = 2.8, offset = 1.4, tell = 0.6, speed = 0.85 } },
            { id = "core", art = "core", box = { 14, 4, 19, 19 }, hp = 140, core = true },
        },
        core = {
            { above = 0.66, moves = {
                { kind = "flower", arms = 5, layers = 2, curve = 0.6, tell = 0.7, volleys = 3, every = 1.0, speed = 0.72 },
                { kind = "pollen", n = 12, tell = 0.7, speed = 1.0, stop = 0.55, wait = 1.15, go = 1.0 } } },
            { above = 0.33, moves = {
                { kind = "spiral", arms = 3, spin = 1.5, every = 0.17, time = 4, speed = 0.7, curve = 0.3, tell = 0.6 },
                { kind = "pollen", n = 14, tell = 0.7, speed = 1.0, stop = 0.5, wait = 1.05, go = 1.0 },
                { kind = "flower", arms = 5, layers = 2, curve = -0.55, tell = 0.6, volleys = 2, every = 1.1, speed = 0.72 } } },
            { above = 0, moves = {
                { kind = "charge", tell = 0.9, speed = 820, burst = 10 },
                { kind = "pollen", n = 16, tell = 0.6, speed = 1.0, stop = 0.5, wait = 1.0, go = 1.05 },
                { kind = "flower", arms = 6, layers = 2, curve = 0.8, tell = 0.6, volleys = 2, every = 1.0, speed = 0.78 },
                { kind = "spiral", arms = 2, spin = -1.9, every = 0.13, time = 3.5, speed = 0.78, curve = -0.4, tell = 0.5 } } },
        },
    },
    -- Twilight: an armoured hermit-nautilus; claws guard, plates soak hits.
    -- It rolls from side to side, a turret raking streams at the creature and
    -- the other spitting fans; the shell sweeps rotating beams, lobs shells
    -- that burst, rams, and at the last spins crossing beams.
    shellwarden = {
        art = "boss_shellwarden", frameW = 55, frameH = 40, pivot = { 27, 17 },
        draw = { "turret_l", "turret_r", "core", "plate_l", "plate_r" },
        meat = 26, score = 4000,
        roam = { every = 4.0, glide = 1.3, anchors = { { 0.3, 0 }, { 0.7, 0 } } },
        parts = {
            { id = "plate_l", art = "plate", box = { 11, 2, 10, 12 }, hp = 40, armor = true },
            { id = "plate_r", art = "plate", mirror = "plate_l", hp = 40, armor = true },
            { id = "turret_l", art = "turret", box = { 7, 12, 9, 16 }, hp = 50, guard = true,
              attack = { kind = "stream", every = 2.4, offset = 0, tell = 0.6, time = 0.6, rate = 0.08, speed = 1.1, sweep = 0.1 } },
            { id = "turret_r", art = "turret", mirror = "turret_l", hp = 50, guard = true,
              attack = { kind = "fan", n = 5, spread = 0.2, every = 2.4, offset = 1.2, tell = 0.7, speed = 1.05 } },
            { id = "core", art = "core", box = { 14, 4, 27, 26 }, hp = 220, core = true },
        },
        core = {
            { above = 0.66, moves = {
                { kind = "spiral", arms = 3, spin = 0.7, every = 0.15, time = 3, speed = 0.9, tell = 0.6 },
                { kind = "fan", n = 7, spread = 0.17, tell = 0.6, volleys = 2, every = 0.9, speed = 1.0 } } },
            { above = 0.33, moves = {
                { kind = "shells", n = 3, spread = 0.45, tell = 0.7, volleys = 2, every = 1.3, speed = 0.65, split = 0.9, into = 8, intoSpeed = 0.8 },
                { kind = "charge", tell = 0.8, speed = 900, burst = 10 },
                { kind = "stream", tell = 0.5, time = 1.6, rate = 0.06, speed = 1.2, sweep = 0.35 } } },
            { above = 0, moves = {
                { kind = "vortex", arms = 3, spin = 1.0, every = 0.18, time = 4, speed = 0.8, curve = 0, tell = 0.6 },
                { kind = "wall", gap = 210, shift = 70, tell = 0.6, volleys = 2, every = 1.4, speed = 0.75 },
                { kind = "charge", tell = 0.7, speed = 950, burst = 12 },
                { kind = "shells", n = 4, spread = 0.4, tell = 0.6, volleys = 2, every = 1.2, speed = 0.7, split = 0.8, into = 10, intoSpeed = 0.85 } } },
        },
    },
    -- Abyss: a leviathan angler-siphon; wings and tendrils guard the core. It
    -- circles the deep, its wings casting pollen-like spores and its tendrils
    -- whipping streams; the core spins vortices, sends tides of weaving shots,
    -- lobs shells, and dives to rise somewhere else.
    tidemother = {
        art = "boss_tidemother", frameW = 63, frameH = 48, pivot = { 31, 20 },
        draw = { "wing_l", "wing_r", "tendril_l", "tendril_r", "core" },
        meat = 36, score = 7000,
        roam = { orbit = true, rx = 0.2, ry = 18, rate = 0.45 },
        parts = {
            { id = "wing_l", art = "wing", box = { 2, 9, 23, 28 }, hp = 70, guard = true,
              attack = { kind = "pollen", n = 10, every = 3.6, offset = 0, tell = 0.8, speed = 0.9, stop = 0.5, wait = 1.0, go = 1.0 } },
            { id = "wing_r", art = "wing", mirror = "wing_l", hp = 70, guard = true,
              attack = { kind = "pollen", n = 10, every = 3.6, offset = 1.8, tell = 0.8, speed = 0.9, stop = 0.5, wait = 1.0, go = 1.0 } },
            { id = "tendril_l", art = "tendril", box = { 13, 5, 13, 12 }, hp = 50, guard = true,
              attack = { kind = "stream", every = 1.9, offset = 0.4, tell = 0.5, time = 0.5, rate = 0.06, speed = 1.3, sweep = 0.25 } },
            { id = "tendril_r", art = "tendril", mirror = "tendril_l", hp = 50, guard = true,
              attack = { kind = "stream", every = 1.9, offset = 1.35, tell = 0.5, time = 0.5, rate = 0.06, speed = 1.3, sweep = -0.25 } },
            { id = "core", art = "core", box = { 22, 8, 19, 30 }, hp = 380, core = true },
        },
        core = {
            { above = 0.66, moves = {
                { kind = "vortex", arms = 2, spin = 1.1, every = 0.13, time = 4.5, speed = 0.8, curve = 0.4, tell = 0.6 },
                { kind = "dive", tell = 0.6, burst = 16 },
                { kind = "ring", n = 18, tell = 0.8, speed = 0.85, volleys = 2, every = 0.6 } } },
            { above = 0.33, moves = {
                { kind = "rain", tell = 0.6, time = 4, every = 0.11, speed = 0.65, wave = { 34, 3.2 } },
                { kind = "shells", n = 4, spread = 0.38, tell = 0.6, volleys = 2, every = 1.2, speed = 0.7, split = 0.85, into = 12, intoSpeed = 0.85 },
                { kind = "dive", tell = 0.5, burst = 18 } } },
            { above = 0, moves = {
                { kind = "flower", arms = 8, layers = 3, curve = 1.0, tell = 0.5, volleys = 3, every = 0.85, speed = 0.85 },
                { kind = "pollen", n = 22, tell = 0.6, speed = 1.0, stop = 0.5, wait = 1.0, go = 1.1 },
                { kind = "vortex", arms = 3, spin = -1.3, every = 0.12, time = 4, speed = 0.85, curve = -0.45, tell = 0.5 },
                { kind = "dive", tell = 0.45, burst = 20 } } },
        },
    },
}

-- The kinds that fire as a stream for `time` s (the rest fire volleys).
local STREAMED = { spiral = true, vortex = true, stream = true, rain = true }

-- The boss for a depth (1-3).
-- A boss's name (lang/en.lua "boss.<kind>.name").
function Boss.name(kind) return Lang.t("boss." .. kind .. ".name") end

function Boss.forDepth(depth)
    return Boss.ORDER[math.max(1, math.min(#Boss.ORDER, depth))]
end

-- The bosses that led each depth before today's: a profile that beat one
-- keeps that depth's credit. Giving a depth a new boss, add the old id here.
Boss.RETIRED = { { "bloom" }, { "shellwarden" }, { "tidemother" } }   -- by depth

-- Values given by depth (1-3), keyed by the id of the boss that leads each
-- depth today: for whatever is drawn or kept by a boss's id (main.lua's shot
-- tints), so a renamed boss cannot lose it.
function Boss.byDepth(list)
    local out = {}
    for depth, v in ipairs(list) do out[Boss.forDepth(depth)] = v end
    return out
end

-- Whether profile p (save.lua: p.beat, by boss id) has beaten the boss of
-- depth (1-3). Unlocks and milestones ask this, never a boss by its id.
function Boss.beaten(p, depth)
    local beat = (p and p.beat) or {}
    if (beat[Boss.forDepth(depth)] or 0) >= 1 then return true end
    for _, id in ipairs(Boss.RETIRED[depth] or {}) do
        if (beat[id] or 0) >= 1 then return true end
    end
    return false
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

-- The gulper rework (gulper.lua; the owner's pick, 2026-12-02): on, the eel
-- boss is built by gulper.lua. It keeps the eel's name and kind, so its
-- sounds, hazards, light, music, records and achievements are the eel's.
-- Shipped (the owner, 2026-12-06: "Ship the Gulper and Dread rework"): on.
-- Off brings back the old eel.lua, kept dormant for the lab, its tests and
-- the dev key F12 (ui_dev.lua).
Boss.GULPER = true
-- The Dread Squid's rework (dreadsquid.lua; the owner's picks, 2026-12-02:
-- the final boss in three acts), the same way: on, the squid boss is built
-- by dreadsquid.lua, keeping the squid's name and kind. Shipped, on; off,
-- the old squid.lua.
Boss.DREAD = true

-- A new boss of kind entering from above the world (game.lua's world table).
function Boss.new(kind, world)
    local def = assert(Boss.DEFS[kind], "unknown boss " .. tostring(kind))
    if def.rig then
        local mod = (def.rig == "eel" and Boss.GULPER) and "gulper" or ((def.rig == "squid" and Boss.DREAD) and "dreadsquid") or def.rig
        return require(mod).new(kind, def, world)
    end
    local k = world.scale or 1
    local S = Boss.SCALE * k
    local targetY = world.top + 56 + def.pivot[2] * S
    local b = { kind = kind, def = def, k = k, S = S, t = 0, sway = 0, cx = world.w / 2,
        cy = -def.frameH * S, targetY = targetY,
        entering = Boss.ENTER_TIME, parts = {}, list = {},
        move = 1, moveT = 0, phase = 1, fired = 0, spin = 0, wallX = world.w / 2, wallDir = 1,
        homeX = world.w / 2, homeY = targetY, roamT = 0, anchor = 1 }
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
    if b.rig then return b.rig.box(b, part) end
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
    if b.rig then return b.rig.shielded(b, part) end
    if b.entering > 0 then return true end
    return part.core and Boss.guardsAlive(b)
end

function Boss.alive(b)
    return not b.parts.core.dead
end

-- The part a box overlaps, armour and guards before the core (they sit over
-- it), or nil. who: "bite" for a bite (a rigged boss may answer it apart:
-- the jellyfish's lashing tips, jelly.lua).
function Boss.hitTest(b, x, y, w, h, who)
    if b.rig then return b.rig.hitTest(b, x, y, w, h, who) end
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

-- Whether touching the box hurts the creature (a rigged boss decides: a
-- whip's root is a safe pocket; the old bosses hurt wherever they are).
-- A close dodge (the owner, 2026-12-01): a dash through a rigged boss's
-- strike as it lands (what: Boss.hurts's answer, a strike the boss lists in
-- DODGEABLE) opens its core for a moment, once a move. True when it did.
function Boss.closeDodge(b, what)
    local rig = b.rig
    if not (rig and rig.DODGEABLE and rig.DODGEABLE[what]) then return false end
    local key = b.move or what
    if b.dodged == key then return false end
    b.dodged = key
    b.open = math.max(b.open or 0, (rig.T and rig.T.dodgeOpen) or 1.0)
    b.dodges = (b.dodges or 0) + 1
    return true
end

-- Whether a box touching boss b is hurt; a rigged boss also says by what
-- (its own, then the marks it has laid: bosskit.lua).
function Boss.hurts(b, x, y, w, h)
    if b.rig then
        local hit, what = b.rig.hurts(b, x, y, w, h)
        if hit then return hit, what end
        return require("bosskit").hurts(b, x, y, w, h)
    end
    return Boss.hitTest(b, x, y, w, h) ~= nil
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

-- Damage a part. Returns "blocked", "hit", "armor" (a rigged boss's armor
-- took it all: bosskit.lua), "part" (it broke) or "dead" (the core broke:
-- the boss is beaten). quiet: no hit flash (venom eating at it). shred: the
-- hit counts that many times over against the armor (a dash bite's:
-- bosskit.lua Kit.absorb).
function Boss.damage(b, part, amount, quiet, shred)
    if part.dead then return "blocked" end
    if Boss.shielded(b, part) then return "blocked" end
    if b.rig and b.rig.damageMul then amount = amount * b.rig.damageMul(b, part) end   -- (a limp whip, double)
    if b.rig and part.core then
        amount = require("bosskit").absorb(b, amount, shred)
        if amount <= 1e-9 then
            if not quiet then part.flash = 0.05 end
            return "armor"
        end
    end
    part.hp = part.hp - amount
    if not quiet then part.flash = 0.08 end
    if part.hp > 1e-9 then return "hit" end
    part.hp, part.dead, part.tell = 0, true, false
    return part.core and "dead" or "part"
end

-- Shots -------------------------------------------------------------------------
-- ctx: { px, py (the creature's centre), world, pelletSpeed, live (enemy
--        shots in the water), fire(x, y, angle, speed, pat),
--        emit(kind, x, y, extra) }
-- A shot's pat (its pattern's behaviour, moved by Boss.moveShot):
--   turn   rad/s it curves
--   stop   s to brake to a stop; wait: s until it turns on the creature and
--          flies at go px/s
--   wave   { px, rad/s }: it weaves across its line
--   split  { t, n, speed }: at t s it bursts into a ring of n
--   big    a heavy orb (drawn and sized larger)
--   tint   its boss (main.lua colours it)

local function partCentre(b, part)
    local x, y, w, h = Boss.box(b, part)
    return x + w / 2, y + h
end

local function aimAt(x, y, ctx)
    return math.atan2(ctx.py - y, ctx.px - x)
end

local function shoot(b, ctx, x, y, ang, speed, pat)
    pat = pat or {}
    pat.tint = b.kind
    ctx.fire(x, y, ang, speed, pat)
end

local function fan(b, ctx, x, y, n, spread, speed, curve)
    local base = aimAt(x, y, ctx)
    for k = 1, n do
        shoot(b, ctx, x, y, base + (k - (n + 1) / 2) * spread, speed, curve and { turn = curve } or nil)
    end
end

local function ring(b, ctx, x, y, n, speed, phase, pat)
    for k = 0, n - 1 do
        local p
        if pat then
            p = {}
            for key, v in pairs(pat) do p[key] = v end
        end
        shoot(b, ctx, x, y, (phase or 0) + k / n * 2 * math.pi, speed, p)
    end
end

-- A horizontal wall of shots across the world with one gap at gapX.
local function wall(b, ctx, y, gapX, gap, speed)
    local w = ctx.world.w
    for x = 18, w - 18, 34 do
        if math.abs(x - gapX) > gap / 2 then shoot(b, ctx, x, y, math.pi / 2, speed) end
    end
end

-- One volley (or one step of a stream) of a pattern from (x, y). i: which
-- volley or step; t: s since it began firing.
local function fire(b, m, ctx, x, y, i, t)
    local v = ctx.pelletSpeed * (m.speed or 1)
    local kind = m.kind
    ctx.move = kind                  -- its shots carry it (the cause of death)
    if kind == "fan" then
        fan(b, ctx, x, y, m.n, m.spread, v)
    elseif kind == "petals" then
        fan(b, ctx, x, y, m.n, m.spread, v, m.curve)
    elseif kind == "ring" then
        ring(b, ctx, x, y, m.n, v, b.t * 0.7)
    elseif kind == "flower" then
        for L = 1, m.layers do
            local dir = (L % 2 == 1) and 1 or -1
            ring(b, ctx, x, y, m.arms, v * (1 - 0.14 * (L - 1)), b.t * 0.5 + L * math.pi / m.arms + i * 0.3,
                { turn = (m.curve or 0) * dir })
        end
    elseif kind == "pollen" then
        ring(b, ctx, x, y, m.n, v, b.t * 0.9 + i * 0.4,
            { stop = m.stop, wait = m.wait, go = ctx.pelletSpeed * (m.go or 1) })
    elseif kind == "shells" then
        local base = aimAt(x, y, ctx)
        for k = 1, m.n do
            shoot(b, ctx, x, y, base + (k - (m.n + 1) / 2) * m.spread, v,
                { big = true, split = { t = m.split, n = m.into, speed = ctx.pelletSpeed * (m.intoSpeed or 1) } })
        end
    elseif kind == "wall" then
        -- The gap opens beside the creature, wherever a charge or a dodge
        -- left it: `shift` px (110) to one side, the other side each volley.
        -- It always has to shift, and always can.
        b.wallDir = -b.wallDir
        b.wallX = math.max(120, math.min(ctx.world.w - 120, ctx.px + b.wallDir * (m.shift or 110)))
        wall(b, ctx, y, b.wallX, m.gap, v)
    elseif kind == "spiral" then
        b.spin = b.spin + m.spin * m.every
        ring(b, ctx, x, y, m.arms, v, b.spin, m.curve and m.curve ~= 0 and { turn = m.curve } or nil)
    elseif kind == "vortex" then
        b.spin = b.spin + m.spin * m.every
        ring(b, ctx, x, y, m.arms, v, b.spin, m.curve ~= 0 and { turn = m.curve } or nil)
        ring(b, ctx, x, y, m.arms, v, -b.spin + math.pi / m.arms, m.curve ~= 0 and { turn = -m.curve } or nil)
    elseif kind == "stream" then
        local sway = (m.sweep or 0) * math.sin(t * 9)
        shoot(b, ctx, x, y, aimAt(x, y, ctx) + sway, v)
    elseif kind == "rain" then
        -- Across the water from the top, in a scattered but even order.
        local w = ctx.world.w
        local sx = 30 + ((i * 0.618034) % 1) * (w - 60)
        shoot(b, ctx, sx, ctx.world.top + 4, math.pi / 2, v, { wave = { m.wave[1], m.wave[2] } })
    end
end

-- Move a pattern shot one tick: its curve, its brake and turn, its weave.
-- Returns true when it bursts (its children fired through fire(x, y, a, v)).
function Boss.moveShot(s, dt, px, py, fireFn)
    local p = s.pat
    p.t = (p.t or 0) + dt
    local vx, vy = s.vx or 0, s.vy or 0
    local speed = math.sqrt(vx * vx + vy * vy)
    if speed > 1e-6 then p.ang = math.atan2(vy, vx) end
    local ang = p.ang or math.pi / 2
    if p.wait and not p.waited then
        p.v0 = p.v0 or speed
        if p.t < p.wait then
            speed = p.v0 * math.max(0, 1 - p.t / p.stop)
        else
            p.waited = true
            local cx, cy = s.x + s.w / 2, s.y + s.h / 2
            ang = math.atan2(py - cy, px - cx)
            speed = p.go
        end
    elseif p.turn then
        ang = ang + p.turn * dt
    end
    p.ang = ang
    s.vx, s.vy = math.cos(ang) * speed, math.sin(ang) * speed
    if p.wave then
        local amp, freq = p.wave[1], p.wave[2]
        local off = amp * freq * math.cos(p.t * freq) * dt
        s.x = s.x - math.sin(ang) * off
        s.y = s.y + math.cos(ang) * off
    end
    if p.split and p.t >= p.split.t then
        local cx, cy = s.x + s.w / 2, s.y + s.h / 2
        local n = p.split.n
        for k = 0, n - 1 do
            fireFn(cx, cy, ang + k / n * 2 * math.pi, p.split.speed, { tint = p.tint })
        end
        return true
    end
    return false
end

-- Motion ----------------------------------------------------------------------

local function margin(b)
    return b.def.frameW * b.S / 2 + 8
end

local function clampX(b, ctx, x)
    local m = margin(b)
    return math.max(m, math.min(ctx.world.w - m, x))
end

local function ease(u)
    u = math.max(0, math.min(1, u))
    return u * u * (3 - 2 * u)
end

-- Where it hovers: roaming between its anchors, or orbiting.
local function roam(b, dt, ctx)
    local R = b.def.roam
    local w = ctx.world.w
    if not R then
        b.homeX = w / 2 + math.sin(b.sway * 0.4) * w * 0.18
        return
    end
    if R.orbit then
        b.homeX = w / 2 + math.sin(b.sway * R.rate) * w * R.rx
        b.homeY = b.targetY + math.sin(b.sway * R.rate * 2) * R.ry * b.k
        return
    end
    b.roamT = b.roamT + dt
    if b.glide then
        local G = b.glide
        G.t = G.t + dt
        local e = ease(G.t / G.dur)
        b.homeX = G.x0 + (G.x1 - G.x0) * e
        b.homeY = G.y0 + (G.y1 - G.y0) * e
        if G.t >= G.dur then b.glide = nil end
    elseif b.roamT >= R.every then
        b.roamT = 0
        b.anchor = b.anchor % #R.anchors + 1
        local a = R.anchors[b.anchor]
        b.glide = { t = 0, dur = R.glide or 1.2, x0 = b.homeX, y0 = b.homeY,
            x1 = w * a[1], y1 = b.targetY + a[2] * b.k }
    end
end

-- A charge or a dive in progress (the core's move): sets the boss's place.
-- Returns true while it runs.
local function updateLunge(b, dt, ctx)
    local L = b.lunge
    if not L then return false end
    L.t = L.t + dt
    if L.kind == "charge" then
        if L.stage == "tell" then
            b.cx, b.cy = L.x0, L.y0
            if L.t >= L.tell then
                L.stage, L.t = "go", 0
                L.dur = math.max(0.25, math.sqrt((L.x1 - L.x0) ^ 2 + (L.y1 - L.y0) ^ 2) / L.speed)
                ctx.emit("bosscharge", b.cx, b.cy)
            end
        elseif L.stage == "go" then
            local u = math.min(1, L.t / L.dur)
            local e = u * u                        -- gathering speed down the lane
            b.cx, b.cy = L.x0 + (L.x1 - L.x0) * e, L.y0 + (L.y1 - L.y0) * e
            if u >= 1 then
                b.lane = nil
                L.stage, L.t = "back", 0
                local x, y = partCentre(b, b.parts.core)
                ctx.move = L.kind
                ring(b, ctx, x, y, L.burst, ctx.pelletSpeed * 0.8, b.t)
                ctx.emit("bossslam", b.cx, b.cy)
            end
        else
            local e = ease(L.t / 0.9)
            b.cx, b.cy = L.x1 + (b.homeX - L.x1) * e, L.y1 + (b.homeY - L.y1) * e
            if L.t >= 0.9 then b.lunge = nil end
        end
    else -- dive
        local hidden = -b.def.frameH * b.S
        if L.stage == "tell" then
            if L.t >= L.tell then L.stage, L.t = "sink", 0 end
        elseif L.stage == "sink" then
            local e = ease(L.t / 0.7)
            b.cy = L.y0 + (hidden - L.y0) * e
            if L.t >= 0.7 then
                L.stage, L.t = "cross", 0
                -- Rise on the other side of the creature.
                local w = ctx.world.w
                b.homeX = clampX(b, ctx, (ctx.px < w / 2) and (ctx.px + w * 0.3) or (ctx.px - w * 0.3))
                b.cx = b.homeX
            end
        elseif L.stage == "cross" then
            b.cy = hidden
            if L.t >= 0.35 then L.stage, L.t = "rise", 0 end
        else
            local e = ease(L.t / 0.8)
            b.cy = hidden + (b.homeY - hidden) * e
            if L.t >= 0.8 then
                b.lunge = nil
                local x, y = partCentre(b, b.parts.core)
                ctx.move = L.kind
                ring(b, ctx, x, y, L.burst, ctx.pelletSpeed * 0.75, b.t)
                ctx.emit("bossslam", b.cx, b.cy)
            end
        end
    end
    return true
end

-- The core's moves --------------------------------------------------------------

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

-- Run a pattern from (x, y) at t s into its firing (after its tell).
-- Returns true when it has finished.
local function runPattern(b, m, ctx, x, y, t, state)
    if STREAMED[m.kind] then
        local every = m.rate or m.every          -- a guard's `every` is its cycle; its stream's step is `rate`
        local due = math.floor(t / every)
        while state.fired < due do
            state.fired = state.fired + 1
            fire(b, m, ctx, x, y, state.fired, t)
        end
        return t >= m.time
    end
    local volleys, every = m.volleys or 1, m.every or 0
    local due = math.min(volleys, math.floor(t / math.max(every, 1e-6)) + 1)
    while state.fired < due do
        state.fired = state.fired + 1
        fire(b, m, ctx, x, y, state.fired, t)
    end
    return state.fired >= volleys and t >= (volleys - 1) * every + 0.6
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
    if m.kind == "charge" or m.kind == "dive" then
        if b.moveT == 0 then
            local lunge = { kind = m.kind, t = 0, stage = "tell", tell = m.tell, burst = m.burst,
                x0 = b.cx, y0 = b.cy, speed = m.speed }
            if m.kind == "charge" then
                -- The lane: at where the creature is now, the boss's body kept
                -- in the water.
                local W = ctx.world
                lunge.x1 = clampX(b, ctx, ctx.px)
                lunge.y1 = math.min(ctx.py, W.zoneBottom - b.def.frameH * b.S * 0.4)
                lunge.y1 = math.max(lunge.y1, b.cy)
                b.lane = { x0 = b.cx, y0 = b.cy, x1 = lunge.x1, y1 = lunge.y1, w = b.def.frameW * b.S * 0.6 }
            end
            b.lunge = lunge
            ctx.emit("bosstell", x, y, { part = "core", lunge = m.kind })
        end
        b.moveT = b.moveT + dt
        core.tell = b.lunge ~= nil and b.lunge.stage == "tell"
        if not b.lunge then nextMove(b, moves) end
        return
    end
    b.moveT = b.moveT + dt
    local t = b.moveT - (m.tell or 0)
    core.tell = t < 0
    if t >= 0 then
        b.coreFire = b.coreFire or {}
        b.coreFire.fired = b.fired
        local done = runPattern(b, m, ctx, x, y, t, b.coreFire)
        b.fired = b.coreFire.fired
        if done then nextMove(b, moves) end
    end
end

function Boss.update(b, dt, ctx)
    if b.rig then
        require("bosskit").update(b, dt, ctx)             -- armor, marks, summons (bosskit.lua)
        return b.rig.update(b, dt, ctx)
    end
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
    b.sway = b.sway + dt
    -- Where it swims: a charge or dive in progress, or roaming with a sway.
    if not updateLunge(b, dt, ctx) then
        roam(b, dt, ctx)
        b.cx = clampX(b, ctx, b.homeX + math.sin(b.sway * 0.9) * 8 * b.k)
        b.cy = b.homeY + math.sin(b.sway * 0.9) * 6
    end

    for _, p in ipairs(b.list) do
        local a = p.attack
        if a and not p.dead then
            if p.firing then
                -- A streamed or volleyed attack under way.
                p.firing.t = p.firing.t + dt
                local x, y = partCentre(b, p)
                if runPattern(b, a, ctx, x, y, p.firing.t, p.firing) then p.firing = nil end
            end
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
                p.firing = { t = 0, fired = 0 }
                if runPattern(b, a, ctx, x, y, 0, p.firing) then p.firing = nil end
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
