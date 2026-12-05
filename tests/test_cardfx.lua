-- The new cards' behaviours (cardfx.lua; the card set, phase D), with their
-- part switched live for the test. The Maw's marks so far: Venom Glands,
-- Caustic Spit, Numbing Spit, Mindrot, Sepia Spit.
local Cards = require("cards")
local CardFx = require("cardfx")
local Marks = require("marks")
local Pool = require("pool")
local Traits = require("traits")
local Game = require("game")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

local function withLive(_, fn) fn() end   -- (every part is on the new cards)

local function fish(g, cx, cy, hp)
    local a = { type = "drone", hp = hp or 50, w = 33, h = 30, state = "cruise", vx = 0, vy = 0, cx = cx, cy = cy, form = 1 }
    a.x, a.y = cx - a.w / 2, cy - a.h / 2
    a.maxHp = a.hp
    g.aliens[#g.aliens + 1] = a
    return a
end

-- A run in a quiet sea with card id grown at tier.
local function with(id, tier, creature)
    local g = H.started(1, creature)
    H.calm(g)
    g.aliens, g.bullets, g.budgetLeft = {}, {}, 99
    g.fireCooldown = math.huge
    Pool.take(g, id)
    for _ = 2, tier or 1 do Pool.upgrade(g, id) end
    Game.applyUpgrades(g)                         -- (the stats, as a purchase rebuilds them)
    return g
end

return {
    ["Venom Glands: every hit adds a poison stack, 6 s from II; III spills 2 at 8 stacks"] = function(t)
        withLive("MAW", function()
            local g = with("venom_glands", 1)
            local a = fish(g, 300, 200)
            CardFx.onHit(g, a, 1)
            t.eq(a.venomStacks, 1); t.near(a.venom, 4, 1e-9)
            Pool.upgrade(g, "venom_glands")
            CardFx.onHit(g, a, 1)
            t.eq(a.venomStacks, 2); t.near(a.venom, 6, 1e-9, "6 s at II")
            Pool.upgrade(g, "venom_glands")
            local b = fish(g, 340, 200)
            for _ = 1, 6 do CardFx.onHit(g, a, 1) end
            t.eq(a.venomStacks, 8)
            t.eq(b.venomStacks, 2, "8 stacks spill 2 onto the fish beside it")
        end)
    end,

    ["Caustic Spit: a corrode stack a hit; III splashes half a hit at 5 stacks"] = function(t)
        withLive("MAW", function()
            local g = with("caustic_spit", 3)
            local a, b = fish(g, 300, 200), fish(g, 340, 200, 100)
            for _ = 1, 5 do CardFx.onHit(g, a, 4) end
            t.eq(a.corrodeStacks, 5)
            t.eq(b.hp, 100, "no splash below 5 stacks")
            CardFx.onHit(g, a, 4)
            t.near(100 - b.hp, 2, 1e-9, "a hit at 5 stacks splashes half its damage")
        end)
    end,

    ["Numbing Spit: hits may paralyse; III arcs from a paralysed fish for half"] = function(t)
        withLive("MAW", function()
            local saved = CardFx.T.numbing.chance
            CardFx.T.numbing.chance = { 1, 1, 1 }
            local ok, err = pcall(function()
                local g = with("numbing_spit", 3)
                local a, b = fish(g, 300, 200), fish(g, 360, 200, 100)
                CardFx.onHit(g, a, 4)
                t.ok((a.para or 0) > 0, "paralysed")
                t.eq(a.venom, nil, "and not poisoned")
                t.eq(b.hp, 100, "no arc from a fish not yet held")
                CardFx.onHit(g, a, 4)
                t.near(100 - b.hp, 2, 1e-9, "an arc for half")
            end)
            CardFx.T.numbing.chance = saved
            if not ok then error(err, 0) end
        end)
    end,

    -- (A chance a hit, the owner's pick, 2026-12-02: every 4th hit on the
    -- same fish rarely came, the fish dead first.)
    ["Mindrot: a chance on any hit turns the fish (15%, 20% from II; the Medusa's II hunts 2)"] = function(t)
        withLive("MAW", function()
            local function rolls(g, v) g.rng = { random = function(_, a, b) if a then return b and a or 1 end return v end } end
            local g = with("mindrot", 1)
            local a = fish(g, 300, 200)
            fish(g, 340, 200)
            rolls(g, 0.16)
            for _ = 1, 5 do CardFx.onHit(g, a, 1) end
            t.eq(a.frenzy, nil, "a roll over 15%: never")
            rolls(g, 0.14)
            CardFx.onHit(g, a, 1)
            t.ok(a.frenzy, "under 15%: the first hit turns it")
            t.eq(a.venom, nil, "no poison")
            Pool.upgrade(g, "mindrot")
            local b = fish(g, 360, 200)
            rolls(g, 0.19)
            CardFx.onHit(g, b, 1)
            t.ok(b.frenzy, "II: under 20%")
            local m = with("mindrot", 2, "glass_medusa")
            local c = fish(m, 300, 200)
            fish(m, 340, 200)
            rolls(m, 0.0)
            CardFx.onHit(m, c, 1)
            t.ok(c.frenzy, "the Medusa: turned")
            t.eq(c.huntKills, 2, "her II: it hunts until it kills 2")
        end)
    end,

    -- III (the owner's Ink rework, 2026-12-04: "inking fires at once" as a
    -- card's upgrade): a fish you ink, by any ink, fires at once on its
    -- school, before your hit can kill it. (It swam at half speed.)
    ["Sepia Spit: hits ink fish; III: a fish you ink, by any ink, fires at once on its school"] = function(t)
        withLive("MAW", function()
            local g = with("sepia_spit", 1)
            local a = fish(g, 300, 200)
            local b = fish(g, 420, 200)
            CardFx.onHit(g, a, 1)
            t.ok(Marks.inked(a)); t.near(a.inkT, 1.5, 1e-9)
            t.eq(#g.bullets, 0, "no shot at I")
            Pool.upgrade(g, "sepia_spit"); Pool.upgrade(g, "sepia_spit")
            local c = fish(g, 300, 260)
            CardFx.onHit(g, c, 1)
            t.near(c.inkT, 2.5, 1e-9)
            local shot = g.bullets[#g.bullets]
            t.ok(shot and shot.owner == "player" and shot.crossfire, "III: it fired at once, as yours")
            t.eq(a.slowT, nil, "and no slow (Murk Spit's)")
            local n = #g.bullets
            CardFx.onHit(g, c, 1)
            t.eq(#g.bullets, n, "once an inking: not again while it is inked")
            Marks.ink(g, b, 1)
            t.eq(#g.bullets, n + 1, "by any ink")
        end)
    end,

    ["the marks ride every attack: a Spitfin's glob, the Anglerfish's glow"] = function(t)
        withLive("MAW", function()
            local g = with("venom_glands", 1)
            g.stats.poisonChance = 0                -- (the card's own mark: its family's chance a hit, families.lua EACH, aside)
            local a = fish(g, 480, 200, 50)
            g.bullets[#g.bullets + 1] = { x = a.cx - 4, y = a.cy - 4, w = 8, h = 8, owner = "player", vx = 0, vy = 0, damage = 1 }
            g:update(DT, {})
            t.eq(a.venomStacks, 1, "the glob poisoned it")
            local ang = with("caustic_spit", 1, "anglerfish")
            local p = ang.player
            local b = fish(ang, p.x + p.w / 2 + 30, p.y + p.h / 2, 50)
            ang.auraT = 0
            ang:update(DT, {})
            t.eq(b.corrodeStacks, 1, "the glow corroded it")
        end)
    end,

    ["Rending Teeth: hits bleed, 50% harder from II; III: a bleeding fish's death adds 2 to the chain"] = function(t)
        withLive("MAW", function()
            local g = with("rending_teeth", 1)
            local a = fish(g, 300, 200, 50)
            require("arsenal").onHit(g, a)
            local d1 = a.bleedDps
            t.ok(d1 and d1 > 0, "it bleeds")
            Pool.upgrade(g, "rending_teeth")
            local b = fish(g, 400, 200, 50)
            require("arsenal").onHit(g, b)
            t.near(b.bleedDps, d1 * 1.5, 1e-9, "50% harder at II")
            Pool.upgrade(g, "rending_teeth")
            local c = fish(g, 500, 200, 50)
            require("arsenal").onHit(g, c)
            t.near(c.bleedDps, d1 * 1.5, 1e-9, "III keeps II's bleed")
            g.chain = 3
            CardFx.onKill(g, c)
            t.eq(g.chain, 5, "2 more for a bleeding fish's death")
            CardFx.onKill(g, fish(g, 600, 200))
            t.eq(g.chain, 5, "none for a clean one")
        end)
    end,

    ["Gastric Jaw: fish out to twice the strike's reach corrode; III leaves an acid pool"] = function(t)
        withLive("MAW", function()
            local g = with("gastric_jaw", 1, "moray")
            local near, far = fish(g, 450, 200), fish(g, 650, 200)
            CardFx.onJawStrike(g, 300, 200, 100, "jaw")
            t.eq(near.corrodeStacks, 3, "within twice the reach: 3 stacks")
            t.eq(far.corrodeStacks, nil, "beyond it: none")
            Pool.upgrade(g, "gastric_jaw"); Pool.upgrade(g, "gastric_jaw")
            local pools = #g.trait.pools
            CardFx.onJawStrike(g, 300, 200, 100, "jaw")
            t.eq(near.corrodeStacks, 5)
            t.eq(#g.trait.pools, pools + 1, "III: an acid pool")
        end)
    end,

    ["Jaw Volley: a strike throws 6 hunting spores (9 from II); III's spore kills hatch one more"] = function(t)
        withLive("MAW", function()
            local g = with("jaw_volley", 1, "moray")
            fish(g, 300, 100)
            CardFx.onJawStrike(g, 300, 300, 100, "jaw")
            local spores = 0
            for _, b in ipairs(g.bullets) do if b.owner == "player" and b.mods and b.mods.seek then spores = spores + 1 end end
            t.eq(spores, 6, "six spores that seek")
            g.bullets = {}
            Pool.upgrade(g, "jaw_volley"); Pool.upgrade(g, "jaw_volley")
            CardFx.onJawStrike(g, 300, 300, 100, "jaw")
            t.eq(#g.bullets, 9, "nine at III")
            t.ok(g.bullets[1].hatch, "they hatch")
            local dead = fish(g, 400, 200, 0); dead.dead = true
            local before = #g.bullets
            CardFx.onHit(g, dead, 1, "attack", { hatch = true, src = "jaw_volley" })
            t.eq(#g.bullets, before + 1, "a spore's kill hatches one more")
            t.ok(not g.bullets[#g.bullets].hatch, "which never hatches again")
        end)
    end,

    ["Cold Light: the Jaw paralyses every fish 1 s (1.5 from II); III's strike arcs to 4 fish"] = function(t)
        withLive("MAW", function()
            local g = with("cold_light", 1, "moray")
            local a = fish(g, 300, 200)
            Traits.onJaw(g)
            t.near(a.para, 1, 1e-9)
            Pool.upgrade(g, "cold_light"); Pool.upgrade(g, "cold_light")
            Traits.onJaw(g)
            t.near(a.para, 1.5, 1e-9, "III keeps II's 1.5 s")
            local hits = {}
            for k = 1, 5 do hits[k] = fish(g, 300 + k * 30, 400, 50) end
            CardFx.onJawStrike(g, 300, 400, 100, "jaw")
            local hurt = 0
            for _, f in ipairs(hits) do if f.hp < 50 then hurt = hurt + 1 end end
            t.eq(hurt, 4, "arcs to the 4 nearest")
        end)
    end,

    ["Bone Crusher: bone hangs 2 s (3 from II); III's bone swallows shots"] = function(t)
        withLive("MAW", function()
            local A = require("arsenal")
            local g = with("bone_crusher", 1, "moray")
            A.onJawStrike(g, 300, 200, 100)
            local p = g.trait.pools[#g.trait.pools]
            t.near(p.life, 2, 1e-9); t.eq(p.swallow, nil)
            Pool.upgrade(g, "bone_crusher"); Pool.upgrade(g, "bone_crusher")
            A.onJawStrike(g, 300, 200, 100)
            p = g.trait.pools[#g.trait.pools]
            t.near(p.life, 3, 1e-9, "III keeps II's 3 s"); t.ok(p.swallow)
            g.bullets = { { x = 296, y = 196, w = 8, h = 8, owner = "alien", vx = 0, vy = 0 } }
            g:update(DT, {})
            t.eq(#g.bullets, 0, "the shot drifting in is swallowed")
        end)
    end,

    ["Thrashing Jaw III: fish its strikes kill add 2 more to the chain"] = function(t)
        withLive("MAW", function()
            local g = with("thrashing_jaw", 3, "moray")
            g.chain = 4
            g.dmgSrc = "jaw"
            CardFx.onKill(g, fish(g, 300, 200))
            t.eq(g.chain, 6)
            g.dmgSrc = "spit"
            CardFx.onKill(g, fish(g, 300, 200))
            t.eq(g.chain, 6, "not a glob's kill")
            g.dmgSrc = nil
        end)
    end,

    ["Mindrot III: a turned fish's death bursts into 2 spores; the Medusa's II hunts until it kills 2"] = function(t)
        withLive("MAW", function()
            local g = with("mindrot", 3)
            local a = fish(g, 300, 200)
            a.frenzy = 2
            CardFx.onKill(g, a)
            t.eq(#g.bullets, 2, "two spores")
            local m = with("mindrot", 2, "glass_medusa")
            local c = fish(m, 300, 200)
            fish(m, 340, 200)
            CardFx.onHit(m, c, 1); CardFx.onHit(m, c, 1)
            t.eq(c.huntKills, 2, "it hunts until it kills 2")
        end)
    end,

    ["Nacre Throat: globs swallow shots, a shell every 3 (2 from II); III's shells swallow too"] = function(t)
        withLive("MAW", function()
            local g = with("nacre_throat", 1)
            local function shot(x, y) g.bullets[#g.bullets + 1] = { x = x, y = y, w = 8, h = 8, owner = "alien", vx = 0, vy = 0 } end
            local function glob(x, y, shell)
                g.bullets[#g.bullets + 1] = { x = x, y = y, w = 10, h = 10, owner = "player", vx = 0, vy = 0, damage = 1, shell = shell }
            end
            for k = 1, 3 do shot(100 * k, 300); glob(100 * k, 300) end
            CardFx.swallowPass(g)
            local aliens = 0
            for _, b in ipairs(g.bullets) do if b.owner == "alien" then aliens = aliens + 1 end end
            t.eq(aliens, 0, "all three swallowed")
            t.eq(g.shellCharges, 1, "a shell loaded")
            g.bullets = {}
            shot(500, 300); glob(500, 300, true)
            CardFx.swallowPass(g)
            t.eq(#g.bullets, 2, "a shell does not swallow below III")
            Pool.upgrade(g, "nacre_throat"); Pool.upgrade(g, "nacre_throat")
            CardFx.swallowPass(g)
            t.eq(#g.bullets, 1, "III: it does")
        end)
    end,

    ["Nacre Throat, the Deepshell's: a shell each, and shells 20% harder (40% from II)"] = function(t)
        withLive("MAW", function()
            local g = with("nacre_throat", 1, "deepshell")
            t.near(g.stats.shellDamage, require("stats").BASE.shellDamage * 1.2, 1e-9)
            g.shellCharges = 0
            g.bullets = { { x = 300, y = 300, w = 8, h = 8, owner = "alien", vx = 0, vy = 0 },
                          { x = 300, y = 300, w = 10, h = 10, owner = "player", vx = 0, vy = 0, damage = 1 } }
            CardFx.swallowPass(g)
            t.eq(g.shellCharges, 1, "one shot, one shell")
        end)
    end,

    -- (The Tiger's bite swallows the shots in its cone: test_snap.lua. Its
    -- globs, a sac's or a bud's, never do.)
    ["Nacre Throat, the Tiger's: its globs never swallow; III counts the gorge's wipe"] = function(t)
        withLive("MAW", function()
            local g = with("nacre_throat", 1, "harpoon_eel")
            g.gorgeReady = false
            for k = 1, 3 do
                g.bullets[#g.bullets + 1] = { x = 100 * k, y = 300, w = 8, h = 8, owner = "alien", vx = 0, vy = 0 }
                g.bullets[#g.bullets + 1] = { x = 100 * k, y = 300, w = 10, h = 10, owner = "player", vx = 0, vy = 0 }
            end
            CardFx.swallowPass(g)
            t.ok(not g.gorgeReady, "nothing swallowed")
            Pool.upgrade(g, "nacre_throat"); Pool.upgrade(g, "nacre_throat")
            g.gorgeReady, g.nacreCount = false, 0
            CardFx.gorgeWiped(g, 2, 300, 300)
            t.ok(g.gorgeReady, "two wiped shots prime the next")
        end)
    end,

    ["Nacre Throat, the Anglerfish's: each pulse swallows a shot; every 3 the next pulse is twice as wide"] = function(t)
        withLive("MAW", function()
            local g = with("nacre_throat", 1, "anglerfish")
            local p = g.player
            local px, py = p.x + p.w / 2, p.y + p.h / 2
            local r = Game.auraReach(g)
            local function pulse()
                g.auraT = 0
                g:update(DT, {})
                return H.hasEvent(g, "aurapulse")
            end
            for k = 1, 3 do
                g.bullets = { { x = px + 20, y = py - 20, w = 8, h = 8, owner = "alien", vx = 0, vy = 0 } }
                pulse()
                t.eq(#g.bullets, 0, "pulse " .. k .. " swallowed it")
            end
            local e = pulse()
            t.near(e.radius, r * 2, 1, "the next pulse is twice as wide")
        end)
    end,

}
