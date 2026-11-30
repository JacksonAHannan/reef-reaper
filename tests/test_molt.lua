-- The molt pick (the design review, 2026-11-30): after the first and second
-- bosses, as the creature molts into the next depth, one more pick of four
-- cards at better odds, one of them from the build, under a MOLT banner.
local Game = require("game")
local Boss = require("boss")
local Pool = require("pool")
local RNG = require("rng")
local Creatures = require("creatures")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

-- A run at wave n with its boss arrived, then beaten.
local function beatBoss(n)
    local g = H.startAtWave(n)
    g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
    g:update(DT, {})                          -- the wave ends
    g.waveTimer = 0
    g:update(DT, {})                          -- the boss arrives
    g.player.invulnerable = 999
    local b = g.boss
    b.entering, b.cy = 0, b.targetY
    for _, p in ipairs(b.list) do
        if p.guard then p.hp, p.dead = 0, true end
    end
    b.parts.core.hp = 0.5
    local x, y, w, h = Boss.box(b, b.parts.core)
    g.bullets[#g.bullets + 1] = { x = x + w / 2 - 4, y = y + h / 2 - 4, w = 8, h = 8, owner = "player",
        vx = 0, vy = 0, damage = 1 }
    g:update(DT, {})
    g.levelsBanked = 0
    H.run(g, Game.BOSS_CLEAR_DELAY + 0.05)
    return g
end

local function shareTag(id, held)
    for _, tag in ipairs(Pool.def(id).tags or {}) do
        if (held[tag] or 0) > 0 then return true end
    end
    return false
end

return {
    ["the first boss's spoils, then the molt pick of four, then the tide"] = function(t)
        local g = beatBoss(4)
        t.eq(g.mode, "draft"); t.eq(g.draft.kind, "boss", "the spoils first")
        g:draftSkip()
        t.eq(g.mode, "draft"); t.eq(g.draft.kind, "molt", "then the molt")
        t.ok(H.hasEvent(g, "moltpick"), "the molt's fanfare")
        t.eq(#g.draft.offers, Game.MOLT_CARDS, "four cards")
        t.ok(g:draftPick(1))
        H.calmTide(g)
        t.eq(g.mode, "playing"); t.eq(g.wave, 5)
    end,

    ["the second boss molts too; the last does not"] = function(t)
        local g = beatBoss(8)
        g:draftSkip()
        t.eq(g.draft and g.draft.kind, "molt", "after the Shellwarden")
        local last = beatBoss(12)
        t.ok(last.mode == "victory" or not (last.draft and last.draft.kind == "molt"), "no molt after the last boss")
    end,

    ["with the Third Eye the molt pick still deals four: all the screen fits"] = function(t)
        local g = beatBoss(4)
        g.extraCards = 1                                 -- the Workshop's Third Eye
        g:draftSkip()
        t.eq(g.draft.kind, "molt")
        t.eq(#g.draft.offers, Game.MAX_CARDS)
    end,

    ["a molt pick spends no level, and its skip pays nothing"] = function(t)
        local g = beatBoss(4)
        g:draftSkip()
        g.levelsBanked, g.shields = 0, 0
        t.eq(g:skipReward(), nil)
        g:draftSkip()
        t.eq(g.shields, 0); t.eq(g.levelsBanked, 0)
        t.eq(g.mode, "tide")
    end,

    -- At normal odds since the user's playtest, 2026-11-30 ("getting these
    -- items is too consistent"): the molt keeps its four cards and its card
    -- from the build, but its rarities are a plain pick's.
    ["the molt offers one card from the build, at a plain pick's odds"] = function(t)
        local rng = RNG.new(11)
        local spit = Creatures.DEFS.spitfin.provides
        local held = { VENOM = 2 }
        local state = { items = { venom_glands = 1 }, upgrades = {} }
        local commons = { molt = 0, plain = 0 }
        for _ = 1, 400 do
            local o = Pool.offer(rng, state, 4, { provides = spit, held = held, build = true })
            local fromBuild = false
            for _, id in ipairs(o) do
                if shareTag(id, held) then fromBuild = true end
                if Pool.rarity(id) == "common" then commons.molt = commons.molt + 1 end
            end
            t.ok(fromBuild, "a card that shares a tag with the build")
            for _, id in ipairs(Pool.offer(rng, state, 4, { provides = spit, held = held })) do
                if Pool.rarity(id) == "common" then commons.plain = commons.plain + 1 end
            end
        end
        t.ok(math.abs(commons.molt - commons.plain) < commons.plain * 0.15,
            "about as many commons at the molt (" .. commons.molt .. " against " .. commons.plain .. ")")
        t.eq(Pool.MOLT_RARITY, nil, "no molt odds table")
    end,
}
