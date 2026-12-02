-- Creature unlocks (Phase 5): later creatures open from profile milestones.
local Game = require("game")
local Creatures = require("creatures")
local Save = require("save")
local H = love.filesystem.load("helpers.lua")()

local function run(t)
    t = t or {}
    return { wavesCleared = t.waves or 0, bosses = t.bosses or 0, kills = t.kills or 0, bestChain = 0,
        time = 100, result = t.result or "dead", beaten = t.beaten }
end

return {
    ["a new profile opens the Spitfin and the Harpoon Eel only"] = function(t)
        local open = Creatures.unlocked(Save.defaults())
        t.ok(open.spitfin and open.harpoon_eel)
        for _, id in ipairs({ "moray", "glass_medusa", "deepshell", "anglerfish" }) do
            t.ok(not open[id], id .. " starts locked")
            t.ok(Creatures.get(id).unlock.text, id .. " says how to unlock it")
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
