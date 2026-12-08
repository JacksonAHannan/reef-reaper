-- Bosses (Phase 4): one closes each depth; guards shield the core; every
-- attack is telegraphed; every creature's weapon can hurt it.
local Game = require("game")
local Boss = require("boss")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function repoRoot()
    local src = love.filesystem.getSource():gsub("[/\\]+$", "")
    return src:match("^(.*)[/\\][^/\\]+$") or "."
end

local function loadManifest()
    local chunk, err = loadfile(repoRoot() .. "/assets/sprites/manifest.lua")
    if not chunk then error(err, 0) end
    return chunk()
end

-- A run at wave n whose wave has just cleared and whose boss has arrived.
-- The part-built bosses (the rigged ones, jelly.lua, have their own tests:
-- tests/test_jelly.lua). The engine's tests here fight these at each depth.
local PART_ORDER = { "bloom", "shellwarden", "tidemother" }

local function bossAt(n, creature)
    local g = H.startAtWave(n)
    if creature then
        g.mode = "title"
        g:setCreature(creature)
        g:keypressed("return")
        g = (function() g.mode, g.wave, g.bullets = "draft", n - 1, {}
            g.levelsBanked, g.bossPickDue = 0, false
            g.draft = { kind = "trophy", offers = {} }
            g:draftSkip(); H.calmTide(g); return g end)()
    end
    g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
    g:update(DT, {})                          -- the wave ends
    g.waveTimer = 0
    g:update(DT, {})                          -- the boss arrives
    g.player.invulnerable = 999
    return g
end
local function atBoss(n, creature, realOrder)
    local saved = Boss.ORDER
    if not realOrder then Boss.ORDER = PART_ORDER end
    local ok, g = pcall(bossAt, n, creature)
    Boss.ORDER = saved                        -- (restored on any error too)
    if not ok then error(g, 0) end
    return g
end

-- Skip the entrance.
local function arrived(g)
    g.boss.entering = 0
    g.boss.cy = g.boss.targetY
    return g.boss
end

local function breakGuards(b)
    for _, p in ipairs(b.list) do
        if p.guard then p.hp, p.dead = 0, true end
    end
end

