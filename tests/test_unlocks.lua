-- Creature unlocks (Phase 5): later creatures open from profile milestones.
local Game = require("game")
local Creatures = require("creatures")
local Save = require("save")
local Milestones = require("milestones")
local Boss = require("boss")
local H = love.filesystem.load("helpers.lua")()

local function run(t)
    t = t or {}
    return { wavesCleared = t.waves or 0, bosses = t.bosses or 0, kills = t.kills or 0, bestChain = 0,
        time = 100, result = t.result or "dead", beaten = t.beaten }
end

-- A real run that has just killed depth's boss, whichever leads that depth.
local function beatDepth(t, depth)
    local Dev = require("dev")
    local g = H.startAtWave(depth * 4)
    g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
    g:update(H.DT, {})
    g.waveTimer = 0
    g:update(H.DT, {})
    t.ok(g.boss, "depth " .. depth .. "'s boss arrived")
    t.eq(g.boss.kind, Boss.forDepth(depth))
    g.boss.entering = 0
    g.player.invulnerable = 99
    for _ = 1, 600 do
        if not g.boss then break end
        Dev.hurtBoss(g, true)
        g:update(H.DT, {})
    end
    t.ok(not g.boss, "depth " .. depth .. "'s boss beaten")
    return g
end

local function claimed(p)
    local set = {}
    for _, m in ipairs(Milestones.claim(p)) do set[m.id] = true end
    return set
end

