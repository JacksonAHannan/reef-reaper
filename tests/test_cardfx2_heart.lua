-- The card expansion's Heart (cardfx2.lua; research/card-expansion.md): one
-- big pulse every few seconds.
local CardFx = require("cardfx")
local X = require("cardfx2")
local Marks = require("marks")
local Pool = require("pool")
local Game = require("game")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function fish(g, cx, cy, hp, max)
    local a = { type = "drone", hp = hp or 50, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    a.maxHp = max or a.hp
    g.aliens[#g.aliens + 1] = a
    return a
end
local function with(id, tier, creature)
    local g = H.started(1, creature)
    H.calm(g)
    g.aliens, g.bullets, g.budgetLeft = {}, {}, 99
    g.fireCooldown = math.huge
    Pool.take(g, id)
    for _ = 2, tier or 1 do Pool.upgrade(g, id) end
    Game.applyUpgrades(g)
    return g
end
local function repeatFor(seconds, fn)
    for _ = 1, math.floor(seconds / DT + 0.5) do fn(DT) end
end
local function at(g) local p = g.player; return p.x + p.w / 2, p.y + p.h / 2 end
local function beat(g, seconds) repeatFor(seconds, function(dt) X.tick(g, dt) end) end
local function spores(g)
    local n = 0
    for _, b in ipairs(g.bullets) do if b.spore then n = n + 1 end end
    return n
end
-- Every Heart card's period by tier (W80: the owner, 2026-12-08, twice as
-- often as before), from the table its clock reads.
local PERIODS = {
    anemone = { 6, 6, 6 }, vampire_squid = { 6, 5, 5 }, hydrothermal_vent = { 4, 3, 3 }, acid_rain = { 5, 4, 4 },
    flare_gland = { 3, 2.5, 2.5 }, leviathans_call = { 5, 4, 4 }, hatchlings = { 7.5, 7.5, 7.5 },
    spore_storm = { 2, 1.5, 1.5 }, maelstrom = { 5, 5, 5 }, pounding_heart = { 3, 2.5, 2.5 }, reef_heart = { 5, 4, 4 },
    coral_heart = { 10, 8, 8 }, sea_wasp = { 4, 4, 4 }, plague_heart = { 5, 3.5, 3.5 }, bile_heart = { 4, 4, 4 },
    meltdown = { 6, 4.5, 4.5 }, thunderheart = { 3.5, 3.5, 3.5 }, lighthouse = { 5, 4, 4 }, bloom_heart = { 4, 4, 4 },
    puppet_heart = { 5, 3.5, 3.5 }, ink_heart = { 4, 4, 4 }, tidal_heart = { 4, 3, 3 }, blood_pulse = { 4, 4, 4 },
    killing_beat = { 5, 3.5, 3.5 }, pearl_heart = { 7.5, 6, 6 }, clam_heart = { 6, 4.5, 4.5 },
}
local function period(id, n)
    local P, T = CardFx.P, require("arsenal").T
    local own = { acid_rain = P.rain, hatchlings = P.hatchery, spore_storm = P.storm, pounding_heart = P.beat,
        coral_heart = P.coral }
    local row = X.HEART[id] or own[id] or T[id]
    local e = row.every
    if type(e) == "table" then return e[n] end
    return e
end
local function enemyShots(g)
    local n = 0
    for _, b in ipairs(g.bullets) do if b.owner == "alien" then n = n + 1 end end
    return n
end

return {
    ["every Heart card pulses at its halved period, and each of its texts says so"] = function(t)
        local Cards, Lang = require("cards"), require("lang")
        local n = 0
        for _, id in ipairs(Cards.ORDER) do
            if Cards.DEFS[id].part == "HEART" then
                n = n + 1
                t.ok(PERIODS[id], id .. " is listed")
                for tier = 1, 3 do
                    t.eq(period(id, tier), PERIODS[id][tier], id .. " " .. tier)
                    local said = Lang.t("card." .. id .. ".text." .. tier):match("[Ee]very ([%d.]+) s")
                    t.eq(tonumber(said), PERIODS[id][tier], id .. "'s text at " .. tier)
                    if Lang.has("card." .. id .. ".short." .. tier) then
                        said = Lang.t("card." .. id .. ".short." .. tier):match("[Ee]very ([%d.]+) s")
                        t.eq(tonumber(said), PERIODS[id][tier], id .. "'s short text at " .. tier)
                    end
                end
            end
        end
        t.eq(n, 26, "the Heart's cards")
    end,

    ["Sea Wasp: every 4 s, venom round you"] = function(t)
        local g = with("sea_wasp", 1)
        local x, y = at(g)
        local a = fish(g, x + 100, y)
        beat(g, 3.9)
        t.eq(a.venomStacks, nil)
        beat(g, 0.2)
        t.eq(a.venomStacks, 3)
    end,

    ["Plague Heart: every 5 s, poisoned fish pass a stack on"] = function(t)
        local g = with("plague_heart", 1)
        local a, b = fish(g, 300, 200), fish(g, 360, 200)
        Marks.poison(g, a, 2)
        beat(g, 5.05)
        t.eq(b.venomStacks, 1)
    end,

    ["Bile Heart: every 4 s, an acid pool round you"] = function(t)
        local g = with("bile_heart", 1)
        local n = #g.trait.pools
        beat(g, 4.05)
        t.ok(#g.trait.pools >= n + 1)
    end,

    ["Meltdown: every 6 s, corroded fish take half a hit a stack"] = function(t)
        local g = with("meltdown", 1)
        local a = fish(g, 300, 200, 100)
        Marks.corrode(g, a, 4, 99)
        beat(g, 6.05)
        t.ok(a.hp < 100)
    end,

    ["Thunderheart: every 3.5 s, the 3 fish nearest you are struck and paralysed"] = function(t)
        local g = with("thunderheart", 1)
        local x, y = at(g)
        local list = {}
        for k = 1, 4 do list[k] = fish(g, x + k * 50, y - 100, 100) end
        beat(g, 3.55)
        local hit = 0
        for _, a in ipairs(list) do if a.hp < 100 then hit = hit + 1 end end
        t.eq(hit, 3)
        t.ok((list[1].para or 0) > 0)
    end,

    ["Lighthouse: every 5 s, a beam sweeps once round, hitting each fish once"] = function(t)
        local g = with("lighthouse", 1)
        local x, y = at(g)
        local a, b = fish(g, x + 200, y, 100), fish(g, x - 200, y - 50, 100)
        beat(g, 5.05)
        beat(g, 1.1)
        t.ok(a.hp < 100 and b.hp < 100, "both crossed")
        local hp = a.hp
        beat(g, 1)
        t.eq(a.hp, hp, "once a sweep")
        t.eq(g.cardfx2.beam, nil, "the sweep is over")
    end,

    ["Bloom Heart: every 4 s, spores burst at the thickest school"] = function(t)
        local g = with("bloom_heart", 1)
        fish(g, 300, 200); fish(g, 330, 200)
        beat(g, 4.05)
        t.eq(spores(g), 6)
    end,

    ["Puppet Heart: every 5 s, the healthiest fish near you turns"] = function(t)
        local g = with("puppet_heart", 1)
        local x, y = at(g)
        local weak, strong = fish(g, x + 50, y - 100, 10), fish(g, x - 50, y - 100, 90)
        beat(g, 5.05)
        t.ok(strong.frenzy and not weak.frenzy)
    end,

    ["Ink Heart: every 4 s, fish round you can't aim"] = function(t)
        local g = with("ink_heart", 1)
        local x, y = at(g)
        local a = fish(g, x + 100, y)
        beat(g, 4.05)
        t.ok(Marks.inked(a))
    end,

    ["Tidal Heart: every 4 s, a dash back"] = function(t)
        local g = with("tidal_heart", 1)
        g.dashRegen = { g.stats.dashCooldown }
        g.regrowDashes = nil
        beat(g, 3.99)
        g.dashRegen = { g.stats.dashCooldown }
        beat(g, 0.05)
        t.near(g.dashRegen[1], 0, 1e-9)
    end,

    ["Blood Pulse: every 4 s, fish round you bleed"] = function(t)
        local g = with("blood_pulse", 1)
        local x, y = at(g)
        local a = fish(g, x + 100, y)
        beat(g, 4.05)
        t.eq(a.bleedStacks, 2)
    end,

    ["Killing Beat: every 5 s, the next dash bite kills a fish below half health"] = function(t)
        local g = with("killing_beat", 1)
        local a = fish(g, 300, 200, 20, 50)
        CardFx.dashBit(g, a)
        t.ok(not a.dead, "not ready yet")
        beat(g, 5.05)
        CardFx.dashBit(g, a)
        t.ok(a.dead)
    end,

    ["Pearl Heart: every 7.5 s, a shell"] = function(t)
        local g = with("pearl_heart", 1)
        g.shellCharges = 0
        beat(g, 7.55)
        t.eq(g.shellCharges, 1)
    end,

    ["Clam Heart: every 6 s you shut: untouchable, and shots that touch you load shells"] = function(t)
        local g = with("clam_heart", 1)
        local x, y = at(g)
        g.shellCharges = 0
        beat(g, 6.05)
        t.ok(g.player.invulnerable > 0.5)
        g.bullets[#g.bullets + 1] = { x = x - 4, y = y - 4, w = 9, h = 9, owner = "alien", kind = "pellet", vx = 0, vy = 0 }
        X.tick(g, DT)
        t.eq(enemyShots(g), 0)
        t.eq(g.shellCharges, 1)
    end,
}