-- A stationary player glob on a part's centre.
local function globOn(g, part, damage)
    local x, y, w, h = Boss.box(g.boss, part)
    local b = { x = x + w / 2 - 4, y = y + h / 2 - 4, w = 8, h = 8, owner = "player",
        vx = 0, vy = 0, damage = damage or 1 }
    g.bullets[#g.bullets + 1] = b
    return b
end

-- A ctx that records what a bare boss fires and emits.
local function recorder(world)
    local log = { fires = {}, events = {}, t = 0 }
    log.ctx = {
        world = world, pelletSpeed = 300, px = world.w / 2, py = 600,
        fire = function(x, y, a, v) log.fires[#log.fires + 1] = { x = x, y = y, a = a, v = v, t = log.t } end,
        emit = function(kind, x, y, extra) log.events[#log.events + 1] = { kind = kind, t = log.t, extra = extra } end,
    }
    return log
end

-- The core HP fraction in the middle of phase n (bosses have three phases
-- since the rework: Boss.DEFS[kind].core[n].above).
local function phaseFrac(def, n)
    local hi = (n > 1) and def.core[n - 1].above or 1
    return (def.core[n].above + hi) / 2
end

local function step(b, log, seconds)
    for _ = 1, math.floor(seconds / DT + 0.5) do
        log.t = log.t + DT
        Boss.update(b, DT, log.ctx)
    end
end

return {
    ["part boxes, mirrors, layers and anims match the art manifest"] = function(t)
        local m = loadManifest()
        for kind, def in pairs(Boss.DEFS) do
          if not def.rig then                          -- (a rigged boss's art: tests/test_jelly.lua)
            local e = m[def.art]
            t.ok(e, def.art .. " is in the manifest")
            t.eq(e.frameW, def.frameW, kind .. " frameW"); t.eq(e.frameH, def.frameH, kind .. " frameH")
            t.eq(e.pivot[1], def.pivot[1]); t.eq(e.pivot[2], def.pivot[2])
            for _, p in ipairs(def.parts) do
                if p.box then
                    local mp = e.parts[p.id]
                    t.ok(mp, kind .. "." .. p.id .. " has a manifest hitbox")
                    t.eq(mp.x, p.box[1]); t.eq(mp.y, p.box[2]); t.eq(mp.w, p.box[3]); t.eq(mp.h, p.box[4])
                else
                    t.eq(e.mirror[p.id], p.mirror, kind .. "." .. p.id .. " mirrors " .. p.mirror)
                end
                t.ok(e.anims[p.art .. "_idle"], p.art .. "_idle")
                t.ok(e.anims[p.art .. "_damaged"], p.art .. "_damaged")
                if p.attack or p.core then t.ok(e.anims[p.art .. "_tell"], p.art .. "_tell") end
                if not p.core then t.ok(e.anims[p.art .. "_stub"], p.art .. "_stub") end
            end
            t.eq(#def.draw, #e.layers, kind .. " layer count")
            for i, layer in ipairs(e.layers) do t.eq(def.draw[i], layer.name, kind .. " layer " .. i) end
          end
        end
    end,

    ["a mirrored part's box is the left one flipped about the centre column"] = function(t)
        local def = Boss.DEFS.bloom
        local x, y, w, h = Boss.artBox(def, def.parts[2])
        t.eq(x, def.frameW - 0 - 11); t.eq(y, 17); t.eq(w, 11); t.eq(h, 10)
    end,

    ["a boss closes each depth, after waves 4, 8 and 12"] = function(t)
        for n, kind in pairs({ [4] = Boss.ORDER[1], [8] = Boss.ORDER[2], [12] = Boss.ORDER[3] }) do
            local g = atBoss(n, nil, true)
            t.eq(g.mode, "playing", "wave " .. n)
            t.ok(g.boss, "a boss after wave " .. n)
            t.eq(g.boss.kind, kind)
            t.ok(H.hasEvent(g, "bossenter"), "announced")
            for _, e in ipairs(g.events) do
                if e.kind == "bossenter" then t.eq(e.bossKind, kind, "the banner names this boss") end
            end
            t.eq(#g.aliens, 0, "alone")
        end
        local g = atBoss(3)
        t.eq(g.boss, nil, "no boss after wave 3")
    end,

    ["nothing hurts it while it enters"] = function(t)
        local g = atBoss(4)
        local arm = g.boss.parts.arm_l
        t.eq(Boss.damage(g.boss, arm, 5), "blocked")
        t.eq(arm.hp, arm.max)
        H.run(g, Boss.ENTER_TIME + 0.05)
        t.eq(g.boss.entering, 0, "it arrives")
        t.eq(Boss.damage(g.boss, arm, 5), "hit")
    end,

    ["guards shield the core until they break"] = function(t)
        local g = atBoss(4)
        local b = arrived(g)
        local core = b.parts.core
        t.eq(Boss.damage(b, core, 5), "blocked")
        t.eq(core.hp, core.max, "untouched")
        t.eq(Boss.damage(b, b.parts.arm_l, 999), "part")
        t.eq(Boss.damage(b, core, 5), "blocked", "one guard still lives")
        t.eq(Boss.damage(b, b.parts.arm_r, 999), "part")
        t.eq(Boss.damage(b, core, 5), "hit")
        t.near(core.hp, core.max - 5, 1e-9)
    end,

    ["globs hurt the part they hit; a piercing glob hits each part once"] = function(t)
        local g = atBoss(4)
        local b = arrived(g)
        local arm = b.parts.arm_l
        globOn(g, arm, 2)
        g:update(DT, {})
        t.near(arm.hp, arm.max - 2, 1e-9)
        t.eq(H.count(g, "player"), 0, "the glob is spent")
        local p = globOn(g, arm, 2)
        p.pierce, p.hits = 5, {}
        H.run(g, 0.1)
        t.near(arm.hp, arm.max - 4, 1e-9, "one more hit, not one per tick")
    end,

    ["a guard telegraphs before every attack"] = function(t)
        local world = Game.makeWorld(1)
        local b = Boss.new("bloom", world)
        b.entering = 0
        local log = recorder(world)
        step(b, log, 6)
        t.ok(#log.fires > 0, "it fired")
        -- Every volley follows a tell from the same part at least its tell time before.
        local a = Boss.DEFS.bloom.parts[1].attack
        local tells = 0
        for _, e in ipairs(log.events) do if e.kind == "bosstell" then tells = tells + 1 end end
        t.ok(tells >= 2, "both arms told")
        local firstTell, firstFire = math.huge, log.fires[1].t
        for _, e in ipairs(log.events) do
            if e.kind == "bosstell" then firstTell = math.min(firstTell, e.t) end
        end
        t.ok(firstFire - firstTell >= a.tell - 1e-6, "the tell comes first, by its full time")
    end,

    ["the core's moves tell first, and its phases switch at HP fractions"] = function(t)
        local world = Game.makeWorld(1)
        local b = Boss.new("bloom", world)
        b.entering = 0
        breakGuards(b)
        local log = recorder(world)
        step(b, log, 12)
        t.ok(#log.fires > 0, "the core fires once the guards are gone")
        t.eq(b.phase, 1)
        b.parts.core.hp = b.parts.core.max * phaseFrac(Boss.DEFS.bloom, 2)
        step(b, log, DT)
        t.eq(b.phase, 2, "phase 2 below its fraction")
        local switched = false
        for _, e in ipairs(log.events) do if e.kind == "bossphase" then switched = true end end
        t.ok(switched, "announced")
        -- The first phase-2 move tells before its first volley.
        local before = #log.fires
        step(b, log, Boss.DEFS.bloom.core[2].moves[1].tell - 0.05)
        t.eq(#log.fires, before, "nothing during the tell")
        t.ok(b.parts.core.tell, "the core shows its tell")
        b.parts.core.hp = b.parts.core.max * phaseFrac(Boss.DEFS.bloom, 3)
        step(b, log, DT)
        t.eq(b.phase, 3, "phase 3 below its fraction")
    end,

    ["a wall of shots always leaves a gap to swim through"] = function(t)
        local world = Game.makeWorld(1)
        local b = Boss.new("shellwarden", world)
        b.entering = 0
        breakGuards(b)
        -- The Shellwarden's wall, wherever it sits in its phases.
        local def, ph, mi = Boss.DEFS.shellwarden, nil, nil
        for i, P in ipairs(def.core) do
            for j, mv in ipairs(P.moves) do if mv.kind == "wall" then ph, mi = i, j end end
        end
        t.ok(ph, "the Shellwarden has a wall")
        b.parts.core.hp = b.parts.core.max * phaseFrac(def, ph)
        b.phase, b.move, b.moveT, b.fired = ph, mi, 0, 0
        local log = recorder(world)
        local m = def.core[ph].moves[mi]
        t.eq(m.kind, "wall")
        step(b, log, m.tell + (m.volleys - 1) * m.every + 0.1)
        -- Group the shots by volley time and find each volley's widest gap.
        local volleys = {}
        for _, f in ipairs(log.fires) do
            local k = string.format("%.3f", f.t)
            volleys[k] = volleys[k] or {}
            table.insert(volleys[k], f.x)
        end
        local n = 0
        for _, xs in pairs(volleys) do
            n = n + 1
            table.sort(xs)
            local widest = math.max(xs[1], world.w - xs[#xs])
            for i = 2, #xs do widest = math.max(widest, xs[i] - xs[i - 1]) end
            t.ok(widest >= m.gap, "a gap at least " .. m.gap .. " px wide (got " .. widest .. ")")
        end
        t.eq(n, m.volleys)
    end,

    ["beating the boss pays out, then the picks follow"] = function(t)
        local g = atBoss(4)
        local b = arrived(g)
        g.levelsBanked = 1
        breakGuards(b)
        b.parts.core.hp = 0.5
        b.open = 1                                   -- (open: the killing hit passes its armor by, bosskit.lua)
        local score = g.score
        globOn(g, b.parts.core, 1)
        g:update(DT, {})
        t.eq(g.boss, nil, "beaten")
        t.eq(g.mode, "waveclear")
        t.ok(H.hasEvent(g, "bossdead"))
        for _, e in ipairs(g.events) do
            if e.kind == "bossdead" then t.eq(e.bossKind, "bloom", "the toast names the boss") end
        end
        t.ok(g.score >= score + Boss.DEFS.bloom.score, "its score")
        local meat, shard = 0, false
        for _, k in ipairs(g.pickups) do
            if k.kind == "meat" then meat = meat + 1 elseif k.kind == "shield" then shard = true end
        end
        t.ok(meat >= Boss.DEFS.bloom.meat - 1, "its meat")
        t.ok(shard, "and a chitin shard")
        H.run(g, Game.BOSS_CLEAR_DELAY + 0.05)
        -- (All the levels' picks first, 2026-12-04, the owner's pick; then,
        -- W60: the boss's trophies, then its keystone pick.)
        t.eq(g.mode, "draft", "the banked level's pick first"); t.eq(g.draft.kind, "stat")
        g:draftPick(1)
        t.eq(g.mode, "draft", "then its trophies"); t.eq(g.draft.kind, "trophy")
        t.eq(#g.draft.offers, 3, "three of them")
        t.eq(g.levelsBanked, 0, "the level spent")
        t.eq(g.boss, nil, "and no second boss")
    end,

    -- Regression (playtest crash, 2026-11-28): the killing glob's payout
    -- clears the enemy shots while the hit loop is still walking the shots.
    ["killing the boss with enemy shots and other globs in the air"] = function(t)
        local g = atBoss(4)
        local b = arrived(g)
        breakGuards(b)
        b.parts.core.hp = 0.5
        b.open = 1                                   -- (open: the killing hit passes its armor by, bosskit.lua)
        for i = 1, 12 do
            g.bullets[#g.bullets + 1] = { x = 40 + i * 30, y = 300, w = 9, h = 9, owner = "alien", kind = "pellet",
                vx = 0, vy = 0 }
        end
        for i = 1, 6 do
            g.bullets[#g.bullets + 1] = { x = 60 + i * 50, y = 500, w = 8, h = 8, owner = "player", vx = 0, vy = 0,
                damage = 1 }
        end
        globOn(g, b.parts.core, 1)                 -- last in the list: hit first by the backwards loop
        local ok, err = pcall(g.update, g, DT, {})
        t.ok(ok, "no crash: " .. tostring(err))
        t.eq(g.boss, nil, "beaten")
        t.eq(H.count(g, "alien"), 0, "the enemy shots are cleared")
    end,

    ["the last boss wins the run"] = function(t)
        local g = atBoss(12)
        local b = arrived(g)
        breakGuards(b)
        b.parts.core.hp = 0.5
        b.open = 1                                   -- (open: the killing hit passes its armor by, bosskit.lua)
        globOn(g, b.parts.core, 1)
        g:update(DT, {})
        H.run(g, Game.BOSS_CLEAR_DELAY + 0.05)
        t.eq(g.mode, "victory")
        t.eq(g.run.bosses, 1)
    end,

    ["touching the boss costs a strike's damage; a dash through it bites instead"] = function(t)
        local g = atBoss(4)
        local b = arrived(g)
        local arm = b.parts.arm_l
        local x, y, w, h = Boss.box(b, arm)
        local p = g.player
        g.player.invulnerable = 0
        local Health = require("health")
        local before = g.hp + g.chitin
        p.x, p.y = x + w / 2 - p.w / 2, y + h / 2 - p.h / 2
        g:update(DT, {})
        t.near(before - (g.hp + g.chitin), Health.damageFor(g, { kind = "boss" }), 1e-6, "a strike's damage (health.lua)")
        t.ok(Health.damageFor(g, { kind = "boss" }) > Health.damageFor(g, { kind = "boss", shot = true }), "harder than its shot")

        local g2 = atBoss(4)
        local b2 = arrived(g2)
        local arm2 = b2.parts.arm_l
        local x2, y2, w2, h2 = Boss.box(b2, arm2)
        local p2 = g2.player
        p2.x, p2.y = x2 + w2 / 2 - p2.w / 2, y2 + h2 + 4
        g2:update(DT, { moveX = 0, moveY = -1, dash = true })
        H.run(g2, 0.05, { moveY = -1 })
        t.ok(arm2.hp < arm2.max, "the dash bit the arm")
    end,

    ["the Jaw, dash bursts and the lure all hurt a boss"] = function(t)
        -- The Jaw (the Moray's): a flat bite on the nearest part it can hurt.
        local g = atBoss(4, "moray")
        local b = arrived(g)
        local arm = b.parts.arm_l
        local x, y, w, h = Boss.box(b, arm)
        g.bombCharges = 1
        g:update(DT, { bomb = true })
        local guard = 0
        while g.jaw and guard < 600 do
            g.jaw.x, g.jaw.y = x + w / 2, y + h / 2      -- steer it onto the arm
            g:update(DT, {})
            guard = guard + 1
        end
        t.ok(arm.hp <= arm.max - Game.JAW_BOSS_DAMAGE * 0.8 * Game.BOSS.JAW_MORAY + 1e-9 or b.parts.arm_r.hp < b.parts.arm_r.max,
            "the Jaw bit a guard")

        -- The Harpoon Eel's dash burst: a sideways dash that passes below the
        -- arm without touching it and ends within the burst's reach.
        local g2 = atBoss(4, "harpoon_eel")
        local b2 = arrived(g2)
        local arm2 = b2.parts.arm_l
        local x2, y2, w2, h2 = Boss.box(b2, arm2)
        local p2 = g2.player
        p2.x, p2.y = x2 + w2 / 2 - p2.w / 2 - (g2.stats.dashDistance - 25), y2 + h2 + 40   -- ends 25 px past it
        g2:update(DT, { moveX = 1, moveY = 0, dash = true })
        H.run(g2, 0.3, {})
        t.ok(arm2.hp < arm2.max, "the burst hurt the arm")

        -- The Anglerfish's aura.
        local g3 = atBoss(4, "anglerfish")
        local b3 = arrived(g3)
        local arm3 = b3.parts.arm_l
        local x3, y3, w3, h3 = Boss.box(b3, arm3)
        local p3 = g3.player
        p3.x = x3 + w3 / 2 - 30 - p3.w / 2                       -- the arm well inside the glow
        p3.y = y3 + h3 / 2 - p3.h / 2
        g3.auraT = 0
        H.run(g3, 0.05)
        t.ok(arm3.hp < arm3.max, "the aura burned the arm")
    end,

    -- Playtest (2026-11-29): "the jaws attack should hit the boss directly
    -- instead of just hitting them with the blast from the back wall".
    ["the Jaw strikes the boss part its flight meets, not the wall behind"] = function(t)
        local g = atBoss(4, "moray")                 -- the Jaw is the Moray's
        local b = arrived(g)
        g.fireCooldown = math.huge
        local arm = b.parts.arm_l
        local x, y, w, h = Boss.box(b, arm)
        local p = g.player
        p.x = x + w / 2 - p.w / 2
        g.bombCharges = 1
        g:update(DT, { bomb = true })
        local strikeY
        for _ = 1, 600 do
            if not g.jaw or g.jaw.phase ~= "out" then break end
            g:update(DT, {})
            if g.jaw and g.jaw.phase == "back" and not strikeY then strikeY = g.jaw.y end
        end
        t.ok(strikeY ~= nil, "it struck")
        t.near(arm.max - arm.hp, Game.JAW_BOSS_DAMAGE * 0.8 * Game.BOSS.JAW_MORAY, 1e-6,
            "a full Jaw bite (the Moray's, 0.8 wide since 2026-11-30; x JAW_MORAY on a boss since 2026-12-02)")
        t.ok(strikeY > y, "at the arm, below its top (struck at " .. tostring(strikeY) .. ")")
        t.ok(strikeY > g.world.top + 60, "not at the wall")
    end,

    ["a Jaw bites a boss as hard as it is wide (the Moray's, 0.8: less)"] = function(t)
        local g = atBoss(4, "moray")
        local b = arrived(g)
        g.fireCooldown = math.huge
        local arm = b.parts.arm_l
        local x, _, w = Boss.box(b, arm)
        g.player.x = x + w / 2 - g.player.w / 2
        g.bombCharges = 1
        g:update(DT, { bomb = true })
        for _ = 1, 600 do
            if not g.jaw then break end
            g:update(DT, {})
        end
        t.near(arm.max - arm.hp, Game.JAW_BOSS_DAMAGE * 0.8 * Game.BOSS.JAW_MORAY, 1e-6,
            "its smaller jaw (the owner, 2026-11-30), x JAW_MORAY on a boss (2026-12-02)")
    end,

    -- A boss fight has no fish, and kills were the only way Jaw charges grew.
    ["hurting a boss grows Jaw charges"] = function(t)
        local g = atBoss(4, "moray")                 -- the Jaw is the Moray's
        local b = arrived(g)
        g.fireCooldown = math.huge
        g.bombCharges, g.bombCharge = 0, 0
        g.stats.jawRegen = 0                         -- (the timed regrowth aside: damage alone)
        globOn(g, b.parts.arm_l, 8)
        g:update(DT, {})
        t.near(g.bombCharge, 8 / Game.BOSS.HP_PER_KILL / g.stats.bombKills, 1e-9, "8 damage, as kills")
        -- A whole guard's worth fills charges.
        globOn(g, b.parts.arm_r, b.parts.arm_r.hp)
        g:update(DT, {})
        t.ok(g.bombCharges + g.bombCharge > 0.3, "a guard grows a good part of a charge")
    end,

    -- (W65: a fish's bite kills it whatever Ironjaw adds, so its harder
    -- bite reaches a boss part too.)
    ["Ironjaw makes a dash bite on a boss part harder too"] = function(t)
        local g = atBoss(4)
        local b = arrived(g)
        g.fireCooldown = math.huge
        g.duos, g.chitin, g.spare = { ironjaw = true }, 0, 0          -- (the most chitin counts, broken or not: W73)
        local arm = b.parts.arm_l
        local x, y, w, h = Boss.box(b, arm)
        local p = g.player
        p.invulnerable = 0
        p.x, p.y = x + w / 2 - p.w / 2, y + h + 4
        g:update(DT, { moveY = -1, dash = true })
        H.run(g, 0.06, {})
        t.near(arm.max - arm.hp, g.stats.damage * Game.BOSS.BITE_DAMAGE * require("fuse").biteMul(g), 1e-6, "x1.2 at 20 chitin")
    end,

    ["a dash bite on a boss rebounds the creature out of reach, untouchable"] = function(t)
        local g = atBoss(4)
        local b = arrived(g)
        g.fireCooldown = math.huge
        local arm = b.parts.arm_l
        local x, y, w, h = Boss.box(b, arm)
        local p = g.player
        p.invulnerable = 0
        p.x, p.y = x + w / 2 - p.w / 2, y + h + 4
        local life = H.life(g)
        g:update(DT, { moveY = -1, dash = true })
        H.run(g, 0.06, {})
        t.near(arm.max - arm.hp, g.stats.damage * Game.BOSS.BITE_DAMAGE, 1e-6, "bitten once")
        t.ok(H.hasEvent(g, "rebound") or p.rebound or p.dashDirY > 0, "bouncing back")
        H.run(g, 0.6, {})
        t.near(arm.max - arm.hp, g.stats.damage * Game.BOSS.BITE_DAMAGE, 1e-6, "no second bite on the way out")
        t.eq(H.life(g), life, "no chitin lost")
        t.eq(Boss.hitTest(b, p.x, p.y, p.w, p.h), nil, "it ended clear of the boss")
        t.ok(p.y > y + h, "below the arm")
    end,

    -- Dashing at a boss (the user's playtest notes, 2026-11-29): the aim
    -- assist reaches its open parts from anywhere on screen, and a dash bite
    -- gives back half a dash.
    ["a dash aimed roughly at a far boss part bends onto it"] = function(t)
        local g = atBoss(4)
        local b = arrived(g)
        g.fireCooldown = math.huge
        local arm = b.parts.arm_l
        local x, y, w, h = Boss.box(b, arm)
        local ax, ay = x + w / 2, y + h / 2
        local p = g.player
        -- 450 px below and 20 degrees off straight up: past the fish reach.
        local d = 450
        p.x = ax - math.sin(math.rad(20)) * d - p.w / 2
        p.y = ay + math.cos(math.rad(20)) * d - p.h / 2
        g:update(DT, { moveY = -1, dash = true })
        local px, py = p.x + p.w / 2, p.y + p.h / 2
        local want = math.atan2(ay - py, ax - px)
        local got = math.atan2(p.dashAimY, p.dashAimX)
        t.near(got, want, math.rad(3), "it aims at the arm")
    end,

    -- Only a parry or a close dodge gives half a dash back (the owner,
    -- 2026-12-02: every bite did, which kept a creature untouchable at a
    -- boss; tests/test_dash_lock.lua).
    ["a plain dash bite on a boss gives no dash back"] = function(t)
        local function regrowLeft(bite)
            local g = atBoss(4, "spitfin")
            local b = arrived(g)
            g.fireCooldown = math.huge
            local arm = b.parts.arm_l
            local x, y, w, h = Boss.box(b, arm)
            local p = g.player
            if bite then
                p.x, p.y = x + w / 2 - p.w / 2, y + h + 4
            else
                p.x, p.y = x + w / 2 - p.w / 2 + 300, y + h + 300   -- clear of every part
            end
            g:setAimAssist(false)
            g:update(DT, { moveY = -1, dash = true })
            H.run(g, 0.05, {})
            return g.dashRegen[1] or 0, g.stats.dashCooldown
        end
        local without = regrowLeft(false)
        local with = regrowLeft(true)
        t.ok(with > 0, "a charge is regrowing")
        t.near(without - with, 0, 0.02, "nothing back")
    end,

    ["the Harpoon Eel bursts on contact when its dash bites a boss"] = function(t)
        local g = atBoss(4, "harpoon_eel")
        local b = arrived(g)
        local arm = b.parts.arm_l
        local x, y, w, h = Boss.box(b, arm)
        local p = g.player
        p.x, p.y = x + w / 2 - p.w / 2, y + h + 4
        g:update(DT, { moveY = -1, dash = true })
        H.run(g, 0.03, {})
        local d = g.stats.damage
        -- Its snap goes off on contact too, into the arm.
        local hit = d * (Game.BOSS.BITE_DAMAGE + Game.SNAP.damage)       -- (its dash's bite, then its snap)
        t.near(arm.max - arm.hp, hit, 1e-6, "the dash's bite and its snap")
        H.run(g, 0.5, {})
        t.near(arm.max - arm.hp, hit, 1e-6, "no second snap where it bounced to")
    end,

    -- A homing shot at a boss (traits.lua moveGlob; first the Eel's
    -- harpoon's, which is gone): the nearer of a fish and an open part, and
    -- never back to a part it already went through (it circled back to it).
    ["a homing shot homes on the nearer of a fish and an open part, not on a part it went through"] = function(t)
        local Traits = require("traits")
        local g = atBoss(4, "spitfin")
        local b = arrived(g)
        local arm = b.parts.arm_l
        local x, y, w, h = Boss.box(b, arm)
        local ax, ay = x + w / 2, y + h / 2
        local function target(hits, fishAt)
            g.aliens = {}
            if fishAt then
                local a = { type = "drone", hp = 10, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
                    cx = fishAt[1], cy = fishAt[2], form = 1 }
                a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
                g.aliens[1] = a
            end
            local s = { x = ax - 7, y = ay + 120, w = 15, h = 15, owner = "player",
                vx = 0, vy = -950, damage = 1, pierce = 2, hits = hits or {},
                mods = { seek = 2 } }
            Traits.moveGlob(g, s, DT)
            return s.mods.target
        end
        local tg = target()
        t.ok(tg and math.abs(tg.cx - ax) < 1 and math.abs(tg.cy - ay) < 1, "the nearest open part")
        tg = target(nil, { ax + 250, ay + 120 })
        t.ok(tg and math.abs(tg.cx - ax) < 1, "a part nearer than the fish wins")
        tg = target(nil, { ax + 30, ay + 100 })
        t.ok(tg and tg.hp, "a fish nearer than the part wins")
        tg = target({ [arm] = true })
        t.ok(not (tg and math.abs(tg.cx - ax) < 1 and math.abs(tg.cy - ay) < 1), "not the part it went through")
    end,

    -- The user's playtest notes (2026-11-29): every homing shot homes on a
    -- boss's open parts.
    ["a Seeker Barbs glob homes on a boss's open part"] = function(t)
        local g = atBoss(4, "spitfin")
        H.give(g, "seeker_barbs")
        H.upgrade(g, "seeker_barbs"); H.upgrade(g, "seeker_barbs")   -- III: hunting hard (I curves gently)
        g.aliens, g.bullets = {}, {}
        local b = arrived(g)
        g.fireCooldown = math.huge
        local arm = b.parts.arm_l
        local x, y, w, h = Boss.box(b, arm)
        local p = g.player
        -- Off to the outer side, where this arm is the nearest open part: a
        -- straight glob misses it.
        p.x, p.y = x + w / 2 - p.w / 2 - 90, y + h + 260
        g.fireCooldown = 0
        g:update(DT, {})
        g.fireCooldown = math.huge
        H.run(g, 0.8, {})
        t.ok(arm.hp < arm.max, "it curved onto the arm")
    end,

    -- (The Eel's snap, 2026-12-04: in place of its harpoon.)
    ["the Harpoon Eel's snap bites a boss part ahead of the dash, beyond its touch"] = function(t)
        local g = atBoss(4, "harpoon_eel")
        local b = arrived(g)
        local arm = b.parts.arm_l
        local x, y, w, h = Boss.box(b, arm)
        local p = g.player
        p.x, p.y = x + w / 2 - p.w / 2, y + h + g.stats.dashDistance + 100
        g:update(DT, { moveY = -1, dash = true })
        H.run(g, 0.4, {})
        t.eq(p.rebound, nil, "the dash never touched the boss")
        t.near(arm.max - arm.hp, g.stats.damage * Game.SNAP.damage, 1e-6, "the snap alone hit the arm")
    end,

    -- The orbitals bite a boss's parts BOSS.LURE_BITE times harder (the
    -- lure's bite was halved for early fish; this keeps its boss damage).
    -- They no longer grow while a boss is up (the owner, 2026-12-06: "Get rid
    -- of the bonus radius for bosses"; they grew 1.75x).
    ["lures keep their size at a boss, and bite its parts harder"] = function(t)
        local g = atBoss(4, "spitfin")
        local b = arrived(g)
        g.stats.lureCount, g.stats.lureSpin = 2, 0          -- a Lantern Bulb ring
        g.fireCooldown = math.huge
        H.run(g, 1.5, {})
        t.eq(Game.BOSS.LURE_GROW, nil, "no boss growth left")
        t.eq(g.lureGrow, nil, "no boss size kept")
        local arm = b.parts.arm_l
        local x, y, w, h = Boss.box(b, arm)
        local L, p = g.lures[1], g.player
        p.x, p.y = p.x + (x + w / 2 - L.x), p.y + (y + h / 2 - L.y)
        local hp = arm.hp
        g:update(DT, {})
        t.near(hp - arm.hp, g.stats.lureDamage * Game.BOSS.LURE_BITE, 1e-6, "a doubled bite")
        -- A lure's own reach (Game.LURE_HIT, 16 px) at a boss: one just
        -- out of it bites nothing (grown 1.75x, it reached 28 px).
        local L2 = g.lures[1]
        p.x = p.x + ((x - Game.LURE_HIT - 2) - L2.x)
        local hp2 = arm.hp
        g.bossBiteAt = {}
        g:update(DT, {})
        t.eq(arm.hp, hp2, "a lure past its own reach misses: it is not grown")
    end,

    -- The balance pass (2026-11-29): the Glass Medusa's poison never touched
    -- a boss, so a boss fight was only its 60%-damage globs.
    ["a stinging glob poisons a boss part: the venom stacks, eats at it, then falls away"] = function(t)
        local g = atBoss(4, "glass_medusa")
        local b = arrived(g)
        g.fireCooldown = math.huge                    -- only the globs placed here
        local arm = b.parts.arm_l
        local d = g.stats.damage
        globOn(g, arm, 1)
        g:update(DT, {})
        t.eq(arm.venomStacks, 1, "one sting, one stack")
        local hp = arm.hp
        H.run(g, 1, {})
        t.near(hp - arm.hp, Game.VENOM_DPS * d * g.stats.venomMul, 0.02, "a stack eats what venom eats from a fish")
        for _ = 1, Game.BOSS.VENOM_STACKS + 2 do
            globOn(g, arm, 0.001)
            g:update(DT, {})
        end
        t.eq(arm.venomStacks, Game.BOSS.VENOM_STACKS, "stacks up to VENOM_STACKS")
        hp = arm.hp
        H.run(g, 1, {})
        t.near(hp - arm.hp, Game.VENOM_DPS * d * g.stats.venomMul * Game.BOSS.VENOM_STACKS, 0.05, "each stack eats")
        H.run(g, Game.VENOM_TIME, {})
        t.eq(arm.venom, nil, "it falls away after the last sting")
        hp = arm.hp
        H.run(g, 0.5, {})
        t.eq(arm.hp, hp, "and eats no more")
        -- The shielded core takes no venom, and other creatures' globs carry none.
        globOn(g, b.parts.core, 1)
        g:update(DT, {})
        t.eq(b.parts.core.venom, nil, "the core is shielded while its guards live")
        local s = atBoss(4, "spitfin")
        local sb = arrived(s)
        s.fireCooldown = math.huge
        globOn(s, sb.parts.arm_l, 1)
        s:update(DT, {})
        t.eq(sb.parts.arm_l.venom, nil, "a Spitfin's glob does not poison")
    end,

    -- Regression: the re-bite timers count in waveTime, which each wave
    -- resets; a timer left from a long earlier fight locked the next boss's
    -- bites for the difference.
    ["each boss fight starts with fresh bite timers"] = function(t)
        local g = H.startAtWave(4)
        g.bossBiteAt = { dash = 999 }                 -- left over from an earlier fight
        g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
        g:update(DT, {})
        g.waveTimer = 0
        local saved = Boss.ORDER
        Boss.ORDER = PART_ORDER                       -- (the Bloom's arm)
        g:update(DT, {})
        Boss.ORDER = saved
        g.player.invulnerable = 999
        g.fireCooldown = math.huge
        local b = arrived(g)
        local arm = b.parts.arm_l
        local x, y, w, h = Boss.box(b, arm)
        local p = g.player
        p.x, p.y = x + w / 2 - p.w / 2, y + h + 4
        g:update(DT, { moveY = -1, dash = true })
        H.run(g, 0.06, {})
        t.ok(arm.hp < arm.max, "the dash bit")
    end,

    -- The balance pass (2026-11-29): the Anglerfish need not hug a boss; its
    -- cast lure bites the nearest part it can hurt from up to 300 px away.
    -- It reached AURA.BOSS_GROW (1.5x) wider while a boss was up until the
    -- owner's call, 2026-12-06: "Get rid of the bonus radius for bosses".
    ["the Anglerfish's aura reaches no wider while a boss is up"] = function(t)
        local g = atBoss(4, "anglerfish")
        arrived(g)
        H.run(g, 1.5, {})
        t.eq(Game.AURA.BOSS_GROW, nil, "no boss growth left")
        local up = Game.auraReach(g)
        g.boss = nil
        H.run(g, 1.5, {})
        t.near(Game.auraReach(g), up, 1e-9, "the same reach with the boss gone")
    end,

    -- The lab's boss step (the owner's picks, 2026-12-02): the Deepshell's
    -- shells hit a boss part harder; others' shells as ever.
    ["the Deepshell's shells hit a boss part SHELL_DEEPSHELL times; the Spitfin's do not"] = function(t)
        local function shellHit(creature)
            local g = atBoss(4, creature)
            local b = arrived(g)
            g.player.invulnerable = 999
            g.fireCooldown = math.huge
            local arm = b.parts.arm_l
            local x, y, w, h = Boss.box(b, arm)
            g.bullets = { { x = x + w / 2 - 4, y = y + h / 2 - 4, w = 8, h = 8, owner = "player",
                vx = 0, vy = 0, damage = 4, shell = true } }
            local hp0 = arm.hp
            g:update(DT, {})
            return (hp0 - arm.hp) / require("traits").bossHitMul(g)
        end
        t.near(shellHit("deepshell"), 4 * Game.BOSS.SHELL_DEEPSHELL, 1e-6, "the Deepshell's: harder")
        t.near(shellHit("spitfin"), 4, 1e-6, "the Spitfin's: as ever")
    end,

    -- Venomous and Acidic on a boss (the owner's pick, 2026-12-03: they set
    -- off on fish only, nothing in a boss fight): a glob's hit on a part may
    -- poison it (a venom stack, as a sting's) and corrode it (Acid's mark: it
    -- takes more from every hit, for its time, then wears off).
    ["Venomous and Acidic set off on a boss part's hit; its corrode wears off"] = function(t)
        local Marks = require("marks")
        local g = atBoss(4, "spitfin")
        local b = arrived(g)
        g.player.invulnerable = 999
        g.fireCooldown = math.huge
        g.statBuffs = { venomous = 5, acidic = 5 }            -- (certain)
        local arm = b.parts.arm_l
        globOn(g, arm, 1)
        g:update(DT, {})
        t.ok((arm.venomStacks or 0) >= 1 and (arm.venom or 0) > 0, "poisoned")
        t.ok((arm.corrodeStacks or 0) >= 1 and (arm.corrodeT or 0) > 0, "corroded")
        arm.venom, arm.venomStacks, arm.venomDps = nil, nil, nil   -- (its burn aside)
        g.statBuffs = {}
        local hp0, k = arm.hp, Marks.corrodeMul(arm)
        t.ok(k > 1, "a corroded part")
        globOn(g, arm, 2)
        g:update(DT, {})
        t.near((hp0 - arm.hp) / require("traits").bossHitMul(g), 2 * k, 1e-6, "takes more")
        H.run(g, Marks.CORRODE_TIME + 0.5, {})
        t.eq(arm.corrodeStacks, nil, "and it wears off")
    end,

    -- The lab's outliers (the owner's picks, 2026-12-03).
    -- (The Dread Squid keeps the squid's kind, so the cut is its too, 2026-12-06;
    -- the old squid behind its switch's off.)
    ["the Harpoon Eel hits a squid EEL_SQUID times; the Spitfin in full; the finale still kills"] = function(t)
        local function hit(creature, dread)
            local g = H.switched({ DREAD = dread }, atBoss, 12, creature, true)   -- (the real order: the squid)
            local b = arrived(g)
            t.eq(b.kind, "squid")
            t.eq(b.rig, require(dread and "dreadsquid" or "squid"))
            g.player.invulnerable = 999
            g.fireCooldown = math.huge
            local part                                    -- (a part in play: the Dread Squid's eye at first)
            for _, p in ipairs(b.list) do
                local x, y, w, h = Boss.box(b, p)
                if not p.dead and not Boss.shielded(b, p) and (dread or not p.core)
                    and Boss.hitTest(b, x + w / 2 - 4, y + h / 2 - 4, 8, 8) == p then part = p; break end
            end
            t.ok(part, "a part to hit")
            local x, y, w, h = Boss.box(b, part)
            local function lost()                         -- (health and the core's armor: bosskit.lua)
                local n = b.armorMax and (b.armorMax - b.armor) or 0
                for _, p in ipairs(b.list) do n = n + (p.max - p.hp) end
                return n
            end
            local before = lost()
            g.bullets = { { x = x + w / 2 - 4, y = y + h / 2 - 4, w = 8, h = 8, owner = "player", vx = 0, vy = 0, damage = 4 } }
            g:update(DT, {})
            return (lost() - before) / require("traits").bossHitMul(g)
        end
        for _, dread in ipairs({ true, false }) do
            local full = hit("spitfin", dread)
            t.ok(full > 0, "the Spitfin's hit lands")
            t.near(hit("harpoon_eel", dread), full * Game.BOSS.EEL_SQUID, 1e-6, "the Eel's: cut")
            if not dread then t.near(full, 4, 1e-6, "the Spitfin's: in full") end
        end
        -- The Dread Squid's finale beats it whole, whoever bit it.
        local g = H.startAtWave(12, 3, "harpoon_eel")
        H.switched({ DREAD = true }, function()
            g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
            g:update(DT, {}); g.waveTimer = 0; g:update(DT, {})
        end)
        local b = g.boss
        b.entering, b.trans = 0, nil
        b.parts.eye.hp = 40
        Game.finishBoss(g)
        t.ok(not g.boss or b.parts.eye.dead, "the finale's blow killed it")
    end,

    ["the Deepshell's third dash bite on a boss loads a shell"] = function(t)
        local g = atBoss(4, "deepshell")
        local b = arrived(g)
        g.fireCooldown = math.huge
        g:setAimAssist(false)
        local arm = b.parts.arm_l
        local p = g.player
        local loaded = {}
        for k = 1, Game.BOSS.SHELL_BITE_EVERY do
            local x, y, w, h = Boss.box(b, arm)
            g.bullets, g.shellCharges = {}, 0
            g.dashCharges, g.dashRegen = g.stats.dashCharges, {}
            p.x, p.y = x + w / 2 - p.w / 2, y + h + 4
            g:update(DT, { moveY = -1, dash = true })
            H.run(g, 0.7, {})
            loaded[k] = g.shellCharges
        end
        for k = 1, Game.BOSS.SHELL_BITE_EVERY - 1 do t.eq(loaded[k], 0, "bite " .. k .. ": no shell yet") end
        t.eq(loaded[Game.BOSS.SHELL_BITE_EVERY], 1, "the " .. Game.BOSS.SHELL_BITE_EVERY .. "rd: a shell")
    end,

    ["a Shock Coil ring hits a boss part COIL_BOSS times its hit"] = function(t)
        local Shots = require("shots")
        local g = atBoss(4, "spitfin")
        local b = arrived(g)
        g.player.invulnerable = 999
        g.fireCooldown = math.huge
        local x, y, w, h = Boss.box(b, b.parts.arm_l)
        local p = g.player
        p.x, p.y = x + w / 2 - p.w / 2, y + h + 20
        local before = 0
        for _, part in ipairs(b.list) do before = before + part.hp end
        g.shots = g.shots or { coils = {}, nextId = 0 }
        g.shots.coils = { { id = 1, r = 400, max = 2000, hurt = 2, hit = {} } }
        g:update(DT, {})
        local after = 0
        for _, part in ipairs(b.list) do after = after + part.hp end
        t.near((before - after) / require("traits").bossHitMul(g), 2 * Shots.COIL_BOSS, 1e-6, "the ring's hit, x COIL_BOSS")
    end,

    -- The owner's pick (2026-12-02): damage to a boss grows Jaw charges,
    -- but not the Jaw's own (nor Jaw Volley's spores).
    ["damage to a boss grows the Jaw, but not the Jaw's own"] = function(t)
        local g = atBoss(4, "moray")
        local b = arrived(g)
        g.player.invulnerable = 999
        g.fireCooldown = math.huge
        local arm = b.parts.arm_l
        local x, y, w, h = Boss.box(b, arm)
        local function hit(src)
            g.bombCharges, g.bombCharge = 0, 0
            g.bullets = { { x = x + w / 2 - 4, y = y + h / 2 - 4, w = 8, h = 8, owner = "player",
                vx = 0, vy = 0, damage = 4, src = src } }
            local hp0 = arm.hp
            g:update(DT, {})
            t.ok(arm.hp < hp0, (src or "spit") .. ": it hit")
            return g.bombCharge
        end
        local regrow = DT / g.stats.jawRegen                  -- (the Moray's Jaw regrows on its own too)
        t.ok(hit(nil) > regrow + 1e-6, "the spit's damage grows a charge")
        t.near(hit("jaw"), regrow, 1e-9, "the Jaw's own: none")
        t.near(hit("jaw_volley"), regrow, 1e-9, "Jaw Volley's spores: none")
    end,

    -- The owner's pick (2026-12-02): the glow burns a boss part 2.5x.
    ["the Anglerfish's glow burns a boss part BOSS_BURN times its burn"] = function(t)
        local g = atBoss(4, "anglerfish")
        local b = arrived(g)
        local arm = b.parts.arm_l
        local x, y, w, h = Boss.box(b, arm)
        local p = g.player
        p.invulnerable = 999
        p.x, p.y = x + w / 2 - p.w / 2, y + h + 4
        local hp0 = arm.hp
        g.auraT = 0
        g:update(DT, {})
        t.near(hp0 - arm.hp, Game.auraBurn(g) * Game.AURA.BOSS_BURN * require("traits").bossHitMul(g), 1e-6, "one pulse")
    end,

    ["every lure bites a boss on its own timer"] = function(t)
        local g = atBoss(4, "spitfin")
        g.fireCooldown = math.huge
        local b = arrived(g)
        local al, ar = b.parts.arm_l, b.parts.arm_r
        local lx, ly, lw, lh = Boss.box(b, al)
        local rx, _, rw = Boss.box(b, ar)
        g.stats.lureCount, g.stats.lureSpin = 2, 0
        g.stats.lureOrbit = ((rx + rw / 2) - (lx + lw / 2)) / 2
        g.lureAngle = 0
        local p = g.player
        p.x = (lx + lw / 2 + rx + rw / 2) / 2 - p.w / 2
        p.y = ly + lh / 2 - p.h / 2
        H.run(g, 0.02)
        t.ok(al.hp < al.max and ar.hp < ar.max, "both lures bit, one arm each")
    end,

    -- Playtest (2026-11-29): "killing the boss should release a BIG cloud of meat".
    ["the beaten boss bursts into a big cloud of meat"] = function(t)
        local g = atBoss(4)
        local b = arrived(g)
        g.fireCooldown = math.huge
        breakGuards(b)
        b.parts.core.hp = 0.5
        b.open = 1                                   -- (open: the killing hit passes its armor by, bosskit.lua)
        local bx, by = b.cx, b.cy
        g.pickups = {}
        globOn(g, b.parts.core, 1)
        g:update(DT, {})
        local meat = 0
        for _, k in ipairs(g.pickups) do if k.kind == "meat" then meat = meat + 1 end end
        t.ok(meat >= Boss.DEFS.bloom.meat * Game.BOSS.CLOUD, "three times its meat (" .. meat .. ")")
        g.player.x, g.player.y = 10, g.world.zoneBottom - g.player.h     -- out of the way
        H.run(g, 0.5, {})
        local far = 0
        for _, k in ipairs(g.pickups) do
            far = math.max(far, math.sqrt((k.cx - bx) ^ 2 + (k.cy - by) ^ 2))
        end
        t.ok(far > 120, "flung wide (" .. math.floor(far) .. " px)")
    end,

    ["the next run starts without a boss"] = function(t)
        local g = atBoss(4)
        g.mode = "gameover"
        g:keypressed("return")
        t.eq(g.boss, nil)
        t.eq(g.mode, "playing")
    end,

    -- The rework (the user's playtest notes, 2026-11-29: dynamic attackers,
    -- complex patterns). Every one of every boss's core moves tells first.
    ["every core move of every boss tells before it fires"] = function(t)
        for _, kind in ipairs(PART_ORDER) do
            local def = Boss.DEFS[kind]
            for ph = 1, #def.core do
                for mi, m in ipairs(def.core[ph].moves) do
                    local world = Game.makeWorld(1)
                    local b = Boss.new(kind, world)
                    b.entering = 0
                    breakGuards(b)
                    b.parts.core.hp = b.parts.core.max * phaseFrac(def, ph)
                    b.phase, b.move, b.moveT, b.fired = ph, mi, 0, 0
                    local log = recorder(world)
                    step(b, log, m.tell - 0.05)
                    local what = kind .. " phase " .. ph .. " move " .. mi .. " (" .. m.kind .. ")"
                    t.eq(#log.fires, 0, what .. ": nothing during its tell")
                    t.ok(b.parts.core.tell, what .. ": the core shows its tell")
                end
            end
        end
    end,

    ["a pollen shot brakes to a stop, hangs, then turns on the creature"] = function(t)
        local s = { x = 100, y = 100, w = 9, h = 9, vx = 300, vy = 0,
            pat = { stop = 0.5, wait = 1.0, go = 320 } }
        local px, py = 0, 600
        local function run(sec)
            for _ = 1, math.floor(sec / DT + 0.5) do
                Boss.moveShot(s, DT, px, py, function() end)
                s.x, s.y = s.x + s.vx * DT, s.y + s.vy * DT
            end
        end
        run(0.6)
        px = s.x + s.w / 2                          -- the creature, straight below where it stopped
        t.near(math.sqrt(s.vx ^ 2 + s.vy ^ 2), 0, 1e-6, "stopped")
        local x, y = s.x, s.y
        run(0.3)
        t.near(s.x, x, 1e-6, "hanging")
        run(0.2)
        t.near(math.sqrt(s.vx ^ 2 + s.vy ^ 2), 320, 1e-6, "away again at its go speed")
        t.ok(s.vy > 300 and math.abs(s.vx) < 30, "at the creature")
    end,

    ["a shell bursts into a ring at its time"] = function(t)
        local s = { x = 200, y = 200, w = 18, h = 18, vx = 0, vy = 200,
            pat = { big = true, split = { t = 0.8, n = 10, speed = 250 } } }
        local kids = {}
        local burst = false
        for _ = 1, math.floor(1.0 / DT) do
            if Boss.moveShot(s, DT, 0, 0, function(x, y, a, v) kids[#kids + 1] = { a = a, v = v } end) then
                burst = true
                break
            end
        end
        t.ok(burst, "it burst")
        t.eq(#kids, 10)
        t.eq(kids[1].v, 250)
    end,

    ["a charge draws its lane at the creature, lunges down it, bursts and swims home"] = function(t)
        local world = Game.makeWorld(1)
        local b = Boss.new("bloom", world)
        b.entering = 0
        breakGuards(b)
        local def = Boss.DEFS.bloom
        b.parts.core.hp = b.parts.core.max * phaseFrac(def, 3)
        local ci
        for i, m in ipairs(def.core[3].moves) do if m.kind == "charge" then ci = i end end
        b.phase, b.move, b.moveT, b.fired = 3, ci, 0, 0
        b.cy = b.targetY                            -- arrived
        local log = recorder(world)
        log.ctx.px, log.ctx.py = world.w * 0.3, 560
        local homeY = b.cy
        step(b, log, DT)
        t.ok(b.lane, "a lane is drawn")
        t.near(b.lane.x1, world.w * 0.3, 1, "at the creature")
        step(b, log, def.core[3].moves[ci].tell - 2 * DT)
        t.near(b.cy, homeY, 1, "it waits out its tell")
        local deepest, bursts = b.cy, 0
        for _ = 1, math.floor(3 / DT) do
            step(b, log, DT)
            deepest = math.max(deepest, b.cy)
        end
        t.ok(deepest > homeY + 200, "it lunged down (" .. math.floor(deepest - homeY) .. " px)")
        t.ok(deepest <= world.zoneBottom, "its body stays in the water")
        for _, e in ipairs(log.events) do if e.kind == "bossslam" then bursts = bursts + 1 end end
        t.eq(bursts, 1, "it burst once")
        t.ok(#log.fires >= def.core[3].moves[ci].burst, "the burst's shots")
        t.ok(math.abs(b.cy - b.homeY) < 12, "home again")
        t.eq(b.lane, nil)
    end,

    ["a dive takes the Tidemother out of sight; it rises across the water"] = function(t)
        local world = Game.makeWorld(1)
        local b = Boss.new("tidemother", world)
        b.entering = 0
        breakGuards(b)
        local def = Boss.DEFS.tidemother
        local di
        for i, m in ipairs(def.core[1].moves) do if m.kind == "dive" then di = i end end
        b.phase, b.move, b.moveT, b.fired = 1, di, 0, 0
        local log = recorder(world)
        log.ctx.px = world.w * 0.25
        local x0 = b.cx
        local hidden = false
        for _ = 1, math.floor(3.5 / DT) do
            step(b, log, DT)
            if b.cy < 0 then hidden = true end
        end
        t.ok(hidden, "out of sight")
        t.ok(b.cx > world.w / 2, "it rose on the creature's far side")
        t.ok(math.abs(b.cx - x0) > 60, "somewhere else")
        t.ok(b.move ~= di, "and moved on")
    end,

    ["every boss roams and stays in the water"] = function(t)
        for _, kind in ipairs(PART_ORDER) do
            local world = Game.makeWorld(1)
            local b = Boss.new(kind, world)
            b.entering = 0
            local log = recorder(world)
            local lo, hi = math.huge, -math.huge
            for _ = 1, math.floor(14 / DT) do
                step(b, log, DT)
                lo, hi = math.min(lo, b.cx), math.max(hi, b.cx)
            end
            local half = Boss.DEFS[kind].frameW * b.S / 2
            t.ok(hi - lo > 150, kind .. " roams (" .. math.floor(hi - lo) .. " px)")
            t.ok(lo - half >= 0 and hi + half <= world.w, kind .. " stays in the water")
        end
    end,

    ["a boss fight never holds more than the cap of enemy shots"] = function(t)
        local g = atBoss(12)
        local b = arrived(g)
        g.fireCooldown = math.huge
        breakGuards(b)
        local most = 0
        for _ = 1, math.floor(20 / DT) do
            g:update(DT, {})
            if not g.boss then break end
            local n = 0
            for _, s in ipairs(g.bullets) do if s.owner == "alien" then n = n + 1 end end
            most = math.max(most, n)
        end
        t.ok(most > 30, "it fired (" .. most .. ")")
        t.ok(most <= Boss.SHOT_CAP, "at most " .. Boss.SHOT_CAP .. " (" .. most .. ")")
    end,

    -- (The owner, 2026-12-05: main.lua's pattern tints were keyed by retired
    -- bosses, so the three depth bosses fired plain magenta. The tints are
    -- fx_shots.lua's now.)
    ["every depth's boss tints its pattern shots its depth's colour"] = function(t)
        local f = assert(io.open(repoRoot() .. "/fx_shots.lua", "r"))
        local src = f:read("*a")
        f:close()
        local expr = src:match("\nfx%.PAT_TINT = ([^\r\n]+)")
        t.ok(expr, "fx_shots.lua sets fx.PAT_TINT")
        local make = assert(loadstring("return " .. expr))
        setfenv(make, { Boss = Boss, hex = function(s) return s end, fx = { EMBER = "ember" } })
        local tint = make()
        t.eq(tint[Boss.forDepth(1)], "#FFB8F0", "depth 1: petal pink")
        t.eq(tint[Boss.forDepth(2)], "ember", "depth 2: ember")
        t.eq(tint[Boss.forDepth(3)], "#E9CCFA", "depth 3: abyss violet")
        -- Each depth's boss, fought: the shots its patterns fire carry a tint
        -- the table knows.
        for depth = 1, 3 do
            local g = atBoss(depth * 4, nil, true)
            t.eq(g.boss.kind, Boss.forDepth(depth))
            local b = arrived(g)
            g.fireCooldown = math.huge
            -- (The Dread Squid's first act strikes with its arms in the dark;
            -- its gripping arms' sucker rings come from act 2, It Rises.)
            if b.rig == require("dreadsquid") then b.parts.eye.hp = b.parts.eye.max * 0.69 end
            local seen = 0
            for _ = 1, math.floor(30 / DT) do
                g.player.invulnerable = 999
                g:update(DT, {})
                if not g.boss then break end
                for _, s in ipairs(g.bullets) do
                    if s.owner == "alien" and s.pat and s.pat.tint then
                        seen = seen + 1
                        if not tint[s.pat.tint] then t.ok(false, "depth " .. depth .. ": no tint for " .. s.pat.tint) end
                    end
                end
                if seen > 20 then break end
            end
            t.ok(seen > 0, "depth " .. depth .. " (" .. b.kind .. ") fired pattern shots")
        end
    end,
    -- Boss length by health only (the owner, 2026-12-05; W5): each depth's
    -- boss is its parts' health times its HP_SCALE, set from the lab's boss
    -- step for about 100 / 140 / 180 s; Threat's Boss Fury and endless's
    -- growth still multiply that new base.
    ["boss health: the lab's scales on every part, Threat and endless on top"] = function(t)
        -- Each boss's parts at x1, by its module: the shipped gulper and Dread
        -- Squid (2026-12-06), and the old eel and squid behind the switches' off.
        local base = { jelly = 450, eel = 1000, squid = 1900, gulper = 810, dreadsquid = 3840 }
        local mod = {}
        for name in pairs(base) do mod[name] = require(name) end
        local function total(g)
            local s = 0
            for _, p in ipairs(g.boss.list) do s = s + p.max end
            return s
        end
        local function start(g, kind, on)
            H.switched({ GULPER = on, DREAD = on }, Game.startBoss, g, kind)
            for name, m in pairs(mod) do if g.boss.rig == m then return name end end
            error("no module for " .. kind)
        end
        for _, on in ipairs({ true, false }) do
            local scales = {}
            for _, kind in ipairs(Boss.ORDER) do
                local g = H.startAtWave(4)
                local name = start(g, kind, on)
                t.eq(name, ({ jelly = "jelly", eel = on and "gulper" or "eel", squid = on and "dreadsquid" or "squid" })[kind])
                t.near(total(g), base[name] * mod[name].HP_SCALE, 1e-6, name .. " at x1 times its scale")
                t.ok(mod[name].HP_SCALE > 1, name .. ": scaled up from the old fights")
                scales[#scales + 1] = base[name] * mod[name].HP_SCALE
                local fury = H.startAtWave(4)
                fury.threatRules.bossHp = 1.3
                start(fury, kind, on)
                t.near(total(fury), 1.3 * base[name] * mod[name].HP_SCALE, 1e-6, name .. ": Boss Fury on top")
            end
            t.ok(scales[1] < scales[2] and scales[2] < scales[3], "each depth's boss sturdier than the last")
        end
        -- Endless: wave 16 brings the jelly round again at 16/4 = 4x.
        local g = H.startAtWave(16)
        g.budgetLeft, g.aliens = 0, {}
        Game.startBoss(g)
        t.eq(g.boss.kind, "jelly")
        t.near(total(g), 4 * base.jelly * mod.jelly.HP_SCALE, 1e-6, "endless's growth on the new base")
    end,
}