return {
    ["a new profile opens the Spitfin and the Harpoon Eel only"] = function(t)
        local open = Creatures.unlocked(Save.defaults())
        t.ok(open.spitfin and open.harpoon_eel)
        for _, id in ipairs({ "moray", "glass_medusa", "deepshell", "anglerfish" }) do
            t.ok(not open[id], id .. " starts locked")
            t.ok(not Creatures.unlockText(id):find("^creature%."), id .. " says how to unlock it")
        end
        local all = Creatures.unlocked(nil)
        for _, id in ipairs(Creatures.ORDER) do t.ok(all[id], "no profile: " .. id .. " open") end
    end,

    ["each milestone opens its creature"] = function(t)
        local p = Save.defaults()
        -- In order of difficulty: Moray, Anglerfish, Glass Medusa, Deepshell.
        Save.record(p, run({ waves = 4, bosses = 1, beaten = { bloom = true }, kills = 5000 }), 0)
        t.ok(Creatures.unlocked(p).moray, "the Bloom Matriarch opens the Moray")
        t.ok(not Creatures.unlocked(p).glass_medusa, "fish eaten no longer open the Glass Medusa")
        Save.record(p, run({ waves = 8, bosses = 2, beaten = { bloom = true, shellwarden = true } }), 0)
        t.ok(Creatures.unlocked(p).anglerfish, "the Shellwarden opens the Anglerfish")
        t.ok(not Creatures.unlocked(p).glass_medusa, "wave 8 is not enough for the Glass Medusa")
        t.ok(not Creatures.unlocked(p).deepshell)
        Save.record(p, run({ waves = 9, bosses = 2, beaten = { bloom = true, shellwarden = true } }), 0)
        t.ok(Creatures.unlocked(p).glass_medusa, "clearing wave 9 opens the Glass Medusa")
        t.ok(not Creatures.unlocked(p).deepshell, "the Deepshell waits for a win")
        Save.record(p, run({ waves = 12, bosses = 3, result = "won",
            beaten = { bloom = true, shellwarden = true, tidemother = true } }), 0)
        t.ok(Creatures.unlocked(p).deepshell, "a win opens the Deepshell")
        t.eq(p.beat.bloom, 4, "four runs beat the Bloom Matriarch")
    end,

    ["a new profile earns each depth's creature and keystone by beating its boss"] = function(t)
        local p = Save.defaults()
        local g = beatDepth(t, 1)
        Save.record(p, g.run, 0, "spitfin")
        t.ok(Creatures.unlocked(p).moray, "the first depth's boss opens the Moray")
        t.ok(not Creatures.unlocked(p).anglerfish, "and only the Moray")
        t.ok(not claimed(p).shellbreaker, "Gulper's Bane waits for the second depth")
        g = beatDepth(t, 2)
        Save.record(p, g.run, 0, "spitfin")
        t.ok(Creatures.unlocked(p).anglerfish, "the second depth's boss opens the Anglerfish")
        t.ok(claimed(p).shellbreaker, "and reaches Gulper's Bane")
        t.ok(not Milestones.lockedKeystones(p).meat_shield, "which opens the Meat Shield")
        t.ok(not Creatures.unlocked(p).deepshell, "the Deepshell waits for a win")
        -- Saved and read back.
        local q = Save.parse(Save.serialize(p))
        t.ok(Creatures.unlocked(q).moray and Creatures.unlocked(q).anglerfish)
        t.eq(#Milestones.claim(q), 0, "claimed once")
    end,

    ["a new profile that wins a run has every creature"] = function(t)
        local g = beatDepth(t, 3)
        H.run(g, Game.BOSS_CLEAR_DELAY + 0.1)
        t.eq(g.run.result, "won", "the third depth's boss wins the run")
        local p = Save.defaults()
        -- The run's three bosses, as a whole run records them.
        for depth = 1, 3 do g.run.beaten[Boss.forDepth(depth)] = true end
        t.eq(g.run.wavesCleared, Game.LAST_WAVE)
        Save.record(p, g.run, 0, "spitfin")
        local open = Creatures.unlocked(p)
        for _, id in ipairs(Creatures.ORDER) do t.ok(open[id], id .. " open: Every Predator can be reached") end
        local got = claimed(p)
        t.ok(got.shellbreaker and got.apex)
    end,

    ["a profile that beat a retired boss keeps that depth's credit"] = function(t)
        local head = "version = " .. Save.VERSION .. "\nfish = 5\n"
        local p = Save.parse(head .. "beat.bloom = 1\n")
        t.ok(Creatures.unlocked(p).moray, "the Bloom opens the Moray still")
        t.ok(not Creatures.unlocked(p).anglerfish)
        t.ok(not claimed(p).shellbreaker)
        p = Save.parse(head .. "beat.shellwarden = 2\n")
        t.ok(Creatures.unlocked(p).anglerfish, "the Shellwarden opens the Anglerfish still")
        t.ok(claimed(p).shellbreaker, "and Gulper's Bane")
        p = Save.parse(head .. "beat.shellwarden = 1\nmilestone.shellbreaker = 1\n")
        t.ok(not claimed(p).shellbreaker, "already claimed: not paid again")
        t.ok(not Milestones.lockedKeystones(p).meat_shield)
        for depth, ids in ipairs(Boss.RETIRED) do
            for _, id in ipairs(ids) do
                local q = Save.defaults()
                q.beat[id] = 1
                for d = 1, 3 do t.eq(Boss.beaten(q, d), d == depth, id .. " at depth " .. d) end
            end
        end
    end,

    -- (The owner, 2026-12-05: Shell Breaker, which now means beating the
    -- Rift Gulper, renamed; profiles keep it by its id.)
    ["the second depth's milestone is Gulper's Bane, still saved as shellbreaker"] = function(t)
        local m = Milestones.BY_ID.shellbreaker
        t.eq(Milestones.name(m), "Gulper's Bane")
        t.eq(m.keystone, "meat_shield", "the same keystone")
        local p = Save.parse("version = " .. Save.VERSION .. "\nmilestone.shellbreaker = 1\n")
        t.ok(Milestones.done(p, m), "a profile that claimed it keeps it")
        t.ok(not Milestones.lockedKeystones(p).meat_shield)
        for _, other in ipairs(Milestones.LIST) do
            t.ok(Milestones.name(other) ~= "Shell Breaker", "the old name is gone")
        end
    end,

    ["unlock and milestone texts name the bosses that lead the depths"] = function(t)
        local function name(depth) return Boss.name(Boss.forDepth(depth)) end
        t.eq(Creatures.unlockText("moray"), "BEAT THE " .. name(1):upper())
        t.eq(Creatures.unlockText("anglerfish"), "BEAT THE " .. name(2):upper())
        -- (Gulper's Bane names no boss: boss names are the owner's to set.)
        local bane = Milestones.text(Milestones.BY_ID.shellbreaker)
        t.eq(bane, "Beat the second boss.")
        for depth = 1, 3 do t.ok(not bane:find(name(depth), 1, true), "it does not name " .. name(depth)) end
        local texts = {}
        for _, m in ipairs(Milestones.LIST) do texts[#texts + 1] = Milestones.text(m) end
        for _, id in ipairs(Creatures.ORDER) do
            local u = Creatures.get(id).unlock
            if u then texts[#texts + 1] = Creatures.unlockText(id) end
        end
        for _, ids in ipairs(Boss.RETIRED) do
            for _, id in ipairs(ids) do
                local old = Boss.name(id):upper()
                for _, text in ipairs(texts) do t.ok(not text:upper():find(old, 1, true), text) end
            end
        end
    end,

    ["a creature already played stays open after the reorder"] = function(t)
        local p = Save.defaults()
        p.creature.deepshell = { runs = 3, wins = 0, bestWave = 6, threat = 0, prestige = 0 }
        t.ok(Creatures.unlocked(p).deepshell, "played before: still open")
        t.ok(not Creatures.unlocked(p).glass_medusa, "never played and not earned: closed")
    end,

    ["fish totals and bosses beaten survive a save"] = function(t)
        local p = Save.defaults()
        Save.record(p, run({ kills = 40, bosses = 1, beaten = { bloom = true } }), 0)
        local q = Save.parse(Save.serialize(p))
        t.eq(q.fish, 40); t.eq(q.beat.bloom, 1)
    end,

    ["an older profile keeps what it earned"] = function(t)
        local p = Save.parse("version = 1\nbosses = 2\nbest.kills = 300\nbest.wave = 5\n")
        t.eq(p.beat.bloom, 1, "any boss beaten means the Bloom Matriarch was")
        t.eq(p.fish, 300, "the best run is a floor for the fish total")
        t.ok(Creatures.unlocked(p).moray)
        local q = Save.parse("version = 1\nfish = 12\nbest.kills = 300\n")
        t.eq(q.fish, 12, "a newer profile is taken as it is")
    end,

    ["a locked creature can be looked at but not played"] = function(t)
        local g = Game.new({ seed = 1 })
        g:setUnlocked(Creatures.unlocked(Save.defaults()))
        t.ok(g:setCreature("moray"), "it can be chosen")
        g:keypressed("return")
        t.eq(g.mode, "title", "but not started")
        t.ok(H.hasEvent(g, "locked"))
        g:setCreature("spitfin")
        g:keypressed("return")
        t.eq(g.mode, "playing")
    end,

    ["a run records which bosses it beat"] = function(t)
        local Boss = require("boss")
        local g = H.startAtWave(4)
        g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
        g:update(H.DT, {})
        g.waveTimer = 0
        g:update(H.DT, {})
        local b = g.boss
        b.entering, b.cy = 0, b.targetY
        for _, part in ipairs(b.list) do if not part.core then part.hp, part.dead = 0, true end end
        b.parts.core.hp = 0.5
        b.open = 1                                   -- (open: the killing hit passes its armor by, bosskit.lua)
        local x, y, w, h = Boss.box(b, b.parts.core)
        g.player.invulnerable = 99
        g.bullets = { { x = x + w / 2 - 4, y = y + h / 2 - 4, w = 8, h = 8, owner = "player", vx = 0, vy = 0, damage = 10 } }
        g:update(H.DT, {})
        t.ok(g.run.beaten and g.run.beaten[Boss.ORDER[1]], "the first depth's boss is recorded")
    end,
}
