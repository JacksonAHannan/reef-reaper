-- Reef Reaper -- the boss trophies' rules (W60; trophies.lua holds the list
-- and the numbers that deepen). Pure Lua: no LOVE calls. Hooks from
-- game.lua (a hit on you, a graze, a dash, a dash bite on a fish or a boss
-- part, a parry, a slip, the stats, the aim), cardfx.lua (each tick, a
-- kill), traits.lua (your damage, a wave's start) and
-- the tells (swarm.lua, attackers.lua, champions.lua, bosskit.lua).
--
-- Shared rules (the proposal's 3.1):
--   * "A fish or boss part": fish in state.aliens and the nearest boss part
--     that can be hit (Boss.nearestVulnerable), through the game's own hit
--     (a part: game.lua hitBoss, its "hits on" payoffs). An area hits every
--     fish in it and one part, the nearest.
--   * No paralysis, ink, turn, slow, shove, execute or pull.
--   * "Your damage": stats.damage x Traits.damageMul. "Your attacks": the
--     creature's own attack (the spit, the snap, the Jaw, the glow).
--   * "A dash bite": the dash's own bite (game.lua dashBite on a fish,
--     biteBoss "dash" on a part); one dash counts once, however many fish it
--     bites. The Tiger's snap is its attack, not a bite.
--   * One cue each (a "trophy" event, the HUD's cue row, a mark drawn on a
--     target: fx_player.lua fx.drawTrophyMarks); no globs, rings or pools.
-- Every number is an Estimate.

local TrophyFx = {}

local function T() return require("trophies") end
local function api() return require("traits").api() end
local function num(state, id) return T().num(state, id) end

-- The fixed numbers (the deepening one is trophies.lua's n).
TrophyFx.N = {
    barbAt = 3, barbMul = 1.6,                       -- Nematocyst Barb: the stacks before the bite; its x (the proposal's cut, W60's boss step: the Tiger 27% faster than the median at 2x)
    barbKill = 3,                                    -- (W65: a fish at 3 stacks around a bite's kill takes this x your damage, a bite's)
    fringeR = 220, fringeGap = 0.5,                  -- Charged Fringe: reach, s between zaps
    glassEvery = 1,                                  -- Clear Mesoglea: s between its windows
    polyp = 0.04,                                    -- Polyp Bud: of the most health, a graze, parry or slip (W73: was 2 points)
    flareBites = 3, flareWindow = 3, flareTime = 4, flareRegrow = 1 / 0.77,   -- Flaring Rhopalia
    stomachEach = 0.03, stomachTime = 8,             -- Distending Stomach: a shot's damage, s it lasts
    gulletBelow = 0.25, gulletSafe = 1.5,            -- Elastic Gullet: the share of the most health it keeps you over (W70: was 25 points); s untouchable
    hingeTime = 1, hingeSwim = 0.6, hingeFar = 1.4,  -- Loose Hinge: s at speed, of top speed, the dash's length (and time)
    lureTime = 4,                                    -- Caudal Lure: s
    eyeEvery = 6,                                    -- Deep Eye: s between fixes
    beltEach = 0.04,                                 -- Photophore Belt: damage a lit one
    linePay = 2,                                     -- Lateral Line: a graze's pay
    armsEvery = 8, armsKill = true,                  -- Embracing Arms: dash bites; its fish die outright (W65; false: a bite's damage)
    jetSafe = 1,                                     -- Jet Funnel: s untouchable
}
local N = TrophyFx.N

-- The creature's own attack (credit sources: game.lua): its spit, snap,
-- Jaw and glow, and a shot type in the spit's place, credited to its card
-- (shots.lua; the Anglerfish's glow in a Spine card's shape credits it too).
TrophyFx.ATTACK = { spit = true, burst = true, jaw = true, aura = true }
function TrophyFx.isAttack(src)
    return TrophyFx.ATTACK[src or ""] or require("shots").SHOTS[src or ""] or false
end

local function has(state, id) return state.trophies ~= nil and (state.trophies[id] or 0) > 0 end
TrophyFx.has = has

-- The run's trophy clocks and counters.
local function S(state)
    local s = state.trophyfx
    if not s then
        s = { clock = 0, bites = {}, procs = {} }
        state.trophyfx = s
    end
    return s
end
TrophyFx.state = S

local function now(state) return S(state).clock end

-- A proc counted (the pace log's per-wave procs; the lab).
local function proc(state, id)
    local s = S(state)
    s.procs[id] = (s.procs[id] or 0) + 1
    local run = state.run
    if run then
        run.trophyProcs = run.trophyProcs or {}
        run.trophyProcs[id] = (run.trophyProcs[id] or 0) + 1
    end
end
TrophyFx.proc = proc

local function cue(state, kind, x, y, extra)
    extra = extra or {}
    extra.cue = kind
    api().emit(state, "trophy", x, y, extra)
end

-- A wave or a boss fight (each counts once: "a boss fight counts as a wave").
local function waveKey(state) return (state.wave or 0) * 2 + (state.boss and 1 or 0) end
local function perWave(state)
    local s = S(state)
    local k = waveKey(state)
    if s.waveKey ~= k then
        s.waveKey, s.healed, s.gulletUsed = k, 0, false
    end
    return s
end

local function damage(state) return state.stats.damage * require("traits").damageMul(state) end

-- The nearest fish or boss part within r of (x, y) (a part as the cards'
-- target: game.lua partTarget), or nil.
function TrophyFx.nearest(state, x, y, r)
    local A = api()
    local best = A.nearestFish(state, x, y, r)
    local bd = best and ((best.cx - x) ^ 2 + (best.cy - y) ^ 2) or r * r
    local b = state.boss
    if b and (b.entering or 0) <= 0 then
        local Boss = require("boss")
        local part = Boss.nearestVulnerable(b, x, y, r)
        if part then
            local t = require("game").partTarget(b, part)
            local d = (t.cx - x) ^ 2 + (t.cy - y) ^ 2
            if not best or d < bd then best = t end
        end
    end
    return best
end

-- Hit a fish or part for amount, credited "trophy".
local function strike(state, o, amount)
    if not o or o.dead then return end
    local prev = state.dmgSrc
    state.dmgSrc = "trophy"
    api().damageFish(state, o, amount)
    state.dmgSrc = prev
end

-- ---------------------------------------------------------------------------
-- Stats and multipliers

-- Stat modifiers (game.lua upgradeMods): the Cranial Plate's chitin.
function TrophyFx.mods(state)
    local out = {}
    if has(state, "plate") then out[#out + 1] = { stat = "chitinMax", add = num(state, "plate") } end
    return out
end

-- Your damage (traits.lua damageMul): the flare, the stomach, the belt.
function TrophyFx.damageMul(state)
    local s = state.trophyfx
    if not (s and state.trophies) then return 1 end
    local m = 1
    if has(state, "rhopalia") and (s.flareT or 0) > 0 then m = m * (1 + num(state, "rhopalia")) end
    if has(state, "stomach") and (s.stomach or 0) > 0 then m = m * (1 + N.stomachEach * s.stomach) end
    if has(state, "belt") and (s.lit or 0) > 0 then m = m * (1 + N.beltEach * s.lit) end
    return m
end

-- A hit of src on fish or part a (game.lua damageAlien, hitBoss): the eye's
-- target, the lured one (your attacks only).
function TrophyFx.hitMul(state, a, src)
    local s = state.trophyfx
    if not (s and state.trophies and a) then return 1 end
    local m = 1
    if s.eye == a and has(state, "eye") then m = m * (1 + num(state, "eye")) end
    if s.lure and s.lure.target == a and TrophyFx.isAttack(src) and has(state, "lure") then
        m = m * (1 + num(state, "lure"))
    end
    return m
end

-- The dash's regrowth (game.lua regrowDashes): faster while flared.
function TrophyFx.regrowMul(state)
    local s = state.trophyfx
    if s and (s.flareT or 0) > 0 and has(state, "rhopalia") then return N.flareRegrow end
    return 1
end

-- The Cranial Plate, as a wave or a boss fight begins: as much broken
-- chitin mends as the plate adds (W70: chitin no longer regrows, so its
-- quicker regrowth became this).
function TrophyFx.waveMend(state)
    if not has(state, "plate") then return end
    if require("health").mend(state, num(state, "plate")) > 0 then proc(state, "plate") end
end

-- Tells (Lateral Line): a wind-up's or a tell's length.
function TrophyFx.tellMul(state)
    if state and has(state, "line") then return 1 + num(state, "line") end
    return 1
end
-- A graze's pay (game.lua Game.grazed).
function TrophyFx.grazePay(state)
    return has(state, "line") and N.linePay or 1
end

-- ---------------------------------------------------------------------------
-- Dashes and bites

-- A dash began (game.lua startDash, at its end): the glassy window, the
-- hinge's long dash, this dash's own record.
function TrophyFx.onDash(state)
    if not state.trophies then return end
    local p, s = state.player, S(state)
    p.trophyDash = {}
    p.glassFor = nil
    if has(state, "mesoglea") and now(state) - (s.glassAt or -1e9) >= N.glassEvery - 1e-9 then
        local extra = num(state, "mesoglea")
        s.glassAt = now(state)
        p.dashSafe = p.dashSafe + extra
        p.glassFor = extra
        proc(state, "mesoglea")
    end
    if has(state, "hinge") then
        if s.hingeReady then
            -- 40% further at the same speed, so 40% longer (and untouchable
            -- that much longer, as a dash is): the proposal's G3.
            local DASH = require("game").DASH_TIME
            s.hingeReady = false
            p.dashDist = p.dashDist * N.hingeFar
            p.dashTimer = p.dashTimer * N.hingeFar
            p.dashLen = (p.dashLen or DASH) * N.hingeFar
            p.dashSafe = p.dashSafe + (N.hingeFar - 1) * DASH
            p.trophyDash.hinge = true
            proc(state, "hinge")
        end
        s.hingeT = 0
    end
end

-- Whether the creature is in its glassy window (Clear Mesoglea): the extra
-- untouchable time after its dash, the dash itself done.
function TrophyFx.glassy(state)
    local p = state.player
    return p ~= nil and p.glassFor ~= nil and p.dashTimer <= 0 and p.dashSafe > 0 and p.dashSafe <= p.glassFor + 1e-9
end

-- A dash bite on fish or part a, before its damage: what it multiplies the
-- bite by. Nematocyst Barb bites harder on a target already at its stacks, then
-- poisons it; the gullet's and the hinge's bites; the lure hangs on it; the
-- dash's first bite counts toward the flare and the arms.
-- kills: the bite kills fish a outright (W65; game.lua dashBite): the
-- barb's venom and the lure go to the fish around it (cardfx.lua
-- CardFx.biteTargets), and the gullet's bite waits for one that does not
-- kill (a champion or a boss part).
function TrophyFx.bite(state, a, kills)
    if not (state.trophies and a and next(state.trophies)) then return 1 end
    local p, s = state.player, S(state)
    local d = p and p.trophyDash
    if p and not d then d = {}; p.trophyDash = d end
    local m = 1
    if has(state, "barb") then
        local stacks = math.floor(num(state, "barb") + 0.5)
        if kills then
            -- Around a kill: a fish already at 3 stacks takes a bite's damage
            -- (barbKill x yours), then every one there gains the stacks.
            local hit = false
            for _, o in ipairs(require("cardfx").biteTargets(state, a, true)) do
                if (o.venom or 0) > 0 and (o.venomStacks or 0) >= N.barbAt then
                    strike(state, o, damage(state) * N.barbKill)
                    hit = true
                end
                if not o.dead then require("marks").poison(state, o, stacks) end
            end
            if hit then proc(state, "barb"); cue(state, "barb", a.cx, a.cy) end
        else
            if (a.venom or 0) > 0 and (a.venomStacks or 0) >= N.barbAt then
                m = m * N.barbMul
                proc(state, "barb")
                cue(state, "barb", a.cx, a.cy)
            end
            require("marks").poison(state, a, stacks)
        end
    end
    if has(state, "gullet") and not kills and (s.gulletReady or (d and d.gullet)) then
        if d then d.gullet = true end
        s.gulletReady = false
        m = m * num(state, "gullet")
    end
    if d and d.hinge and has(state, "hinge") then m = m * num(state, "hinge") end
    if has(state, "lure") then
        local o = a
        if kills then o = api().nearestFish(state, a.cx, a.cy, require("cardfx").SPREAD, { [a] = true }) end
        if o then
            s.lure = { target = o, t = N.lureTime }
            proc(state, "lure")
        end
    end
    if d and not d.counted then
        d.counted = true
        TrophyFx.dashBit(state, a)
    end
    return m
end

-- A dash that bit (once a dash): the flare's count, the arms' count.
function TrophyFx.dashBit(state, a)
    local s = S(state)
    local t = now(state)
    if has(state, "rhopalia") and (s.flareT or 0) <= 0 then
        local keep = {}
        for _, at in ipairs(s.bites) do if t - at <= N.flareWindow then keep[#keep + 1] = at end end
        keep[#keep + 1] = t
        s.bites = keep
        if #keep >= N.flareBites then
            s.bites, s.flareT = {}, N.flareTime
            proc(state, "rhopalia")
            local x, y = api().playerCenter(state)
            cue(state, "flare", x, y)
        end
    end
    if has(state, "arms") then
        s.arms = (s.arms or 0) + 1
        if s.arms >= N.armsEvery then
            s.arms = 0
            local x, y = api().playerCenter(state)
            s.embrace = { x = x, y = y, skip = a }          -- (at the next tick: not inside the bite's own loop)
        end
    end
end

-- The eight arms close at (x, y): every fish within reach and one other
-- boss part are bitten (a dash bite's damage; its riders stay with the bite).
function TrophyFx.embrace(state, e)
    local Game = require("game")
    local r = num(state, "arms")
    local fishBite = damage(state) * Game.BITE_DAMAGE
    local list = {}
    for _, o in ipairs(state.aliens) do
        if o ~= e.skip and not o.dead and api().isSolid(o) and (o.cx - e.x) ^ 2 + (o.cy - e.y) ^ 2 <= r * r then
            list[#list + 1] = o
        end
    end
    -- (W65: a bite kills any fish outright; the arms' too, a champion aside.)
    for _, o in ipairs(list) do
        if N.armsKill and Game.biteKills(o) then strike(state, o, o.hp * 100 + 1)
        else strike(state, o, fishBite) end
    end
    local b = state.boss
    if b and (b.entering or 0) <= 0 then
        local Boss = require("boss")
        local best, bd = nil, r * r
        for _, part in ipairs(b.list) do
            if not part.dead and not Boss.shielded(b, part) and part ~= e.skip then
                local t = Game.partTarget(b, part)
                local d = (t.cx - e.x) ^ 2 + (t.cy - e.y) ^ 2
                if d <= bd then best, bd = t, d end
            end
        end
        if best then strike(state, best, damage(state) * Game.BOSS.BITE_DAMAGE) end
    end
    proc(state, "arms")
    cue(state, "arms", e.x, e.y, { radius = r })
end

-- A parry (game.lua dashBite: a bite on a striking limb).
function TrophyFx.parry(state)
    if has(state, "polyp") then TrophyFx.polyp(state) end
end

-- Each tick while dashing (game.lua stepWorld): the shots the dash passes
-- through. A slip (once a dash) feeds the Polyp Bud; the Distending Stomach
-- swallows each (not a heavy orb; the Deepshell's own swallow takes them
-- first: TrophyFx.onSwallow).
function TrophyFx.dashPass(state)
    if not state.trophies then return end
    local p = state.player
    local stomach, polyp = has(state, "stomach") and not state.absorbs, has(state, "polyp")
    if not (stomach or polyp) then return end
    local d = p.trophyDash or {}
    p.trophyDash = d
    local bullets = state.bullets
    for i = #bullets, 1, -1 do
        local b = bullets[i]
        if b.owner == "alien" and not (b.pat and b.pat.big)
           and b.x < p.x + p.w and b.x + b.w > p.x and b.y < p.y + p.h and b.y + b.h > p.y then
            if polyp and not d.slipped then d.slipped = true; TrophyFx.polyp(state) end
            if stomach then
                table.remove(bullets, i)
                TrophyFx.swallow(state)
            end
        end
    end
end

-- A shot swallowed by the dash (the stomach's, or the Deepshell's own:
-- game.lua's swallow, which also counts as the dash's slip).
function TrophyFx.swallow(state)
    if not has(state, "stomach") then return end
    local s = S(state)
    local most = math.floor(num(state, "stomach") / (N.stomachEach * 100) + 0.5)
    s.stomach = math.min(most, (s.stomach or 0) + 1)
    s.stomachT = N.stomachTime
    proc(state, "stomach")
end
function TrophyFx.onSwallow(state)
    if not state.trophies then return end
    local p = state.player
    local d = p.trophyDash or {}
    p.trophyDash = d
    if has(state, "polyp") and not d.slipped then d.slipped = true; TrophyFx.polyp(state) end
    TrophyFx.swallow(state)
end

-- The Polyp Bud heals (at most its number, a share of the most health, a
-- wave or boss fight).
function TrophyFx.polyp(state)
    local s = perWave(state)
    local H = require("health")
    local room = H.of(state, num(state, "polyp")) - (s.healed or 0)
    if room <= 1e-9 then return end
    local healed = H.heal(state, math.min(H.of(state, N.polyp), room))
    s.healed = (s.healed or 0) + healed
    if healed > 0 then
        if state.run then state.run.healed = (state.run.healed or 0) + healed end
        proc(state, "polyp")
        local x, y = api().playerCenter(state)
        cue(state, "polyp", x, y)
    end
end

-- A whole dash back (the jet, the eye's kill): a refund the creature's
-- refundShare does not halve, since the text says "a dash back".
local function dashBack(state, x, y, quiet)
    local CardFx = require("cardfx")
    CardFx.refundDash(state, 1 / CardFx.refundShare(state), x, y, quiet)
    state.dashCooldown = require("game").nextDashRegen(state)
end

-- ---------------------------------------------------------------------------
-- Grazes and hits

-- A graze (game.lua Game.grazed: every one, paid or not).
function TrophyFx.onGraze(state, x, y)
    if not state.trophies then return end
    local s = S(state)
    if has(state, "fringe") and now(state) - (s.fringeAt or -1e9) >= N.fringeGap - 1e-9 then
        local px, py = api().playerCenter(state)
        local o = TrophyFx.nearest(state, px, py, N.fringeR)
        if o then
            s.fringeAt = now(state)
            local tx, ty = o.cx, o.cy
            strike(state, o, damage(state) * num(state, "fringe"))
            proc(state, "fringe")
            api().emit(state, "arc", px, py, { tx = tx, ty = ty })
        end
    end
    if has(state, "polyp") then TrophyFx.polyp(state) end
end

-- A hit about to land (game.lua hurtPlayer, before the chitin): the
-- Elastic Gullet, once a wave, makes one that would leave you under its
-- health miss. True when it did.
function TrophyFx.gullet(state, amount)
    if not has(state, "gullet") then return false end
    local s = perWave(state)
    if s.gulletUsed then return false end
    local hurt = ((state.spare or 0) > 0) and 0 or math.max(0, amount - (state.chitin or 0))
    if (state.hp or 0) - hurt >= N.gulletBelow * require("health").hpMax(state) then return false end
    s.gulletUsed, s.gulletReady = true, true
    local p = state.player
    p.invulnerable = math.max(p.invulnerable or 0, N.gulletSafe)
    proc(state, "gullet")
    local x, y = api().playerCenter(state)
    cue(state, "gullet", x, y)
    return true
end

-- A hit that landed (hurtPlayer, after the chitin and health took it):
-- soaked by the chitin (or a spare), hurt off the health, chitin0 the
-- chitin it had. The belt's lights go out by half; a broken chitin jets.
function TrophyFx.hurt(state, soaked, hurt, chitin0, spare)
    if not state.trophies then return end
    local s = S(state)
    if has(state, "belt") and (soaked + hurt) > 0 and (s.lit or 0) > 0 then
        s.lit = s.lit - math.ceil(s.lit / 2)
    end
    -- (The Jet Funnel: a hit that leaves no chitin, the last broken or none
    -- left; W73: a crack is any hit, so it keeps firing once the chitin is gone.)
    if has(state, "jet") and not spare and (soaked + hurt) > 0 and (state.chitin or 0) <= 1e-9
       and now(state) - (s.jetAt or -1e9) >= num(state, "jet") - 1e-9 and (state.hp or 0) > 0 then
        s.jetAt = now(state)
        local p = state.player
        local x, y = api().playerCenter(state)
        dashBack(state, x, y, true)
        p.invulnerable = math.max(p.invulnerable or 0, N.jetSafe)
        proc(state, "jet")
        cue(state, "jet", x, y)
    end
end

-- ---------------------------------------------------------------------------
-- Kills, the eye, each tick

-- A kill (cardfx.lua onKill; a boss's kills too: game.lua bossKills).
function TrophyFx.onKill(state, a)
    if not state.trophies then return end
    if has(state, "belt") then
        local s = S(state)
        s.lit = math.min(math.floor(num(state, "belt") + 0.5), (s.lit or 0) + 1)
    end
end

-- The toughest target in view: the boss part with the most health that can
-- be hit, else the fish with the most.
local function toughest(state)
    local b = state.boss
    if b and (b.entering or 0) <= 0 then
        local Boss = require("boss")
        local best
        for _, part in ipairs(b.list) do
            if not part.dead and not Boss.shielded(b, part) and (not best or part.hp > best.hp) then best = part end
        end
        if best then return require("game").partTarget(b, best) end
    end
    local W, best = state.world, nil
    for _, o in ipairs(state.aliens) do
        if not o.dead and api().isSolid(o) and o.hp > 1e-9 and o.cx and o.cx >= 0 and o.cx <= W.w
           and o.cy >= W.top and o.cy <= W.h and (not best or o.hp > best.hp) then best = o end
    end
    return best
end

-- Where the auto-aim looks (game.lua Game.autoAim): the eye's target, while
-- it lives in view; nil otherwise.
function TrophyFx.aim(state)
    local s = state.trophyfx
    local o = s and s.eye
    if not (o and has(state, "eye")) or o.dead then return nil end
    local W = state.world
    if not (o.cx and o.cx >= 0 and o.cx <= W.w and o.cy >= W.top and o.cy <= W.h) then return nil end
    if o.bossPart and o.cx then
        local b = state.boss
        if not (b and b.parts[o.id] == o) then return nil end
        local Boss = require("boss")
        if Boss.shielded(b, o) then return nil end
        local x, y, w, h = Boss.box(b, o)
        return x + w / 2, y + h / 2
    end
    return o.cx, o.cy
end

-- Each tick (cardfx.lua tick: in play and between).
function TrophyFx.tick(state, dt)
    if not (state.trophies and next(state.trophies)) then return end
    local s = S(state)
    s.clock = s.clock + dt
    if s.flareT and s.flareT > 0 then s.flareT = math.max(0, s.flareT - dt) end
    if s.stomachT and s.stomachT > 0 then
        s.stomachT = s.stomachT - dt
        if s.stomachT <= 0 then s.stomach, s.stomachT = 0, 0 end
    end
    if s.lure then
        s.lure.t = s.lure.t - dt
        if s.lure.t <= 0 or s.lure.target.dead then s.lure = nil end
    end
    if state.mode ~= "playing" then return end
    if s.embrace then
        local e = s.embrace
        s.embrace = nil
        TrophyFx.embrace(state, e)
    end
    local p = state.player
    if has(state, "hinge") and p and not s.hingeReady then
        if (p.dashTimer or 0) <= 0 and (p.swimSpeed or 0) >= N.hingeSwim * state.stats.moveSpeed then
            s.hingeT = (s.hingeT or 0) + dt
            if s.hingeT >= N.hingeTime then
                s.hingeReady = true
                local x, y = api().playerCenter(state)
                cue(state, "hinge", x, y - p.h / 2)
            end
        end
    end
    if has(state, "eye") then
        local o = s.eye
        if o and o.dead then                                  -- (it died, or the part broke: a dash back)
            s.eye = nil
            local x, y = api().playerCenter(state)
            dashBack(state, x, y)
            proc(state, "eye")
        elseif o and o.bossPart and not (state.boss and state.boss.parts[o.id] == o) then
            s.eye = nil                                       -- (its boss is gone)
        elseif o and not o.bossPart then
            local still = false
            for _, a in ipairs(state.aliens) do if a == o then still = true; break end end
            if not still then s.eye = nil end                 -- (it left)
        end
        s.eyeT = (s.eyeT or 0) - dt
        if s.eyeT <= 0 then                                   -- (every eyeEvery s; the first at once)
            s.eyeT = N.eyeEvery
            s.eye = toughest(state)
        end
    end
end

-- The HUD's cue row (ui_hud.lua): { id (the card whose icon), n (a count,
-- or nil), lit } for each trophy that keeps a count or a state.
function TrophyFx.cues(state)
    local out = {}
    if not (state and state.trophies and next(state.trophies)) then return out end
    local s = state.trophyfx or {}
    local function card(id) return "trophy:" .. id end
    if has(state, "rhopalia") then out[#out + 1] = { id = card("rhopalia"), lit = (s.flareT or 0) > 0 } end
    if has(state, "stomach") then out[#out + 1] = { id = card("stomach"), n = s.stomach or 0, lit = (s.stomach or 0) > 0 } end
    if has(state, "gullet") then
        local used = s.gulletUsed and s.waveKey == waveKey(state)
        out[#out + 1] = { id = card("gullet"), lit = not used or s.gulletReady }
    end
    if has(state, "hinge") then out[#out + 1] = { id = card("hinge"), lit = s.hingeReady or false } end
    if has(state, "belt") then out[#out + 1] = { id = card("belt"), n = s.lit or 0, lit = (s.lit or 0) > 0 } end
    if has(state, "arms") then out[#out + 1] = { id = card("arms"), n = s.arms or 0, lit = (s.arms or 0) >= N.armsEvery - 1 } end
    if has(state, "jet") then
        out[#out + 1] = { id = card("jet"), lit = now(state) - (s.jetAt or -1e9) >= num(state, "jet") - 1e-9 }
    end
    return out
end

-- A new run, or a run resumed: the clocks start over (the trophies stay).
function TrophyFx.reset(state)
    state.trophyfx = nil
end

return TrophyFx
