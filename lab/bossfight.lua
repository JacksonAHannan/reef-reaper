-- Reef Reaper -- the lab's boss step (`lovec lab boss`; the owner's pick,
-- 2026-12-02: "a lab step measuring each creature on each boss, played its
-- own way"). Each creature, with the ladder's build at the boss's wave, fights
-- each depth's boss, untouchable, for at most CAP s: the shipped gulper and
-- Dread Squid (2026-12-06), and the old eel and squid beside them (boss.lua
-- Boss.GULPER and Boss.DREAD off for those fights alone).
--
-- Deterministic, not bot play (the bot is for bugs only): a fixed script.
--   * It holds a place below the boss's core, just inside its dash's reach
--     (the lab's HOLD; the Anglerfish inside its glow), swimming back to it
--     after each dash.
--   * Every DASH_EVERY s, with a dash to spend, it dashes at the core (the
--     bite, the Tiger's snap); a creature whose dash is its weapon
--     (the Tiger) as soon as a charge is ready. The Deepshell instead dashes through the
--     nearest enemy shot within its dash's reach when there is one (it
--     swallows shots: its shells).
--   * It uses the Jaw whenever it has a charge (the Moray's, the Eel's gorge).
-- Measured: the seconds to beat the boss (or CAP), the boss's health lost a
-- second, and the game's own damage credits a second by source.

local B = {}

B.DT = 1 / 120
B.CAP = 600                                            -- (the bosses aim at about 100 / 140 / 180 s now: 2026-12-05)
B.DASH_EVERY = 1.2
B.DASH_EVERY_WEAPON = 0.35                             -- (as soon as a charge is ready: the dash is its weapon)
B.HOLD, B.HOLD_AURA = 0.8, 0.7
-- Each depth's boss: the wave it closes and its kind (the eel's and the
-- squid's twice: "eel" and "squid" are the old ones, the switches off).
B.BOSSES = { { id = "jelly", wave = 4 }, { id = "eel", wave = 8 }, { id = "gulper", wave = 8, kind = "eel", gulper = true },
    { id = "squid", wave = 12 }, { id = "dread", wave = 12, kind = "squid", dread = true } }
B.CAP_FOR = {}                                         -- (a boss's own cap, if one needs it)

local Game, Boss

-- One fight. build: { cards = { { id, tier } ... }, buffs = { [kind] = n }, levels = n }.
function B.fight(M, creature, fight, build, seed)
    Game, Boss = require("game"), require("boss")
    local g = M.start(creature, fight.wave, build, seed)
    g.level = 1 + (build.levels or 0)                  -- (the glow grows with it)
    Game.applyUpgrades(g)
    local was = { Boss.GULPER, Boss.DREAD }
    Boss.GULPER = fight.gulper or false
    Boss.DREAD = fight.dread or false
    local ok, err = pcall(Game.startBoss, g, fight.kind or fight.id)
    Boss.GULPER, Boss.DREAD = was[1], was[2]
    if not ok then error(err, 0) end
    local b = g.boss
    local p = g.player
    local DT = B.DT
    for _ = 1, math.floor(5 / DT) do                   -- (its entrance)
        if (b.entering or 0) <= 0 then break end
        p.invulnerable = 1
        g:update(DT, {})
    end
    local core = b.parts.core
    local total = 0
    for _, part in ipairs(b.list) do total = total + part.hp end
    g.run.damage = {}
    local hold = B.HOLD * g.stats.dashDistance
    if creature == "anglerfish" then hold = math.min(hold, B.HOLD_AURA * Game.auraReach(g)) end
    local absorbs = g.absorbs
    -- A creature whose dash is its weapon (no spit, no glow, no Jaw of its
    -- own: the Harpoon Eel) dashes whenever a charge is ready.
    local def = require("creatures").get(creature)
    local every = (B.EAGER or (def.weapon == "none" and not def.aura and not def.jawWeapon)) and B.DASH_EVERY_WEAPON
        or B.DASH_EVERY                                    -- (B.EAGER: every creature dashes whenever it can)
    local t, dashT, beaten = 0, every, nil
    local cap = B.CAP_FOR[fight.id] or B.CAP
    while t < cap do
        p.invulnerable = 1e9
        if (g.shields or 0) <= 0 then g.shields = g.stats.shieldMax end
        if g.mode == "rescue" then g.mode, g.shields = "playing", g.stats.shieldMax end
        local input = {}
        if g.boss and not core.dead then
            local px, py, pw, ph = Boss.box(b, core)
            local tx, ty = px + pw / 2, py + ph / 2
            local hx, hy = tx, math.min(g.world.zoneBottom - p.h, py + ph + hold)
            local cx, cy = p.x + p.w / 2, p.y + p.h / 2
            dashT = dashT - DT
            local aimX, aimY
            if absorbs and (g.dashCharges or 0) >= 1 then
                -- the nearest enemy shot in reach: through it
                local best, bd = nil, (0.8 * g.stats.dashDistance) ^ 2
                for _, s in ipairs(g.bullets) do
                    if s.owner == "alien" then
                        local d = (s.x + s.w / 2 - cx) ^ 2 + (s.y + s.h / 2 - cy) ^ 2
                        if d < bd then best, bd = s, d end
                    end
                end
                if best then aimX, aimY = best.x + best.w / 2, best.y + best.h / 2 end
            end
            if not aimX and dashT <= 0 and (g.dashCharges or 0) >= 1 then aimX, aimY = tx, ty end
            if aimX then
                local dx, dy = aimX - cx, aimY - cy
                local d = math.max(1e-6, math.sqrt(dx * dx + dy * dy))
                input.moveX, input.moveY, input.dash = dx / d, dy / d, true
                dashT = every
            elseif (p.dashTimer or 0) <= 0 then
                local dx, dy = hx - cx, hy - cy
                local d = math.sqrt(dx * dx + dy * dy)
                if d > 6 then input.moveX, input.moveY = dx / d, dy / d end
            end
            if (g.bombCharges or 0) >= 1 then input.bomb = true end
        end
        if b.embrace and (g.dashCharges or 0) >= 1 and (p.dashTimer or 0) <= 0 then   -- (the Embrace: bite the eye)
            local dx, dy = b.cx - (p.x + p.w / 2), b.cy - (p.y + p.h / 2)
            local d = math.max(1e-6, math.sqrt(dx * dx + dy * dy))
            input.moveX, input.moveY, input.dash = dx / d, dy / d, true
        end
        g:update(DT, input)
        t = t + DT
        if not g.boss or g.mode ~= "playing" then beaten = t; break end
    end
    local by, dealt = {}, 0
    for k, v in pairs(g.run.damage or {}) do
        dealt = dealt + v
        by[k] = v / t
    end
    return { time = beaten or cap, beaten = beaten ~= nil, dps = dealt / t, by = by, hp = total }
end

return B
