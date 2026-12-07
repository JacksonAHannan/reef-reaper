-- Dormant cards (2026-12-05; shots.lua Shots.NEEDS): a card whose whole effect
-- rides on what a grown shot type replaces is not offered then, and one
-- already grown stays and says so.
local Shots = require("shots")
local Pool = require("pool")
local Cards = require("cards")
local Creatures = require("creatures")
local Families = require("families")
local Inspect = require("inspect")
local Traits = require("traits")
local RNG = require("rng")
local H = love.filesystem.load("helpers.lua")()

local SPITTERS = { "spitfin", "glass_medusa", "deepshell" }
local KINDS = { "acid_jet", "shock_coil", "spine_burst" }

-- Two waters for the fingerprint, as offsets from the creature: { x, y, hp }.
local WATERS = {
    -- a near row two globs kill and a deep one behind it, fish close at the sides and below
    function(add)
        for k = -3, 3 do add(k * 38, -180, 4); add(k * 38, -230, 5000) end
        add(-150, -60, 5000); add(150, -60, 5000); add(0, 40, 5000)
    end,
    -- a nearer row one glob kills, the others farther off: kills, and fish to turn to
    function(add)
        for k = -3, 3 do add(k * 38, -150, 2); add(k * 38, -230, 5000) end
        add(-260, -60, 5000); add(260, -60, 5000); add(0, 240, 5000)
    end,
}

