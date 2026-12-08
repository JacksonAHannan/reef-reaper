-- Reef Reaper -- developer cheats for playtesting (F1 toggles them in
-- main.lua). Pure Lua: each acts on a game (game.lua state) through the same
-- paths play uses where it can, so what they set up behaves like the real
-- thing. Each returns a short label for the on-screen note, or nil when it
-- does not apply right now.

local Boss = require("boss")
local Creatures = require("creatures")

local Dev = {}

-- Nothing can hurt the creature (game.lua's hurtPlayer checks devGod).
function Dev.toggleGod(g)
    g.devGod = not g.devGod
    return g.devGod and "GOD MODE ON" or "GOD MODE OFF"
end

-- Break every guard and armour part (first press), then take a quarter of
-- the core's health per press; kill = true finishes it. Damage arrives as a
-- player glob on the part, so the hit, the payout and the win run as usual.
function Dev.hurtBoss(g, kill)
    local b = g.boss
    if not b or g.mode ~= "playing" then return nil end
    if b.entering > 0 then b.entering, b.cy = 0, b.targetY end      -- skip the entrance
    local core = b.parts.core
    local guards = false
    for _, p in ipairs(b.list) do
        if not p.core and not p.dead then
            p.hp, p.dead, p.tell = 0, true, false
            guards = true
        end
    end
    if guards and not kill then return "BOSS GUARDS BROKEN" end
    local x, y, w, h = Boss.box(b, core)
    local dmg = kill and (core.hp + 1) or math.max(core.max * 0.25, 1)
    -- (A rigged boss's core may take a share of a hit, and a creature its
    -- own share at a boss (the Harpoon Eel's at the squids, game.lua
    -- Game.bossCut): the glob carries enough that the core loses what is
    -- promised. Without the creature's share a kill left the Dread Squid's
    -- eye at 10%, its Embrace shielding it from every press after: the
    -- screen walk stalled there, 2026-12-06. Its armor, bosskit.lua, is
    -- opened, so the hit passes it by.)
    local mul = (b.rig and b.rig.damageMul) and b.rig.damageMul(b, core) or 1
    mul = mul * require("game").bossCut(g, b)
    dmg = dmg / math.max(mul, 1e-6)
    if b.rig then b.open = math.max(b.open or 0, 0.5) end
    g.bullets[#g.bullets + 1] = { x = x + w / 2 - 4, y = y + h / 2 - 4, w = 8, h = 8, owner = "player",
        vx = 0, vy = 0, damage = dmg }
    return kill and "BOSS KILLED" or "BOSS CORE -25%"
end

-- End the current wave (or kill the boss): the run moves on as usual.
function Dev.clearWave(g)
    if g.mode ~= "playing" then return nil end
    if g.boss then return Dev.hurtBoss(g, true) end
    g.budgetLeft, g.aliens = 0, {}
    g.championFor, g.championAt = g.wave, nil        -- (its champion skipped too: champions.lua)
    for i = #g.bullets, 1, -1 do
        if g.bullets[i].owner == "alien" then table.remove(g.bullets, i) end
    end
    return "WAVE CLEARED"
end

-- Jump to the next boss: start the wave that closes this depth (or the next
-- depth, if this one's boss is beaten), then clear it so the boss arrives.
-- Mutations, trophies and banked levels are kept.
function Dev.nextBoss(g, every, last)
    every, last = every or 4, last or 12
    if g.boss or not (g.mode == "playing" or g.mode == "waveclear") then return nil end
    local target = math.ceil(math.max(1, g.wave) / every) * every
    if g.bossWave == target or (target == g.wave and g.mode == "waveclear" and g.bossWave == target) then
        target = target + every
    end
    if target > last then return nil end
    if target ~= g.wave then
        local banked, due, molt, spoils = g.levelsBanked, g.bossPickDue, g.moltPickDue, g.spoilsPickDue
        local trophies, keys = g.trophyPicks, g.keystoneSpoils     -- (a boss's trophies: trophies.lua)
        g.mode, g.wave, g.bullets = "draft", target - 1, {}
        g.levelsBanked, g.bossPickDue, g.moltPickDue, g.spoilsPickDue = 0, false, false, false
        g.trophyPicks, g.keystoneSpoils = nil, nil
        g.draft = { kind = "boss", offers = {} }
        g:draftSkip()                                   -- the picks end: the shop, then the tide
        if g.mode == "shop" then g:shopLeave() end
        if g.mode == "tide" then g:chooseTide(1) end    -- Calm Waters: starts wave `target`
        g.levelsBanked, g.bossPickDue, g.moltPickDue, g.spoilsPickDue = banked, due, molt, spoils
        g.trophyPicks, g.keystoneSpoils = trophies, keys
    end
    if g.mode == "playing" then Dev.clearWave(g) end
    return "TO WAVE " .. target .. " BOSS"
end

-- Bank a level: one more mutation pick when the wave ends.
function Dev.levelUp(g)
    if g.mode == "title" or g.mode == "gameover" or g.mode == "victory" then return nil end
    g.levelsBanked = (g.levelsBanked or 0) + 1
    return "+1 LEVEL (" .. g.levelsBanked .. " BANKED)"
end

-- Full chitin, Jaw charges and dashes.
function Dev.refill(g)
    if not g.stats or g.mode == "title" then return nil end
    g.hp, g.chitin, g.hpDebt, g.chitinDebt = g.stats.hpMax, g.stats.chitinMax, nil, nil
    if Creatures.get(g.creatureId).jaw then g.bombCharges = g.stats.bombMax end   -- a creature with a Jaw
    g.dashCharges = g.stats.dashCharges
    return "CHITIN, JAW AND DASHES FULL"
end

-- The simulation speeds main.lua cycles through.
Dev.SPEEDS = { 1, 3, 0.25 }

function Dev.nextSpeed(current)
    for i, s in ipairs(Dev.SPEEDS) do
        if s == current then return Dev.SPEEDS[i % #Dev.SPEEDS + 1] end
    end
    return 1
end

-- The keys (F1 itself toggles dev mode in main.lua).
Dev.KEYS = {
    { key = "f2", short = "GOD", label = "GOD MODE" },
    { key = "f3", short = "CLEAR", label = "CLEAR WAVE / KILL BOSS" },
    { key = "f4", short = "BOSS", label = "NEXT BOSS" },
    { key = "f5", short = "+LV", label = "+1 LEVEL" },
    { key = "f6", short = "REFILL", label = "REFILL" },
    { key = "f7", short = "HURT", label = "HURT BOSS" },
    { key = "f8", short = "SPEED", label = "SPEED" },
    { key = "f9", short = "+500 PEARLS", label = "+500 PEARLS (saved to the profile)" },
    { key = "f10", short = "ALL CREATURES", label = "UNLOCK EVERY CREATURE (this session)" },
    { key = "f12", short = "OLD BOSS", label = "THE OLD EEL AND SQUID IN PLACE OF THE GULPER AND THE DREAD SQUID (or back)" },
}

return Dev
