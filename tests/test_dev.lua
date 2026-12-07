-- Developer cheats (dev.lua): each one sets up what play would.
local Game = require("game")
local Dev = require("dev")
local H = love.filesystem.load("helpers.lua")()
local DT = H.DT

return {
    ["god mode ignores every hit"] = function(t)
        local g = H.started(2)
        H.calm(g)
        g.aliens, g.bullets = {}, {}
        H.lastHit(g); g.bombCharges = 0
        g.player.invulnerable, g.player.dashSafe = 0, 0
        Dev.toggleGod(g)
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "playing")
        Dev.toggleGod(g)
        H.shootPlayer(g)
        g:update(DT, {})
        t.eq(g.mode, "gameover", "off again")
    end,

    ["clearing a wave leads to its picks"] = function(t)
        local g = H.started(2)
        g.levelsBanked = 1
        t.ok(Dev.clearWave(g))
        g:update(DT, {})
        t.eq(g.mode, "waveclear")
        H.run(g, 2.1)
        t.eq(g.mode, "draft", "the level's pick, before the shop"); t.eq(g.draft.kind, "stat")
    end,

    ["next boss jumps to the depth's boss and keeps the build"] = function(t)
        local g = H.started(2)
        g.upgrades.rapid_fire = 2
        g.levelsBanked = 2
        t.ok(Dev.nextBoss(g))
        t.eq(g.wave, 4)
        t.eq(g.levelsBanked, 2, "banked levels kept")
        t.eq(g.upgrades.rapid_fire, 2, "mutations kept")
        g:update(DT, {})
        H.run(g, 2.1)
        -- The banked levels are spent first (the user's playtest notes,
        -- 2026-11-29), then the boss arrives, with no tide between.
        t.eq(g.mode, "draft", "the picks come first")
        g:draftSkip(); g:draftSkip()
        t.ok(g.boss, "the boss arrives")
        t.eq(g.mode, "playing", "no tide before a boss")
        t.eq(g.boss.kind, require("boss").ORDER[1], "the first depth's boss")
        t.eq(Dev.nextBoss(g), nil, "not during a fight")
    end,

    ["after a beaten boss, next boss goes a depth deeper"] = function(t)
        local g = H.started(2)
        Dev.nextBoss(g)
        g:update(DT, {})
        H.run(g, 2.1)
        t.ok(Dev.clearWave(g), "kills the boss")
        g:update(DT, {})
        t.eq(g.boss, nil)
        t.eq(g.mode, "waveclear")
        t.ok(Dev.nextBoss(g))
        t.eq(g.wave, 8)
        g:update(DT, {})
        H.run(g, 2.1)
        t.eq(g.boss and g.boss.kind, require("boss").ORDER[2])
    end,

    -- (The jellyfish has no guards, only its bell, which takes a share of a
    -- hit closed; the eel has guards.)
    ["hurt boss breaks the guards, then takes the core down by quarters"] = function(t)
        for _, kind in ipairs({ "jelly", "eel" }) do
            local g = H.started(2)
            Dev.nextBoss(g)
            Game.startBoss(g, kind)
            g.fireCooldown = math.huge                     -- (no spit: only the dev's hits)
            g:update(DT, {})
            H.run(g, 2.1)
            g.player.invulnerable = 99
            g.bullets = {}
            local b = g.boss
            local guards = false
            for _, p in ipairs(b.list) do if not p.core then guards = true end end
            t.eq(guards, kind == "eel", kind .. ": guards")
            if guards then
                t.eq(Dev.hurtBoss(g), "BOSS GUARDS BROKEN")
                for _, p in ipairs(b.list) do if not p.core then t.ok(p.dead) end end
            end
            local core = b.parts.core
            t.eq(Dev.hurtBoss(g), "BOSS CORE -25%")
            g:update(DT, {})
            t.near(core.hp, core.max * 0.75, 1e-6, kind .. ": a quarter")
            for _ = 1, 3 do Dev.hurtBoss(g); g:update(DT, {}) end
            t.eq(g.boss, nil, kind .. ": four quarters kill it")
        end
    end,

    -- (2026-12-06: the Harpoon Eel's cut at the squids left the Dread
    -- Squid's eye at 10% after a kill, its Embrace then shielding it from
    -- every press; the screen walk stalled there.)
    ["kill boss ends each depth's boss in one press, whatever the creature"] = function(t)
        for _, c in ipairs(require("creatures").ORDER) do
            for _, w in ipairs({ 4, 8, 12 }) do
                local g = H.startAtWave(w, 1, c)
                g.budgetLeft, g.aliens, g.bullets = 0, {}, {}
                g:update(DT, {}); g.waveTimer = 0; g:update(DT, {})
                t.ok(g.boss, c .. " " .. w .. ": the boss")
                g.player.invulnerable = 99
                t.eq(Dev.clearWave(g), "BOSS KILLED")
                g:update(DT, {})
                t.eq(g.boss, nil, c .. " at wave " .. w .. ": one press")
            end
        end
    end,

    ["levels and refills"] = function(t)
        local g = H.started(2)
        Dev.levelUp(g)
        t.eq(g.levelsBanked, 1)
        g.hp, g.chitin, g.bombCharges, g.dashCharges = 1, 0, 0, 0
        Dev.refill(g)
        t.eq(g.hp, g.stats.hpMax); t.eq(g.chitin, g.stats.chitinMax); t.eq(g.bombCharges, 0, "the Spitfin has no Jaw to fill")
        t.eq(g.dashCharges, g.stats.dashCharges)
        local m = H.started(2, "moray")
        m.bombCharges = 0
        Dev.refill(m)
        t.eq(m.bombCharges, m.stats.bombMax, "the Moray's Jaw fills")
    end,

    ["speeds cycle"] = function(t)
        t.eq(Dev.nextSpeed(1), 3); t.eq(Dev.nextSpeed(3), 0.25); t.eq(Dev.nextSpeed(0.25), 1)
        t.eq(Dev.nextSpeed(7), 1)
    end,
}