-- What a run of creature looks like after 7 s in water among fish and enemy
-- shots, with shot grown (or nil) and card (or nil) at III, set straight into
-- the run so that nothing but the card's own hooks runs: for 4 s the attack
-- aims itself, then it sweeps round, into the walls.
local function run(water, creature, shot, card)
    local g = H.started(11, creature)
    if shot then H.give(g, shot) end
    H.calm(g)
    g.aliens, g.bullets, g.pickups = {}, {}, {}
    g.player.invulnerable = 999
    if card then
        g.items[card], g.tiers[card] = 3, 3
    end
    local px, py = g.player.x + g.player.w / 2, g.player.y + g.player.h / 2
    local fish = {}
    water(function(dx, dy, hp)
        local a = { type = "drone", hp = hp, maxHp = hp, w = 33, h = 30, state = "cruise", vx = 0, vy = 0,
            cx = px + dx, cy = py + dy, form = 1 }
        a.x, a.y = a.cx - a.w / 2, a.cy - a.h / 2
        g.aliens[#g.aliens + 1], fish[#fish + 1] = a, a
    end)
    -- (The end snapshot alone can be blind: the spit's rate moves where in its
    -- cycle the 7 s mark falls, and no glob may be in flight just then, so the
    -- last second's globs and the wall bounces are counted too.)
    local walls, flight = 0, 0
    for tick = 1, 120 * 7 do
        if tick % 6 == 0 then
            g.bullets[#g.bullets + 1] = { x = px + ((tick / 6) % 21 - 10) * 9, y = py - 200, w = 9, h = 9,
                owner = "alien", vx = 0, vy = 90 }
        end
        g.budgetLeft, g.mode = math.max(g.budgetLeft or 0, 5), "playing"
        local input = {}
        if tick > 480 then input = { aimX = math.cos(tick / 40), aimY = math.sin(tick / 40) } end
        g:update(H.DT, input)
        for _, e in ipairs(g.events) do if e.kind == "rebound" then walls = walls + 1 end end
        if tick > 120 * 6 then                       -- the last second: every player glob in flight, and the bounces it has left
            for _, b in ipairs(g.bullets) do
                if b.owner == "player" then flight = flight + 1 + ((b.mods and b.mods.bounces) or 0) end
            end
        end
        g.events = {}
    end
    local out = {}
    local mine, theirs = 0, 0
    for _, b in ipairs(g.bullets) do
        if b.owner == "player" then mine = mine + 1 else theirs = theirs + 1 end
    end
    out[#out + 1] = mine .. " " .. theirs .. " " .. tostring(g.shellCharges) .. " " .. tostring(g.hp) .. "/" .. tostring(g.chitin) .. " " .. walls .. " " .. flight
    for _, a in ipairs(fish) do
        out[#out + 1] = string.format("%.3f,%s,%s,%s,%s,%.1f,%.1f", a.hp, tostring(a.venomStacks), tostring(a.corrode),
            tostring((a.para or 0) > 0), tostring(a.bleed ~= nil), a.cx, a.cy)
    end
    out[#out + 1] = #g.aliens
    return table.concat(out, "|")
end

local function fingerprint(creature, shot, card)
    local out = {}
    for k, water in ipairs(WATERS) do out[k] = run(water, creature, shot, card) end
    return table.concat(out, "#")
end

-- A bare run of creature with items grown, straight into the run.
local function grown(creature, items)
    local g = H.started(3, creature)
    for id, n in pairs(items or {}) do g.items[id], g.tiers[id] = n, n end
    return g
end

local function offered(g, opts, draws)
    local c = Creatures.get(g.creatureId)
    local rng, seen = RNG.new(5), {}
    opts.provides = Traits.provides(g, c.provides, c.dashBurst)
    for _ = 1, draws or 500 do
        for _, id in ipairs(Pool.offer(rng, g, 6, opts)) do seen[id] = true end
    end
    return seen
end

local function words(info) return Inspect.text(info):gsub("%s+", " ") end

return {
    -- The rule, checked against the game itself: with each card the table says
    -- a shot type disables, the run goes exactly as without it.
    ["a card a shot type disables changes nothing under it, and does with the spit"] = function(t)
        local each = Families.EACH
        Families.EACH = {}                          -- (a family's bonus per card is not the card's effect)
        local ok, err = pcall(function()
            local plain = fingerprint("spitfin")
            for id in pairs(Shots.NEEDS) do
                t.ok(fingerprint("spitfin", nil, id) ~= plain, id .. " does something with the plain spit")
            end
            for _, shot in ipairs(KINDS) do
                local base = fingerprint("spitfin", shot)
                for id in pairs(Shots.NEEDS) do
                    -- (Acid Lance III's pierce, a stat, is not run here: set straight in.)
                    if Shots.disables(shot, id, "spitfin", 1) then
                        t.eq(fingerprint("spitfin", shot, id), base, id .. " under " .. shot)
                    end
                end
            end
        end)
        Families.EACH = each
        assert(ok, err)
    end,

    ["the cards that fly as globs still work with Spine Burst's spines"] = function(t)
        local base = fingerprint("spitfin", "spine_burst")
        for _, id in ipairs({ "pierce", "ghostwater", "rebound", "reel_line", "nacre_throat" }) do
            t.ok(not Shots.disables("spine_burst", id, "spitfin"), id)
            t.ok(fingerprint("spitfin", "spine_burst", id) ~= base, id .. " changes the run")
        end
    end,

    ["who a shot type disables"] = function(t)
        for _, shot in ipairs(KINDS) do
            for _, id in ipairs({ "venom_streamers", "ink_lines", "acid_lance", "bursting_globs", "static_wake",
                "flash_bulbs", "seeking_spit", "budding_globs", "bloodhound", "lamprey_globs", "heavy_pearls",
                "orbit_pearls", "siphon_spout", "spread" }) do
                t.ok(Shots.disables(shot, id, "spitfin", 1), shot .. " disables " .. id)
            end
            t.ok(not Shots.disables(shot, "arc_nerve", "spitfin"), "Arc Nerve arcs from every attack")
            t.ok(not Shots.disables(shot, "venom_glands", "spitfin"), "a mark rides any hit")
        end
        t.ok(not Shots.disables("spine_burst", "acid_lance", "spitfin", 3), "Acid Lance III's pierce")
        t.ok(not Shots.disables("acid_jet", "nacre_throat", "deepshell"), "the Deepshell's shells still fire")
        t.ok(not Shots.disables("shock_coil", "skewer", "deepshell"), "and Skewer works on them")
        t.ok(Shots.disables("acid_jet", "pierce", "deepshell"), "not Barbed Spines: shells pass through all")
        t.ok(not Shots.disables("acid_jet", "nacre_throat", "anglerfish"), "the glow keeps its cards")
        for id in pairs(Shots.NEEDS) do t.ok(Cards.DEFS[id], id .. " is a card") end
    end,

    ["with no shot type the pool offers them all"] = function(t)
        local g = grown("spitfin")
        local seen = offered(g, {})
        for id in pairs(Shots.NEEDS) do
            if id ~= "skewer" then t.ok(seen[id], id .. " offered") end
        end
    end,

    ["with a shot type grown the pool offers none of the cards it disables"] = function(t)
        for _, creature in ipairs(SPITTERS) do
            for _, shot in ipairs(KINDS) do
                local g = grown(creature, { [shot] = 1 })
                local seen = offered(g, {}, 250)
                for id in pairs(seen) do
                    t.ok(not Shots.disables(shot, id, creature, 1), creature .. " with " .. shot .. ": offered " .. id)
                end
                t.ok(seen.arc_nerve, "Arc Nerve still comes")
            end
        end
        t.ok(offered(grown("spitfin", { spine_burst = 1 }), {}).pierce, "Barbed Spines comes with Spine Burst")
        t.ok(offered(grown("deepshell", { acid_jet = 1 }), {}).nacre_throat, "the Deepshell's Nacre Throat comes")
        -- (Skewer, a keystone: only a boss's spoils.)
        local function spoils(items)
            local g = grown("spitfin", items)
            g.ranks, g.run.bosses = { ACID = 4 }, 2
            return offered(g, { boss = true, keystoneOnly = true }, 300)
        end
        t.ok(spoils({}).skewer, "Skewer in the spoils")
        t.ok(not spoils({ acid_jet = 1 }).skewer, "not under Acid Jet")
        t.ok(spoils({ spine_burst = 1 }).skewer, "under Spine Burst it is")
    end,

    ["a card grown before the shot type stays, and says it is dormant until the shot type goes"] = function(t)
        local g = H.started(4)
        H.give(g, "venom_streamers")
        t.ok(not words(Inspect.card(g, "venom_streamers", 1)):find("DORMANT"), "awake with the spit")
        local offer = words(Inspect.card(g, "acid_jet", 1))
        t.ok(offer:find("IT REPLACES YOUR SPIT: VENOM STREAMERS GOES DORMANT.", 1, true), "said before it is bought: " .. offer)
        H.give(g, "acid_jet")
        t.ok(Pool.held(g, "venom_streamers"), "it stays grown")
        t.eq(Shots.dormant(g, "venom_streamers"), "acid_jet")
        t.ok(words(Inspect.card(g, "venom_streamers", 1)):find("DORMANT UNDER ACID JET", 1, true), "its panel says so")
        t.ok(not words(Inspect.card(g, "acid_jet", 1)):find("DORMANT"), "the jet's own panel does not")
        Pool.remove(g, "acid_jet")
        t.eq(Shots.dormant(g, "venom_streamers"), nil, "awake again")
        t.ok(not words(Inspect.card(g, "venom_streamers", 1)):find("DORMANT"), "and says nothing")
    end,

    ["an offer that would take the shot type's own place is not called dormant"] = function(t)
        local g = grown("spitfin", { acid_jet = 1, arc_nerve = 3 })        -- (a full Spine: the jet makes room)
        t.eq(require("body").replaces(g, "venom_streamers"), "acid_jet")
        t.eq(Shots.dormant(g, "venom_streamers", 1), nil)
        t.eq(Shots.silenced(g, "venom_streamers", 1), "acid_jet", "the pool's rule is the grown shot type's")
        g.items.acid_jet, g.tiers.acid_jet, g.items.arc_nerve, g.tiers.arc_nerve = 3, 3, 1, 1
        t.eq(Shots.dormant(g, "venom_streamers", 1), "acid_jet", "Arc Nerve makes room: the jet stays")
    end,

    ["a second shot type, grown from the tray, lies dormant"] = function(t)
        local g = grown("spitfin", { acid_jet = 1, spine_burst = 1 })
        t.eq(Shots.held(g), "acid_jet")
        t.eq(Shots.dormant(g, "spine_burst"), "acid_jet")
        t.eq(Shots.dormant(g, "acid_jet"), nil)
    end,

    ["a fused pair says which of its cards is dormant"] = function(t)
        local g = grown("spitfin", { venom_streamers = 3, acid_lance = 3, acid_jet = 1 })
        local info = words(Inspect.fusion(g, { a = "venom_streamers", b = "acid_lance", duo = "caustic_rot" }))
        t.ok(info:find("VENOM STREAMERS IS DORMANT UNDER ACID JET", 1, true), info)
        t.ok(info:find("ACID LANCE IS DORMANT UNDER ACID JET", 1, true), info)
    end,
}
