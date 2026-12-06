-- Reef Reaper -- presentation layer.
--
-- Owns keyboard and gamepad input, the fixed-step driver for the simulation
-- in game.lua, all rendering, and audio. Sprites come from assets/sprites (see
-- sprites.lua); sound effects and music from assets/sfx and assets/music (see
-- audio/AUDIO.md). Missing art falls back to drawn shapes, and a missing sound
-- effect falls back to a synthesised one.

local Game = require("game")
local Sprites = require("sprites")
local Controls = require("controls")
local Waves = require("waves")
local Tips = require("tips")
local Champions = require("champions")
local Descent = require("descent")
local Attackers = require("attackers")
local Families = require("families")
local Inspect = require("inspect")
local Pool = require("pool")
local Cards = require("cards")
local Traits = require("traits")
local Threat = require("threat")
local Creatures = require("creatures")
local Boss = require("boss")
local Save = require("save")
local RunSave = require("runsave")
local Milestones = require("milestones")   -- Phase 6: goals across runs
local Workshop = require("workshop")
local Dev = require("dev")
local Settings = require("settings")
local Swim = require("swim")
local Sound = require("sound")
local Util = require("util")
local Background = require("background")
local Effects = require("effects")
local Clarity = require("clarity")   -- the creature's readability and growth (fx.drawCreatureMarker)

-- The presentation's shared state (app.lua): the palette and the view, the
-- run (app.game), the art (app.sprites), fonts, settings and the namespaces
-- fx, ui and SH.
local app = require("app")
local VIEW_W, VIEW_H, HUD_H, FOOT_H = app.VIEW_W, app.VIEW_H, app.HUD_H, app.FOOT_H
local BG, VOID, IVORY, MINT, CORAL, AMBER = app.BG, app.VOID, app.IVORY, app.MINT, app.CORAL, app.AMBER
local PANEL, RULE, VIOLET = app.PANEL, app.RULE, app.VIOLET
local tint, now, ROMAN = app.tint, app.now, app.ROMAN
local ART_SCALE, ART_W, ART_H = app.ART_SCALE, app.ART_W, app.ART_H
local fx, ui = app.fx, app.ui
local fonts = app.fonts
local prompts, useGamepad, rumble = app.prompts, app.useGamepad, app.rumble

local FIXED_DT     = 1 / 120   -- simulation tick
local MAX_FRAME_DT = 0.1       -- frame time clamp (seconds)
local MAX_STEPS    = 24        -- steps per frame ceiling (0.1s needs 12)
local RESCUE_FX_SPEED = 0.2    -- effects crawl during the rescue window

-- Module state -------------------------------------------------------------
-- An error saves a report and shows it (crash.lua), in place of LOVE's screen.
love.errorhandler = require("crash").handler(function() return app.game end)
local acc = 0        -- fractional leftover of a fixed step
local prevMode       -- mode observed by the driver, for accumulator resets

-- Input: one slot per physical key, so releasing one of two keys bound to the
-- same direction never cancels the other one, which may still be held.
local KEY_SLOT = {
    left = "leftArrow", a = "leftA",
    right = "rightArrow", d = "rightD",
    up = "upArrow", w = "upW",
    down = "downArrow", s = "downS",
}
local keys = {}
local input = { moveX = 0, moveY = 0, dash = false, bomb = false }
-- Dash and Bomb fire once per key press; a press waits here until a
-- simulation tick consumes it.
local pending = { dash = false, bomb = false }

local triggerHeld = {}          -- [joystick id] = { rt = bool, lt = bool }

local function releaseAllKeys()
    for _, slot in pairs(KEY_SLOT) do keys[slot] = false end
    pending.dash, pending.bomb = false, false
end

local function axis(neg, pos)
    if neg and not pos then return -1 end
    if pos and not neg then return 1 end
    return 0
end

-- Reads every connected gamepad: returns the strongest movement (D-pad
-- first, then left stick) and turns trigger pulls into Dash/Bomb presses.
local function pollGamepads()
    if not love.joystick then return 0, 0 end
    local bx, by, best = 0, 0, 0
    for _, js in ipairs(love.joystick.getJoysticks()) do
        if js:isGamepad() then
            local x = axis(js:isGamepadDown("dpleft"), js:isGamepadDown("dpright"))
            local y = axis(js:isGamepadDown("dpup"), js:isGamepadDown("dpdown"))
            if x == 0 and y == 0 then
                x, y = Controls.stick(js:getGamepadAxis("leftx"), js:getGamepadAxis("lefty"))
            end
            local m = x * x + y * y
            if m > best then bx, by, best = x, y, m end
            if m > 0 then useGamepad(js) end

            local id = js:getID()
            local held = triggerHeld[id] or {}
            triggerHeld[id] = held
            local rt = js:getGamepadAxis("triggerright") > Controls.TRIGGER_PRESS
            local lt = js:getGamepadAxis("triggerleft") > Controls.TRIGGER_PRESS
            local d, b, body = Controls.triggerActions(rt and not held.rt, lt and not held.lt)   -- (the pad's map)
            if d then pending.dash = true; useGamepad(js) end
            if b then pending.bomb = true; useGamepad(js) end
            if body then pending.body = true; useGamepad(js) end      -- (opened in love.update)
            held.rt, held.lt = rt, lt
        end
    end
    return bx, by
end

local lcg = Util.lcg
local hex = Util.hex


-- Particles, gore, sprite effects and rings live in effects.lua.
local GORE = Effects.GORE


-- Freeze the world for a heartbeat (a hit-stop); never chains into a stutter.
local function freeze(d)
    if fx.hitstopCool > 0 then return end
    fx.hitstop = math.max(fx.hitstop, d)
    fx.hitstopCool = d + 0.1
end

local function shake(v)
    if app.settings.reducedMotion then return end
    fx.trauma = math.min(1, fx.trauma + v * (app.settings.motion or 1))     -- the motion scale (settings.lua)
end

-- Simulation events --------------------------------------------------------

local function handleEvent(e)
    local kind = e.kind
    if fx.SHOCK[kind] then fx.shock(e.x, e.y, fx.SHOCK[kind]) end
    local x, y = e.x, e.y
    if x == nil or y == nil then
        x, y = VIEW_W * 0.5, VIEW_H * 0.5
    end

    if kind == "shoot" then
        if e.owner == "player" then
            Sound.play("shoot")
            Effects.addSprite("muzzle_flash", "flash", x, y)
        else
            Sound.play("enemyshoot")
        end
        if e.owner == "player" then Effects.spawn(x, y, 2, MINT, 60, 2, -40) end
    elseif kind == "tide" then
        -- A risky tide named in its lamp's colour as the wave begins, with
        -- what it costs and what it pays under it.
        local def = ui.TIDES.DEFS[e.tide]
        if e.tide ~= "calm" then
            app.toast = { text = def.name, color = ui.LUMEN[def.lamp][2], t0 = now(), life = 3.4,
                danger = "DANGER: " .. (def.dangerShort or def.danger:upper()),
                reward = "REWARD: " .. select(2, ui.tideReward(e.tide)) }
            Sound.play("bombready")
        else
            Sound.play("pickup")
        end
    elseif kind == "currentwarn" then
        app.toast = { text = (e.dir > 0) and "THE CURRENT TURNS  >>>" or "<<<  THE CURRENT TURNS", color = AMBER, t0 = now() }
        Sound.play("wave", 0.6)
    elseif kind == "currentflow" then
        Sound.play("dash", 0.55)
        shake(0.2)
    elseif kind == "brood" then
        -- (e.kind is the event's own kind; the fish that burst out is e.fish.)
        local c = (e.fish == "parasite") and hex("#CFF5A6") or hex("#9BFF3C")
        Effects.spawn(x, y, 12, c, 150, 2)
        Effects.gore(x, y, 0.6)
        Sound.play("hit", 0.7)
    elseif kind == "swap" then
        -- An organ swapped (body.lua): the new card took the old one's slot and tier.
        app.toast = { text = Pool.def(e.to).name:upper() .. " " .. ROMAN[e.tier] .. " REPLACES " .. Pool.def(e.from).name:upper(),
            color = AMBER, t0 = now() }
    elseif kind == "rank" then
        ui.tip("families")
        -- A family rank reached (the item overhaul: families.lua).
        app.toast = { text = e.family .. " " .. e.rank .. ": " .. e.name:upper(), color = AMBER, t0 = now() }
        Sound.play("bombready")
        Sound.play("wave", 1.2)
        Effects.spawn(x, y, 30, AMBER, 240, 3)
    elseif kind == "graft" then                      -- a boss's part grafted on (grafts.lua)
        local d = Pool.def(e.id)
        app.toast = { text = "GRAFTED: " .. (d and d.name:upper() or "?"), color = AMBER, t0 = now() }
        Sound.play("bombready", 0.8)
        Effects.spawn(x, y, 40, AMBER, 280, 3)
    elseif kind == "bellhit" then                    -- the bell took a hit (graftfx.lua)
        Effects.addRing(x, y, 70, 0.3)
        Sound.play("shieldup", e.broke and 0.8 or 1.2)
    elseif kind == "bellsnap" then
        Effects.addRing(x, y, e.radius or 150, 0.35)
        Effects.spawn(x, y, 24, AMBER, 220, 3)
        Sound.play("bomb", 1.2)
    elseif kind == "belllit" then
        Effects.spawn(x, y, 10, AMBER, 90, 2)
        Sound.play("shieldup", 1.5)
    elseif kind == "overcharge" then                 -- three dash bites: overcharged
        app.toast = { text = "OVERCHARGED", color = AMBER, t0 = now() }
        Effects.addRing(x, y, 90, 0.3)
        Effects.spawn(x, y, 30, AMBER, 240, 3)
        Sound.play("bombready", 1.3)
    elseif kind == "lash" then                       -- a graft's tentacle lashes
        Effects.addRing(x, y, e.r or 60, 0.2)
    elseif kind == "fusion" then                     -- a pair fused, both at III (fuse.lua): its fanfare
        ui.queueFusion(e)
    elseif kind == "phantom" then
        Effects.spawn(x, y, 16, hex("#9D7FF2"), 160, 3)
        Sound.play("shieldup", 1.4)
    elseif kind == "reefstun" then
        Effects.addRing(x, y, e.radius or 200, 0.35)
    elseif kind == "crestflash" then                 -- a crest flash (the shop's Crest: crestfx.lua)
        Effects.addRing(x, y, e.radius or 90, 0.25)
        Effects.spawn(x, y, 12, ui.TAG_COLOR[e.family] or IVORY, 150, 2)
        Sound.play("hit", 1.5, fx.panX(x))
        if e.light then
            fx.crestLights = fx.crestLights or {}
            table.insert(fx.crestLights, { x = x, y = y, t0 = now(), life = e.light })
        end
    elseif kind == "sporemother" then
        Effects.spawn(x, y, 10, hex("#9BFF3C"), 120, 2)
        Sound.play("spore_puff", 1, fx.panX(x))
    elseif kind == "jet" then
        Sound.play("snipershot", 1.4)
    elseif kind == "spines" then
        Sound.play("shoot", 0.8)
    elseif kind == "coil" then
        Sound.play("snipercharge", 1.6)
    elseif kind == "lob" then
        Sound.play("pounce", 1.3)
    elseif kind == "lash" then
        Sound.play("dash", 1.5)
    elseif kind == "mortar" then
        Effects.addRing(x, y, e.radius or 70, 0.3)
        Effects.spawn(x, y, 16, hex("#FFB35C"), 220, 3)
        Effects.gore(x, y, 1.2)
        Sound.play("bomb", 1.3)
        shake(0.25)
    elseif kind == "arc" then
        Sound.play("zap", 2.2, fx.panX(x))                     -- (Light's arcs: a tiny crack)
        -- (The Spine's cards name the far end x2, y2; the others tx, ty.)
        local x2, y2 = e.tx or e.x2, e.ty or e.y2
        if x2 and y2 then fx.arcs[#fx.arcs + 1] = { x1 = x, y1 = y, x2 = x2, y2 = y2, t0 = now() } end
    -- Phase 5 (arsenal.lua): more sources of damage.
    elseif kind == "crit" then                       -- Predator's Eye
        Effects.spawn(x, y, 7, AMBER, 150, 2, -30)
        Sound.play("hit", 1.45)
    elseif kind == "arsenalburst" then
        local c = fx.BURST_COLOR[e.burst] or AMBER
        Effects.addRing(x, y, e.radius or 60, 0.22)
        Effects.spawn(x, y, 12, c, 200, 3)
        if e.burst == "bloom" or e.burst == "scent" then Effects.gore(x, y, 1.2) end
        Sound.play("kill", e.burst == "bloom" and 0.6 or 0.85)
        if e.burst == "bloom" then shake(0.2) end
    elseif kind == "flare" then                      -- Flare Gland: kept faint (photosensitivity)
        app.flash = math.max(app.flash, 0.06)
        Sound.play("shieldup", 0.7)
    elseif kind == "reefheart" then
        Effects.addRing(x, y, e.radius or 160, 0.3)
        Effects.spawn(x, y, 20, CORAL, 230, 3)
        Sound.play("bomb", 1.4)
        shake(0.15)
    elseif kind == "plant" then                      -- Anemone Seed
        Effects.spawn(x, y, 8, MINT, 80, 2, -20)
        Sound.play("pickup", 0.8)
    -- Pack Hunter's lunge. (It was "shadow", the leviathan's own event, so a
    -- crossing leviathan drew a bolt with no end and crashed: playtest
    -- 2026-11-30, main.lua drawArcs.)
    elseif kind == "packshadow" then
        fx.arcs[#fx.arcs + 1] = { x1 = x, y1 = y, x2 = e.tx, y2 = e.ty, t0 = now(), shadow = true }
        Effects.gore(e.tx, e.ty, 0.8)
        Sound.play("dash", 1.3)
    elseif kind == "leviathan" then                  -- Leviathan's Call
        fx.leviathan = { x = x, y = y, width = e.width or 110, t0 = now() }
        Sound.play("bomb", 0.55)
        shake(0.5)
        rumble(0.8, 1, 0.3)
    elseif kind == "vent" then                       -- Hydrothermal Vent
        Effects.spawn(x, y, 14, fx.EMBER, 260, 3, -200)
        Sound.play("bomb", 1.7)
    elseif kind == "undertow" then                   -- Undertow (keystone): a shot turns back
        Effects.addRing(x, y, 26, 0.18)
        Effects.spawn(x, y, 8, fx.INK, 160, 2)
        Sound.play("pickup", 0.7)
    elseif kind == "livingjaw" then                  -- Living Jaw (keystone): a phantom strike
        Effects.addRing(x, y, 70, 0.25)
        Sound.play("dash", 0.55)
    elseif kind == "thrallrise" then                 -- Thrall (keystone): a kill rises, mint
        Effects.spawn(x, y, 14, MINT, 150, 3)
        Effects.addRing(x, y, 30, 0.2)
        Sound.play("shieldup", 1.6)
    elseif kind == "meatshield" then                 -- Meat Shield (keystone): purse meat takes the hit
        Effects.gore(x, y, 1.6)
        Effects.addRing(x, y, 120, 0.3)
        Sound.play("shieldbreak", 1.25)
        shake(0.25)
    elseif kind == "cloak" then                      -- Vampire Squid
        Effects.addRing(x, y, e.radius or 120, 0.35)
        Effects.spawn(x, y, 30, fx.INK, 180, 4)
        Sound.play("dash", 0.6)
        Sound.play("hit", 1.9)
    elseif kind == "caustic" then
        if e.bubble then Effects.addSprite("cardfx_bits", "bubble_pop", x, y, false, 0, { glow = 0.9 }) end   -- (an Acid Bubble bursting: art job 7)
        Effects.spawn(x, y, 10, MINT, 140, 2)
        Sound.play("acid_sizzle", 1, fx.panX(x))
    elseif kind == "ghost" then
        Effects.spawn(x, y, 5, IVORY, 90, 2)
    elseif kind == "rebound" then
        Effects.spawn(x, y, 3, MINT, 70, 2)
    elseif kind == "pilotblock" then
        Effects.spawn(x, y, 8, IVORY, 120, 2)
        Sound.play("hit", 1.3)
    elseif kind == "baitnip" then
        Effects.gore(x, y, 0.25)
    elseif kind == "coldlight" then
        fx.coldFlash = now()
        Sound.play("bombready", 0.7)
    elseif kind == "kill" then
        fx.dissolveFrom(e.enemy)                        -- its body burns away (fx.drawDying)
        -- The chain climbs the kill sound up to an octave.
        Sound.play("kill", 1 + math.min(app.game and app.game.chain or 0, 30) / 30)
        if e.type == "drone" or e.type == "diver" then
            Effects.addSprite("explosion_small", "burst", x, y)
            Effects.gore(x, y, 1)
        else
            Effects.addSprite("explosion_medium", "burst", x, y)
            Effects.gore(x, y, 1.6)
        end
        if e.type == "mothership" then
            Sound.motherActive = false
            Sound.stopHum()
            Effects.gore(x, y, 3.5)
            freeze(0.05)
            shake(0.3)
        end
    elseif kind == "mothership" then
        Sound.motherActive = true
    elseif kind == "mothergone" then
        Sound.motherActive = false
        Sound.stopHum()
    elseif kind == "dive" then
        Sound.play("enemy_dive", 1, fx.panX(x))                -- (a fish attacking you: its own sound)
    elseif kind == "warp" then
        Sound.play("warp")
    elseif kind == "entrywarn" then
        -- A flight is about to swim in here (swarm.lua queueFlight): a whoosh
        -- from its side.
        Sound.play("entry_whoosh", 1, fx.panX(x))
        fx.entryWarns[#fx.entryWarns + 1] = { x = x, y = y, side = e.side, path = e.path, t0 = now(), dur = e.t or 0.8 }
    elseif kind == "snipercharge" then
        Sound.play("snipercharge")
    elseif kind == "snipershot" then
        Sound.play("snipershot")
        Effects.spawn(x, y, 3, GORE.blood, 90, 2)
    elseif kind == "pickup" then
        -- Eating: each bite in a feeding streak slurps a note higher, and
        -- the morsel flies into the growth bar.
        local t = now()
        fx.eatStreak = (t - fx.lastEat < 0.6) and math.min(fx.eatStreak + 1, 14) or 0
        fx.lastEat = t
        Sound.play("pickup", 2 ^ (fx.eatStreak / 12))
        Effects.addSprite("scrap_sparkle", "sparkle", x, y)
        if app.settings.reducedMotion then
            fx.barPop = math.min(1, fx.barPop + 0.35)    -- straight into the bar
        elseif e.kind ~= "shield" and #fx.morsels < 40 then
            fx.morsels[#fx.morsels + 1] = { wx = x, wy = y, t = 0 }
        end
    elseif kind == "aurapulse" then
        fx.auraAt = now()                              -- the Anglerfish's aura swells (fx.drawAnglerAura)
    elseif kind == "skippearls" then
        -- A skip, or Calm Waters, at full chitin pays Pearls.
        app.toast = { text = "+" .. (e.pearls or 0) .. " PEARLS", color = AMBER, t0 = now() }
        Sound.play("pickup", 1.3)
    elseif kind == "moltpick" then
        -- The molt (the design review, 2026-11-30): the creature grows into the
        -- next depth, and a pick of four opens with it. A low
        -- bell and a chime, a shake, a flash, a shockwave (fx.SHOCK), and the
        -- pick screen's MOLT banner swells in (drawDraft).
        Sound.play("levelup", 0.6)
        Sound.play("bombready", 0.8)
        shake(0.3)
        app.flash = math.max(app.flash, 0.3)
        fx.moltAt = now()
    elseif kind == "levelup" then
        -- A bell, a "+1 LVL" that glows and drifts off, and a wave of light
        -- down the creature's body as it ripples (fx.levelGlow).
        Sound.play("levelup")
        fx.lvPop, fx.barPop = 1, 1
        fx.levelGlow = 1
        local last = fx.levelTexts[#fx.levelTexts]
        if last and now() - last.t0 < 0.25 then
            last.n = last.n + 1                         -- several levels at once: one "+2 LVL"
        else
            fx.levelTexts[#fx.levelTexts + 1] = { wx = x, wy = y, t0 = now(), n = 1 }
        end
        Effects.spawn(x, y, 14, MINT, 140, 2, -60)
        Effects.spawn(x, y, 8, IVORY, 110, 2, -80)
    elseif kind == "bite" then
        -- A dash bite: a growl as it pounces, the prey torn apart, and the
        -- meat (four times a pickup's) streaming into the growth bar.
        if now() - (fx.lastPounce or -1) > 0.08 then
            Sound.play("pounce")
            fx.lastPounce = now()
        end
        Effects.gore(x, y, 1.8)
        freeze(0.03)
        shake(0.12)
        local m = e.meat or 0
        if m > 0 then
            -- Make the bonus plain: "+N MEAT  X4 FEAST" joins the stream under
            -- the growth bar with a bling (bites in one dash add up), and
            -- big amber morsels fly into the bar.
            fx.addFeast(m)
            fx.barPop = 1
            if not app.settings.reducedMotion then
                for k = 1, math.min(m, 8) do
                    if #fx.morsels >= 40 then break end
                    fx.morsels[#fx.morsels + 1] = { wx = x + (k - 4) * 5, wy = y + ((k % 2) * 2 - 1) * 4,
                        t = -0.03 * k, feast = true }
                end
            end
        end
    elseif kind == "barbs" then
        Effects.spawn(x, y, 10, IVORY, 220, 2)
    elseif kind == "ink" then
        Effects.spawn(x, y, 18, VOID, 120, 4, -30)
        Sound.play("ink_whoosh", 1, fx.panX(x))
    elseif kind == "shieldup" then
        Sound.play("shieldup")
        Effects.addSprite("scrap_sparkle", "sparkle", x, y)
        Effects.spawn(x, y, 14, MINT, 160, 3)
    elseif kind == "bossenter" then
        ui.tip("boss")
        app.toast = { text = (e.name or "BOSS"):upper(), color = CORAL, t0 = now() }
        Sound.play("wave", 0.6)
        shake(0.45)
        rumble(0.6, 0.8, 0.5)
    elseif kind == "bosstell" and e.rig == "eel" then
        Sound.duck(0.7, 0.5)                                   -- (the music dips under a tell)
        -- The eel's voice (deep, throaty): its jaw's creak, the lunge's
        -- coil, the gulp's suction.
        local mv = e.move
        if mv == "lunge" or mv == "lungefeed" or mv == "lungefeed2" then Sound.play("eel_coil")
        elseif mv == "gulp" or mv == "engulf" then Sound.play("eel_gulp")
        elseif mv == "coil" then Sound.play("eel_creak", 0.8)
        else Sound.play("eel_creak") end
    elseif kind == "bosstell" and e.rig == "squid" then
        Sound.duck(0.7, 0.5)
        -- The squid's (its clock ticks the rest: squidtick): the spear's
        -- whine, the ball's and the ink's suck, the jet's pressure.
        local mv = e.move
        if mv == "spear" or mv == "gaze" then Sound.play("squid_whine")
        elseif mv == "ball" or mv == "ink" or mv == "inklanes" or mv == "beak" then Sound.play("squid_suck")
        elseif mv == "lunge" then Sound.play("eel_coil", 1.25)
        elseif mv == "jet" then Sound.play("eel_coil", 1.25) end
    elseif kind == "squidtick" then
        Sound.duck(0.75, 0.3)
        Sound.play("squid_tick", e.last and 1.5 or 1)
    elseif kind == "bosstell" then
        Sound.duck(0.7, 0.5)
        -- (the jellyfish's tells their own: its charge gathering, its overcharge)
        local mv = e.move
        if mv == "overcharge" or (mv == "spin" and e.live) then Sound.play("overcharge")
        elseif mv == "lash" or mv == "double" or mv == "grab" then Sound.play("jelly_charge")
        else Sound.play("snipercharge", 0.8) end
    elseif kind == "jellycrack" then                     -- a lash's crack
        Sound.play("zap", 1.3)
    elseif kind == "jellyzap" then                       -- the overcharge spent: the discharge
        Sound.play("zap", 0.8)
        app.flash = math.max(app.flash, 0.08)
    elseif kind == "bossfire" then
        Sound.play("enemyshoot", 0.8)
    elseif kind == "bosshit" then
        fx.bossFlash = 0.6
        Effects.gore(x, y, 0.5)
        Sound.play("hit", 0.8)
    elseif kind == "bossblock" then
        if e.parry then                                  -- a parry: a dash bite on a limb mid-strike
            Effects.addRing(x, y, 120, 0.35)
            Effects.spawn(x, y, 22, IVORY, 320, 3)
            Effects.spawn(x, y, 10, fx.EMBER, 220, 2)
            app.toast = { text = "PARRIED", color = AMBER, t0 = now() }
            Sound.play("parry"); Sound.duck(0.6, 0.08)
            app.flash = math.max(app.flash, 0.12)
            freeze(0.08)
            shake(0.35)
        else
            Effects.spawn(x, y, 3, IVORY, 120, 2)
            Sound.play("hit", 1.9)
        end
    elseif kind == "closedodge" then                     -- a dash through a strike as it lands
        Effects.addRing(x, y, 90, 0.3)
        Effects.spawn(x, y, 14, MINT, 260, 2)
        app.toast = { text = "CLOSE DODGE", color = MINT, t0 = now() }
        Sound.play("closedodge")
        freeze(0.05)
    elseif kind == "bosspart" then
        Sound.play("bomb")
        if e.boss then fx.breakPart(e.boss, e.boss.parts[e.part], 1) end
        Effects.addSprite("explosion_medium", "burst", x, y)
        Effects.gore(x, y, 3)
        freeze(0.06)
        shake(0.4)
        rumble(0.7, 0.9, 0.2)
    elseif kind == "bossarmor" then                    -- (its armor took the hit: bosskit.lua)
        Effects.spawn(x, y, 3, IVORY, 110, 2)
        Sound.play("hit", 1.4)
    elseif kind == "armorcrack" then                   -- a Jaw cracked a boss's armor off (bosskit.lua)
        Effects.addRing(x, y, 110, 0.25)
        Effects.spawn(x, y, 16, IVORY, 260, 3)
        Sound.play("parry", 0.8)
    elseif kind == "channelbite" then                  -- a dash bite on a channelling boss
        Effects.addRing(x, y, 70, 0.2)
        Sound.play("zap", 1.6)
    elseif kind == "swallowed" then                    -- the gulper's snap caught the creature (gulper.lua)
        Sound.play("eel_gulp", 0.8); Sound.duck(0.5, 0.3)
        Effects.addRing(x, y, 120, 0.3)
        app.toast = { text = "SWALLOWED: DASH TO BITE OUT", color = CORAL, t0 = now() }
        shake(0.5)
        rumble(0.7, 0.9, 0.4)
    elseif kind == "swallowburst" then                 -- it bit its way out
        Effects.gore(x, y, 3, Effects.world)
        Effects.addRing(x, y, 200, 0.45)
        app.toast = { text = "BURST OUT", color = MINT, t0 = now() }
        Sound.play("parry"); Sound.duck(0.6, 0.08)
        app.flash = math.max(app.flash, 0.16)
        freeze(0.1)
        shake(0.5)
    elseif kind == "channelbreak" then                 -- three: the channel broken, the boss stunned and open
        Effects.addRing(x, y, 160, 0.4)
        Effects.spawn(x, y, 28, MINT, 340, 3)
        app.toast = { text = "BROKEN", color = MINT, t0 = now() }
        Sound.play("parry"); Sound.duck(0.6, 0.08)
        app.flash = math.max(app.flash, 0.14)
        freeze(0.1)
        shake(0.4)
    elseif kind == "bossenrage" then                   -- the channel completed: it enrages
        app.toast = { text = "ENRAGED", color = CORAL, t0 = now() }
        Sound.play("bossdeath", 1.6)
        shake(0.3)
    elseif kind == "bossmarks" then                    -- a salvo of marks is coming
        Sound.play("tell_mine", 1.2)
    elseif kind == "markburst" then
        Sound.play("zap", 1.8)
    elseif kind == "bossbeams" then
        Sound.play("overcharge", 0.7)
    elseif kind == "bossvolley" then
        Sound.play("tell_pulse", 0.8)
    elseif kind == "laneburst" then
        Sound.play("zap", e.look == "ink" and 0.8 or 1.5)
    elseif kind == "jellycurtain" then
        Sound.play("jelly_charge", 1.3)
    elseif kind == "bosssummon" then
        Effects.addRing(x, y, 50, 0.25)
        Sound.play("warp", 0.7)
    elseif kind == "bossphase" then
        Sound.play("bombready", 0.7)
        app.flash = math.max(app.flash, 0.12)
        shake(0.3)
    elseif kind == "bosscharge" then
        Sound.play("pounce", 0.8)
        shake(0.2)
    -- The content pass: mines, hooks, shoals, rifts, elites, the shadow.
    elseif kind == "minefuse" or kind == "hooklock" then
        Sound.play(kind == "minefuse" and "tell_mine" or "tell_hook")
    elseif kind == "mineburst" then
        Sound.play("bomb", 0.5)
        shake(0.12)
    elseif kind == "hookrush" or kind == "riftstrike" then
        Sound.play("pounce", 1)
        shake(kind == "riftstrike" and 0.2 or 0.1)
    elseif kind == "scatter" or kind == "blink" then
        Sound.play("warp", 0.6)
    elseif kind == "congasplit" then                       -- (a Conga chain cut: the fish behind leads)
        Sound.play("warp", 0.5, fx.panX(x))
        Effects.addRing(x, y, 26, 0.18)
    elseif kind == "rifttell" then
        Sound.play("dive", 0.6)
    -- The new attackers (attackers.lua).
    elseif kind == "lobthrow" or kind == "ambushrise" then
        Sound.play("enemy_dive", kind == "lobthrow" and 1.3 or 0.8, fx.panX(x))
    elseif kind == "lobburst" then
        if not e.harmless then Sound.play("bomb", 0.45); shake(0.1) end
        -- (Its burst, bombardier_sac's, sized to its ring: the art fills 58 px.)
        Effects.addSprite("bombardier_sac", "burst", x, y, false, 0,
            { k = (e.r or 58) / 58, alpha = 0.75, glow = fx.light.glow })
    elseif kind == "pulsecharge" or kind == "beamcharge" or kind == "ambushtell" then
        -- (each attack's tell its own: research/sound-design.md, Tier 1)
        Sound.play((kind == "pulsecharge" and "tell_pulse") or (kind == "beamcharge" and "tell_beam") or "tell_ambush")
    elseif kind == "pulsering" or kind == "beamfire" then
        Sound.play("snipershot", kind == "pulsering" and 0.7 or 0.5)
        if kind == "beamfire" then shake(0.08) end
    elseif kind == "ambushstrike" then
        Sound.play("pounce", 1)
        shake(0.2)
    elseif kind == "sweepwarn" then
        Sound.play("entry_whoosh", 0.9, fx.panX(x))
    elseif kind == "pilferin" or kind == "pilfer" then
        Sound.play("enemy_dive", kind == "pilfer" and 1.6 or 1.2, fx.panX(x))
    elseif kind == "pilferescape" then
        if (e.loot or 0) > 0 then Sound.play("hit", 0.5) end
    elseif kind == "broodswell" then
        Sound.play("tell_brood")
    elseif kind == "cloud" then
        Sound.play("hit", 0.6)
    elseif kind == "shadow" or kind == "gapetell" then
        Sound.play("bombready", kind == "shadow" and 0.5 or 0.9)
    elseif kind == "gape" then
        Sound.play("bossdeath", 0.8)
        shake(0.7)
        app.flash = math.max(app.flash, 0.25)
    elseif kind == "bossslam" then
        Sound.play("bomb", 0.8)
        shake(0.45)
        Effects.spawn(x, y, 22, CORAL, 260, 3)
    elseif kind == "bossdead" then
        -- It breaks apart (playtest 2026-11-29): every part still on it
        -- (the core, any armour) shatters into chunks, under a white flash,
        -- two shockwaves and a rainbow burst, as its meat cloud bursts out.
        app.toast = { text = (e.name or "BOSS"):upper() .. " FALLS", color = AMBER, t0 = now() }
        Sound.play("bossdeath")
        fx.bossFellAt = now()
        local b = e.boss
        if b then
            for _, part in ipairs(b.list) do
                if part.core or not part.dead then fx.breakPart(b, part, 1.5) end
            end
        end
        Effects.gore(x, y, 5)
        Effects.gore(x - 50, y + 10, 3)
        Effects.gore(x + 50, y + 10, 3)
        Effects.spawn(x, y, 40, IVORY, 320, 3)
        for k = 0, 11 do Effects.spawn(x, y, 5, { fx.rainbow(k / 12) }, 460, 3, 40) end
        Effects.addRing(x, y, 300, 0.55)
        Effects.addRing(x, y, 160, 0.3)
        app.flash = math.max(app.flash, 0.45)
        freeze(0.2)
        shake(1.0)
        rumble(1, 1, 0.8)
    elseif kind == "locked" then
        fx.lockedAt = now()
        Sound.play("hit", 0.6)
    elseif kind == "rupture" then
        Effects.gore(x, y, 1.2)
        Effects.addRing(x, y, e.radius or 60, 0.2)
        Sound.play("kill", 0.7)
    elseif kind == "plague" then
        Effects.spawn(x, y, 6, VIOLET, 60, 2, -20)
    elseif kind == "pulse" then
        Effects.addRing(x, y, e.radius or 150, 0.3)
        Effects.spawn(x, y, 24, { 1, 0.45, 0.8 }, 260, 3)
        Sound.play("bomb", 1.3)
        app.flash = math.max(app.flash, 0.1)
        shake(0.3)
    elseif kind == "beat" then                       -- Pounding Heart: the beat (a stand-in cue)
        Effects.addRing(x, y, 44, 0.2)
        Sound.play("bombready", 0.8)
    elseif kind == "refund" then
        Effects.spawn(x, y, 8, MINT, 120, 2)
        Sound.play("bombready", 1.5)
    elseif kind == "lurecast" then
        Sound.play("dash", 1.45)                          -- the Anglerfish flicks a lure out
    elseif kind == "lurebite" then
        Effects.gore(x, y, 0.6)
        if e.enemy then fx.hitFlash[e.enemy] = 0.07 end
        Sound.play("hit", 1.25)
    elseif kind == "lureblock" then
        Effects.spawn(x, y, 6, AMBER, 110, 2, -20)
        Sound.play("pickup", 1.6)
    elseif kind == "ventrumble" then                    -- (a vent about to erupt: attackers.lua)
        ui.tip("vent")
        Sound.play("tell_vent", nil, fx.panX(x))
    elseif kind == "venterupt" then
        Sound.play("vent_erupt", nil, fx.panX(x))
        shake(0.12)
    elseif kind == "raycharge" then                     -- (an Electric Ray charging: attackers.lua)
        Sound.play("tell_ray", nil, fx.panX(x))
    elseif kind == "rayfire" then
        ui.tip("ray")
        Sound.play("ray_line", nil, fx.panX(x))
        shake(0.15)
    elseif kind == "convoy" then                        -- (a Convoy's carrier sets out: attackers.lua)
        ui.tip("convoy")
        app.toast = { text = "A CARRIER CROSSES", color = AMBER, t0 = now() }
        Sound.play("convoy_horn", nil, fx.panX(x))
    elseif kind == "convoyescape" then
        app.toast = { text = "THE CARRIER GOT AWAY", color = CORAL, t0 = now() }
        Sound.play("warp", 0.6, fx.panX(x))
    elseif kind == "convoyloot" then
        app.toast = { text = "ITS HOLD: A FREE UPGRADE", color = MINT, t0 = now() }
        Sound.play("levelup", 0.8)
        Effects.gore(x, y, 2)
    elseif kind == "latch" then                         -- (a Latcher clinging: attackers.lua)
        Sound.play("latch_on", nil, fx.panX(x))
        ui.tip("latch")
    elseif kind == "unlatch" then
        Sound.play("latch_off", nil, fx.panX(x))
        Effects.spawn(x, y, 4, IVORY, 140, 2)
    elseif kind == "descent" then                       -- (an event taken between depths: descent.lua)
        app.toast = { text = Descent.DEFS[e.id].name, color = AMBER, t0 = now() }
        Sound.play("pickup")
    elseif kind == "biome" then                         -- (a new depth's first wave: waves.lua Waves.BIOMES)
        fx.themeBanner = { name = e.name, blurb = e.blurb, t0 = now() }
        Sound.play("tell_pulse", 0.7)
    elseif kind == "carcassbite" then                   -- (a dash bite into the Whale Fall: attackers.lua)
        fx.carcassBite = now()
        Sound.play("eel_gulp", 0.9, fx.panX(x))
        Effects.spawn(x, y, 10, CORAL, 170, 3)
        Effects.spawn(x, y, 6, AMBER, 120, 2)
        shake(0.12)
    elseif kind == "netdrop" then                       -- (a Ghost Net sinks in: attackers.lua)
        Sound.play("entry_whoosh", 0.6, fx.panX(x))
        ui.tip("net")
    elseif kind == "netcatch" then                      -- (a fish caught in it)
        Effects.spawn(x, y, 3, IVORY, 60, 2)
    elseif kind == "nettear" then                       -- (a dash tears through it)
        Sound.play("latch_off", 1, fx.panX(x))
        Effects.spawn(x, y, 12, IVORY, 180, 2)
        shake(0.1)
    elseif kind == "seeps" then                         -- (the Cold Seep's columns: attackers.lua)
        ui.tip("seep")
    elseif kind == "seepride" then                      -- (a dash carried up a column)
        Sound.play("ink_whoosh", 0.9, fx.panX(x))
        Effects.spawn(x, y, 10, IVORY, 160, 2)
    elseif kind == "baitball" then                      -- (the Sardine Run's ball streams in: attackers.lua)
        Sound.play("entry_whoosh", 0.8, fx.panX(x))
        ui.tip("sardines")
    elseif kind == "scavenge" then                      -- (a scavenger settles on the carcass)
        Effects.spawn(x, y, 3, MINT, 60, 2)
        ui.tip("whale")
    elseif kind == "champion" then                      -- (a depth's champion arrives: champions.lua)
        fx.themeBanner = { name = e.name, blurb = e.blurb, t0 = now() }
        Sound.play("wave", 0.8)
        shake(0.35)
        ui.tip("champion")
    elseif kind == "championdown" then
        app.toast = { text = "CHAMPION EATEN", color = MINT, t0 = now() }
        Sound.play("bossdeath", 0.7)
        Effects.gore(x, y, 2.5)
        shake(0.5)
    elseif kind == "championtell" then
        Sound.play((e.move == "lunge") and "tell_hook" or ((e.move == "flare") and "snipercharge" or "tell_pulse"), 0.9, fx.panX(x))
    elseif kind == "championtoll" then
        Sound.play("bomb", 0.55, fx.panX(x))
    elseif kind == "championflare" then
        Sound.play("snipershot", 0.9, fx.panX(x))
    elseif kind == "championlunge" then
        Sound.play("pounce", 0.9, fx.panX(x))
    elseif kind == "chaindrift" then                    -- (a Chain pair leaving its slots: attackers.lua)
        ui.tip("chain")
        Sound.play("tell_chain", nil, fx.panX(x))
    elseif kind == "chainlive" then
        Sound.play("chain_live", nil, fx.panX(x))
    elseif kind == "coilrear" then                      -- (a Coiler rearing in its slot: attackers.lua)
        Sound.play("tell_coil", nil, fx.panX(x))
    elseif kind == "coilstart" then
        ui.tip("coil")
        Sound.play("coil_ring", nil, fx.panX(x))
    elseif kind == "coilbreak" then                     -- (dashed out of its ring)
        Sound.play("coil_break", nil, fx.panX(x))
        Effects.addRing(x, y, 40, 0.2)
    elseif kind == "mend" then                          -- (a Cleaner Wrasse mending a fish: attackers.lua)
        Effects.spawn(x, y, 2, MINT, 60, 2)
    elseif kind == "mendstart" then
        ui.tip("mend")
        Sound.play("mend", nil, fx.panX(x))
    elseif kind == "shellreflect" then                -- (an elder's shell turns a glob back: game.lua)
        Sound.play("shell_reflect", nil, fx.panX(x))
    elseif kind == "shellcrack" then                    -- (a Shieldback's shell cracked open by spit)
        Sound.play("shell_crack", nil, fx.panX(x))
        Effects.spawn(x, y, 10, IVORY, 200, 3)
    elseif kind == "shieldblock" then                   -- (a glob glancing off a Shieldback's shell)
        ui.tip("shell")
        Sound.play("shell_glance", nil, fx.panX(x))
        Effects.spawn(x, y, 4, IVORY, 120, 2)
        for _, a in ipairs(app.game and app.game.aliens or {}) do
            if a.type == "shieldback" and math.abs(a.cx - x) < a.w and math.abs(a.cy - y) < a.h then fx.shellFlash[a] = now() end
        end
    elseif kind == "absorb" then
        -- The Deepshell swallows a shot (or a bitten fish) and loads a shell.
        Effects.spawn(x, y, 8, AMBER, 120, 2, -30)
        Sound.play("pickup", 1.2 + 0.15 * (e.charges or 1))
    elseif kind == "shell" then
        Sound.play("bomb", 1.5)
        Effects.spawn(x, y, 14, AMBER, 200, 3, 40)
        shake(0.12)
        rumble(0.4, 0.6, 0.1)
    elseif kind == "frenzybite" then
        -- A frenzied fish tears into its neighbour.
        Effects.gore(x, y, 0.7)
        if e.enemy then fx.hitFlash[e.enemy] = 0.07 end
        Sound.play("hit", 0.75)
    elseif kind == "frenzy" then
        Effects.spawn(x, y, 10, fx.EMBER, 120, 2, -40)
        Sound.play("snipercharge", 1.5)
    elseif kind == "paralyse" then
        Effects.spawn(x, y, 8, IVORY, 90, 2, -20)
        Sound.play("shieldup", 1.6)
    elseif kind == "combo" then
        app.comboPop = 1
        shake(0.1)
    elseif kind == "hit" then
        Sound.play("hit")
        Effects.addSprite("hit_spark", "spark", x, y)
        if e.enemy then fx.hitFlash[e.enemy] = 0.07 end
        Effects.spawn(x, y, 3, GORE.blood, 90, 2, 80)
    elseif kind == "shieldbreak" then
        Sound.play("shieldbreak")
        Sound.duck(0.7, 0.15)                                  -- (a hit on you: the music dips)
        Effects.addSprite("deflector", "break", x, y, false, fx.rig and (fx.rig.heading - fx.UP) or nil,
            { k = fx.growK })                                  -- (as big as the creature has grown)
        Effects.spawn(x, y, 18, MINT, 215, 3)
        Effects.spawn(x, y, 8, IVORY, 150, 2)
        freeze(0.08)
        shake(0.5)
    elseif kind == "rescue" then
        Sound.play("rescue")
    elseif kind == "bomb" then
        Sound.play("bomb")
        Effects.addSprite("explosion_medium", "burst", x, y)
        Effects.addRing(x, y, e.radius or 260, 0.45)
        -- Kept gentle and brief: big full-screen flashes are harsh and can
        -- affect photosensitive players. Living Carapace's free blasts can
        -- come often, so theirs is fainter still.
        app.flash = e.rescue and 0.28 or (e.free and 0.08 or 0.18)
        Effects.gore(x, y, 3)
        shake(0.35)
    elseif kind == "jaw" then
        Sound.play("dash")
        Effects.spawn(x, y, 8, GORE.blood, 160, 3)
        rumble(0.5, 0.7, 0.15)
    elseif kind == "jawbite" then
        -- The second jaw closes on everything around it.
        Sound.play("bomb")
        Effects.addSprite("explosion_medium", "burst", x, y)
        Effects.addRing(x, y, e.radius or 120, 0.3)
        app.flash = math.max(app.flash, 0.1)
        Effects.gore(x, y, 3.2)
        freeze(0.06)
        shake(0.35)
        rumble(0.8, 1.0, 0.2)
    elseif kind == "dashburst" then
        if e.gorge then
            Sound.play("bomb")
            app.flash = math.max(app.flash, 0.12)
            Effects.gore(x, y, 3.5)
            freeze(0.07)
            shake(0.4)
            rumble(0.8, 1.0, 0.2)
        else
            Sound.play("kill")
            Effects.gore(x, y, 1.2)
            shake(0.08)
        end
        if e.ang then                                  -- the Eel's snap (fx.drawSnaps)
            fx.snaps[#fx.snaps + 1] = { x = x, y = y, ang = e.ang, half = e.half or 0.6, r = e.radius or 150,
                gorge = e.gorge, t0 = now() }
        else
            Effects.addRing(x, y, e.radius or 80, e.gorge and 0.35 or 0.2)
        end
    elseif kind == "gorge" then
        Sound.play("bombready")
        Effects.spawn(x, y, 16, GORE.blood, 140, 3, -40)
    elseif kind == "molt" then
        local name = (e.form == 3) and "LEVIATHAN" or "ADULT"
        app.toast = { text = "MOLT: " .. name .. " FORM", color = AMBER, t0 = now() }
        Sound.play("wave")
        app.flash = math.max(app.flash, 0.2)
        Effects.spawn(x, y, 40, MINT, 300, 3)
        Effects.spawn(x, y, 24, IVORY, 220, 2)
        freeze(0.1)
        shake(0.5)
        rumble(0.7, 0.9, 0.35)
    elseif kind == "bombready" then
        Sound.play("bombready")
    elseif kind == "dash" then
        Sound.play("dash")
        if fx.rig then
            local d = e.dirX or 0
            fx.rig.kickSide = (d < 0 and -1) or (d > 0 and 1) or -fx.rig.kickSide
            fx.rig.kick = 1
        end
        app.dashFx = { start = now(), dirX = e.dirX or 0 }
        -- A burst of rising bubbles where the dash left from.
        Effects.spawn(x, y, 10, IVORY, 110, 2, -80)
        Effects.spawn(x, y, 5, MINT, 150, 3, -60)
        rumble(0.35, 0.55, 0.12)
    elseif kind == "dashghost" then
        if app.sprites then
            local art = app.playerArt(app.game)
            local anim, frame, flip = app.playerPose(now(), art)
            local st = app.game.player and fx.swim[app.game.player]
            local rot = st and st.lean or 0
            if fx.rig and fx.rig.art == art then
                anim, frame, flip = "idle", app.sprites:frameAt(art, "idle", now()), false
                rot = fx.rig.heading - fx.UP
            end
            fx.ghosts[#fx.ghosts + 1] = { x = x, y = y, anim = anim, frame = frame, flip = flip, age = 0,
                art = art, rot = rot }
        end
    elseif kind == "theme" then                         -- a themed wave begins (waves.lua THEMES): its banner
        fx.themeBanner = { name = e.name, blurb = e.blurb, t0 = now() }
        Sound.play("tell_pulse", 0.8)
    elseif kind == "wave" then
        Sound.motherActive = false                         -- a crossing mothership leaves with the wave
        Sound.stopHum()
        Sound.play("wave")
        Effects.spawn(x, y, 12, IVORY, 145, 3)
    elseif kind == "splash" then
        Effects.spawn(x, y, 5, MINT, 120, 2)
    elseif kind == "sporering" then
        Sound.play("spore_puff", 0.8, fx.panX(x))
        Effects.spawn(x, y, 16, MINT, 200, 2)
    elseif kind == "victory" then
        fx.bankRun()
        Sound.play("wave")
        Effects.gore(x, y, 4)
        Effects.spawn(x, y, 24, MINT, 220, 3)
    elseif kind == "gameover" then
        fx.bankRun()
        Sound.motherActive = false
        Sound.stopHum()
        Sound.play("gameover")
        Sound.play("shieldbreak", 0.7)
        fx.shatterCreature(app.game, x, y)
        Effects.addSprite("hurt_burst", "burst", x, y)
        Effects.addSprite("explosion_medium", "burst", x, y)
        Effects.gore(x, y, 3)
        Effects.spawn(x, y, 14, MINT, 170, 2)
        shake(0.7)
    end
end

-- The UI kit: fonts, panels, buttons, bars, layers, icons (ui_kit.lua).
local Kit = require("ui_kit")
local drawHudIcon, hudIconName, drawDim = Kit.drawHudIcon, Kit.hudIconName, Kit.drawDim
local drawPanel, drawItemIcon, formatTime = Kit.drawPanel, Kit.drawItemIcon, Kit.formatTime
local drawIconRow, drawItemIconPlain, drawFocus = Kit.drawIconRow, Kit.drawItemIconPlain, Kit.drawFocus
local buildFonts = Kit.buildFonts

-- The settings, the profile and the credits (ui_settings.lua).
require("ui_settings")

-- The HUD, the footer, the tips, the banners and the fusion (ui_hud.lua).
local Hud = require("ui_hud")
local drawToast, drawHUD, drawFooter = Hud.drawToast, Hud.drawHUD, Hud.drawFooter

-- The title: the creature screen, the reef and the splash (ui_title.lua).
local Title = require("ui_title")
local drawTitle = Title.drawTitle

-- The run's end: its log, its bank, the summary and the wave clear (ui_summary.lua).
local Summary = require("ui_summary")
local drawSummary, drawWaveClear = Summary.drawSummary, Summary.drawWaveClear


-- The creature as drawn (fx_player.lua).
local Player = require("fx_player")
local drawPlayer, drawPickups, drawGhosts = Player.drawPlayer, Player.drawPickups, Player.drawGhosts
local drawJaw, updateGhosts = Player.drawJaw, Player.updateGhosts

-- The fish, their tells and the hazards (fx_enemies.lua).
local Enemies = require("fx_enemies")
local drawTelegraphs, drawShadows, drawAliens = Enemies.drawTelegraphs, Enemies.drawShadows, Enemies.drawAliens


-- The creature's shots, bites, arcs and pools, and the fish's fire (fx_shots.lua).
local Shots = require("fx_shots")
local poolHash, drawBullets = Shots.poolHash, Shots.drawBullets

-- The creature's familiars, thralls and arsenal (fx_arsenal.lua).
require("fx_arsenal")

-- The bosses and their hazards and bars (fx_bosses.lua).
require("fx_bosses")


-- Icons: a card's, in icons_items.


-- The menus: main, pause, corners and the saved run (ui_menus.lua).
require("ui_menus")

-- The Collection (ui_collection.lua).
require("ui_collection")


-- The summary's buttons take the mouse: hovering focuses, a left click
-- presses (after the same SUMMARY_LOCK as the keys).
-- Hovering focuses, a left click presses: the summary, the main and pause
-- menus, the creature screen's corner buttons and the collection.
-- The tide before each wave and the descent (ui_tide.lua).
require("ui_tide")

function ui.mouseTarget(mx, my)
    if not app.game or ui.settingsOpen or ui.workshopOpen or ui.body.open then return nil end
    if ui.collection.open then
        local what, i = ui.collectionHit(mx, my)
        return what and ("coll" .. what), i
    end
    if app.game.mode == "title" and ui.menu == "main" then
        local i = ui.buttonAt(mx, my, "main", #ui.MAIN_MENU)
        return i and "main", i
    elseif app.game.mode == "title" then
        local i = ui.buttonAt(mx, my, "corner", #ui.CORNER)
        if i then return "corner", i end
        if ui.buttonAt(mx, my, "modify", 1) then return "modify", 1 end
        local scale, offX, offY, scaleY = ui.letterbox()
        local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
        for k, r in pairs(ui.rosterUpRects or {}) do
            if vx >= r[1] and vx <= r[1] + r[3] and vy >= r[2] and vy <= r[2] + r[4] then return "rosterup", k end
        end
        i = ui.rosterAt(mx, my)
        return i and "roster", i
    elseif app.game.mode == "paused" then
        local i = ui.buttonAt(mx, my, "pause", #ui.PAUSE_MENU)
        return i and "pause", i
    elseif app.game.mode == "tide" then
        local i = ui.buttonAt(mx, my, "tide", #(app.game.tideOffer or {}))
        return i and "tide", i
    elseif app.game.mode == "descent" then
        local i = ui.buttonAt(mx, my, "descent", #(app.game.descentOffer or {}))
        return i and "descent", i
    elseif app.game.mode == "draft" then
        local i, id = ui.draftHit(mx, my)
        return i and "draft", i, id
    elseif app.game.mode == "shop" then
        return nil                                    -- (the shop's own: ui.shopMouse*)
    end
    local i = ui.summaryHit(mx, my)
    return i and "summary", i
end

-- The wheel scrolls the Collection's grid.
function love.wheelmoved(dx, dy)
    if app.game and ui.collection.open and dy ~= 0 then
        ui.collection.scroll = (ui.collection.scroll or 0) - dy
    end
end

function love.mousemoved(mx, my)
    do
        local scale, offX, offY, scaleY = ui.letterbox()
        ui.mouseView, ui.mouseAt = { (mx - offX) / scale, (my - offY) / scaleY }, now()
    end
    if ui.creditsOpen then return end
    if ui.settingsOpen then ui.settingsMouseMoved(mx, my); return end
    if ui.workshopOpen then ui.workshopMouseMoved(mx, my); return end
    if ui.body.open then return end                   -- (YOUR BODY reads the pointer as it draws)
    local what, i, id = ui.mouseTarget(mx, my)
    if what == "draft" then
        ui.draftHover(i, id)
        return
    end
    if app.game and app.game.mode == "shop" then
        ui.shopMouseMoved(mx, my)
        return
    end
    if not what then
        if ui.cornerFocus and app.game and app.game.mode == "title" then ui.cornerFocus = nil end
        ui.modifyFocus = nil
        ui.rosterHover, ui.rosterUpHot = nil, nil
        return
    end
    local changed = false
    if what == "summary" and i ~= ui.summaryFocus then ui.summaryFocus, changed = i, true end
    if what == "main" and i ~= ui.menuFocus then ui.menuFocus, ui.menuArmed, changed = i, nil, true end
    if what == "pause" and i ~= ui.pauseFocus then ui.pauseFocus, ui.pauseArmed, changed = i, nil, true end
    if what == "corner" and i ~= ui.cornerFocus then ui.cornerFocus, changed = i, true end
    if what == "modify" and ui.modifyFocus ~= 1 then ui.modifyFocus, changed = 1, true end
    if what ~= "modify" then ui.modifyFocus = nil end
    -- The roster: the hovered card shows its UPGRADES button.
    local hover = (what == "roster" or what == "rosterup") and i or nil
    if hover ~= ui.rosterHover then ui.rosterHover = hover end
    local hot = (what == "rosterup") and i or nil
    if hot ~= ui.rosterUpHot then ui.rosterUpHot, changed = hot, changed or hot ~= nil end
    if what == "tide" and i ~= ui.tideFocus then ui.tideFocus, changed = i, true end
    if what == "collcell" and i ~= ui.collection.index then ui.collection.index, changed = i, true end
    if changed then Sound.play("hit", 1.6) end
end

function love.mousepressed(mx, my, button)
    if ui.splash then ui.skipSplash(); return end
    if ui.fusionActive() then ui.fusionSkip(); return end        -- (a fusion's fanfare takes the click)
    if ui.creditsOpen then ui.closeCredits(); return end
    if ui.settingsOpen then ui.settingsMousePressed(mx, my, button); return end
    if ui.workshopOpen then ui.workshopMousePressed(mx, my, button); return end
    -- YOUR BODY covers the screen: nothing under it takes a click (a click
    -- over the pause menu's hidden RESUME had set the run going behind it);
    -- a right-click closes it.
    if ui.body.open then
        if button == 2 then ui.closeBody() end
        return
    end
    if app.game and app.game.mode == "shop" then              -- pick up, put down; a right-click sells
        ui.shopMousePressed(mx, my, button)
        return
    end
    if button == 2 and app.game and ui.collection.open then ui.collectionKey("escape"); return end   -- (as YOUR BODY)
    if button ~= 1 then return end
    local what, i, id = ui.mouseTarget(mx, my)
    if what == "draft" then
        ui.draftClick(i, id)
    elseif what == "summary" then
        ui.summaryFocus = i
        ui.summaryKey("return")
    elseif what == "main" then
        ui.menuFocus = i
        ui.menuActivate(ui.MAIN_MENU[i].id)
    elseif what == "pause" then
        ui.pauseFocus = i
        ui.pauseActivate(i)
    elseif what == "corner" then
        ui.cornerActivate(i)
    elseif what == "modify" then
        ui.openWorkshop()
    elseif what == "rosterup" then
        ui.openWorkshop(Creatures.ORDER[i])
    elseif what == "roster" then
        -- A click chooses a creature; a click on the chosen one hunts (as Enter).
        local id = Creatures.ORDER[i]
        if id == app.game.creatureId then
            Game.keypressed(app.game, "return")
        elseif app.game:setCreature(id) then
            Sound.play("pickup")
        end
    elseif what == "tide" then
        ui.tideActivate(i)
    elseif what == "descent" then
        ui.descentActivate(i)
    elseif what == "colltab" then
        ui.collection.tab, ui.collection.index = i, 1
        Sound.play("hit", 1.6)
    elseif what == "collcell" then
        ui.collection.index = i
    elseif what == "collvariant" then
        ui.collection.variant = i
        Sound.play("hit", 1.6)
    end
end

-- Letting go of a card dragged in the shop puts it down.
function love.mousereleased(mx, my, button)
    if app.game and app.game.mode == "shop" then ui.shopMouseReleased(mx, my, button) end
end


-- The cards' faces, the pick screen, the inspect tooltips and the body (ui_cards.lua).
local CardsUI = require("ui_cards")
local drawFrame, drawDraft, DRAFT_SKIP = CardsUI.drawFrame, CardsUI.drawDraft, CardsUI.DRAFT_SKIP
local draftUI, syncDraftUI, updateDraftNav = CardsUI.draftUI, CardsUI.syncDraftUI, CardsUI.updateDraftNav
local draftKey = CardsUI.draftKey

local SH = app.SH

-- The shop and the body it grows (ui_shop.lua).
require("ui_shop")


-- The water, the camera and the world as drawn (fx_world.lua).
local World = require("fx_world")
local renderWorld, drawPlayfield = World.renderWorld, World.drawPlayfield


-- The developer cheats (ui_dev.lua).
require("ui_dev")

-- The workshop (ui_workshop.lua).
require("ui_workshop")

local function drawOverlay(state)
    local mode = state.mode
    if mode == "title" then
        if ui.menu == "main" then
            ui.drawMainMenu(state)
        else
            drawTitle(state)
            ui.drawCorners()
        end
    elseif mode == "playing" and ui.titleOutT0 then
        -- The first moments of a run from the title: the title slides away.
        local k = (now() - ui.titleOutT0) / ui.TITLE_OUT
        if k >= 1 then
            ui.titleOutT0 = nil
        else
            drawTitle(state, 1 - (1 - k) ^ 3)
            drawPlayer(state)                    -- the creature stays in front as the title goes
        end
    elseif mode == "paused" then
        ui.drawPauseMenu(state)
    elseif mode == "gameover" or mode == "victory" then
        drawSummary(state)
    elseif mode == "waveclear" then
        -- After a boss falls the panel waits, so its break-up plays uncovered.
        if now() - (fx.bossFellAt or -9) >= fx.BOSS_PANEL_DELAY then drawWaveClear(state) end
    elseif mode == "draft" then
        drawDraft(state)
    elseif mode == "tide" then
        ui.drawTide(state)
    elseif mode == "descent" then
        ui.drawDescent(state)
    elseif mode == "shop" then
        ui.drawShop(state)
    end
    ui.drawFusion(state)                             -- a fusion's fanfare, over the screen
    if ui.collection.open then ui.drawCollection() end
    if ui.settingsOpen then ui.drawSettings() end
    if ui.creditsOpen then ui.drawCredits() end
    if ui.workshopOpen then ui.drawWorkshop() end
end


-- LOVE callbacks -----------------------------------------------------------

function love.load()
    love.graphics.setBackgroundColor(VOID[1], VOID[2], VOID[3], 1)
    love.graphics.setDefaultFilter("nearest", "nearest")
    -- The window's and taskbar's icon, once drawn (art job 30); till then LOVE's.
    if love.filesystem.getInfo("assets/sprites/app_icon.png") then
        local ok, icon = pcall(love.image.newImageData, "assets/sprites/app_icon.png")
        if ok then pcall(love.window.setIcon, icon) end
    end

    app.background = Background.new(ART_W, ART_H, ART_SCALE)
    fx.buildMotes()
    Effects.clear()
    releaseAllKeys()
    Sound.init()

    local err
    app.sprites, err = Sprites.load()
    Effects.sprites = app.sprites
    -- The jellyfish boss's geometry from its art (jelly.lua useArt).
    pcall(function() require("jelly").useArt(love.filesystem.load("assets/sprites/manifest.lua")()) end)
    if not app.sprites then
        print("Sprites unavailable, drawing shapes instead: " .. tostring(err))
    end
    buildFonts()
    ui.loadSettings()
    ui.loadProfile()

    -- A controller already plugged in sets the prompts from the start.
    if love.joystick then
        for _, js in ipairs(love.joystick.getJoysticks()) do
            if js:isGamepad() then useGamepad(js) end
        end
    end

    app.game = Game.new()
    app.game:setTrees(ui.profile.tree, Workshop.prestiges(ui.profile))
    ui.syncUnlocks()
    prevMode = app.game.mode
    acc = 0
    ui.splash = { t0 = now() }                         -- (the studio's splash: ui.drawSplash)
    ui.checkSavedRun()                                 -- (CONTINUE on the title)
end

local function updateBank(dt)
    local b = 0
    local v = app.game and app.game.player and app.game.player.bank or 0
    if v < -0.2 then b = -1 elseif v > 0.2 then b = 1 end
    if b ~= app.bankDir then
        app.bankDir, app.bankTime = b, 0
    else
        app.bankTime = app.bankTime + dt
    end
end

-- The real time each screen takes (pacelog.lua observe): the one place the
-- screens are watched, once a frame; wall-clock, not the game's time.
function ui.paceScreen()
    ui.paceWatch = ui.paceWatch or {}
    require("pacelog").observe(ui.paceWatch, app.game, ui.body.open, love.timer.getTime())
    -- (the F1 cheats, and what they leave on: the run's row says so)
    if ui.dev or ui.devAllCreatures or ui.devReworks or (app.game and app.game.devGod) then require("pacelog").cheat(app.game) end
end

function love.update(dt)
    -- A store's overlay opening pauses play, as losing focus does (platform.lua).
    if require("platform").update(dt) then love.focus(false) end
    ui.paceScreen()
    if dt > MAX_FRAME_DT then dt = MAX_FRAME_DT end
    if app.game and app.game.mode ~= ui.lastMode then
        if ui.lastMode == "title" and app.game.mode == "playing" then ui.titleToRun() end
        ui.lastMode, ui.modeT0 = app.game.mode, now()
        -- Every summary opens on HUNT AGAIN (a MAIN MENU picked last time
        -- must not stay focused).
        if app.game.mode == "gameover" or app.game.mode == "victory" then ui.summaryFocus = 1 end
        if app.game.mode == "paused" then ui.openPause() end
        if app.game.mode == "tide" then ui.tideFocus = 1 end           -- Calm Waters, the safe default
        if app.game.mode == "descent" then ui.descentFocus = 1 end
        ui.tipsForScreen(app.game)
    end
    ui.updateTips(dt)
    ui.spin = ui.spin + (0.4 - ui.spin) * math.min(1, dt * 1.5)
    if app.game then
        -- The HUD score rolls up to the real one.
        local target = math.max(0, math.floor(app.game.score or 0))
        if app.settings.reducedMotion or target < fx.scoreShown then
            fx.scoreShown = target
        else
            fx.scoreShown = fx.scoreShown + math.max(1, (target - fx.scoreShown) * math.min(1, dt * 10))
            if fx.scoreShown > target then fx.scoreShown = target end
        end
    end

    local fxDt = (app.game and app.game.mode == "rescue") and dt * RESCUE_FX_SPEED or dt
    Effects.update(fxDt)
    if app.sprites then Effects.updateSprites(fxDt) end
    fx.updateChunks(fxDt)
    app.flash = math.max(0, app.flash - dt * 2.0)
    if app.background then app.background:update(dt, fxDt) end
    updateGhosts(fxDt)
    ui.updateTitleSwim(dt)
    ui.updateWin(dt)                                   -- the creature window's openness (every screen's)
    ui.updateMenus(dt)
    fx.updateSwim(dt)
    fx.updateMotes(dt)
    fx.updateDashBar(dt)
    Effects.update(dt, Effects.ui)
    fx.trauma = math.max(0, fx.trauma - dt * 1.5)
    fx.hitstopCool = math.max(0, fx.hitstopCool - dt)
    fx.barPop = math.max(0, fx.barPop - dt * 3)
    fx.lvPop = math.max(0, fx.lvPop - dt * 2.5)
    fx.levelGlow = math.max(0, fx.levelGlow - dt / 1.1)
    for i = #fx.levelTexts, 1, -1 do
        if now() - fx.levelTexts[i].t0 > fx.LEVEL_TEXT_TIME then table.remove(fx.levelTexts, i) end
    end
    for a, f in pairs(fx.hitFlash) do
        f = f - dt
        fx.hitFlash[a] = (f > 0) and f or nil
    end
    for i = #fx.morsels, 1, -1 do
        local mo = fx.morsels[i]
        mo.t = mo.t + dt
        if mo.t >= fx.MORSEL_TIME then
            table.remove(fx.morsels, i)
            fx.barPop = math.min(1, fx.barPop + 0.35)
        end
    end
    for i = 1, DRAFT_SKIP do
        local target = (draftUI.focus == i) and 1 or 0
        draftUI.lift[i] = draftUI.lift[i] + (target - draftUI.lift[i]) * math.min(1, dt * 14)
        draftUI.pulse[i] = math.max(0, draftUI.pulse[i] - dt * 3.5)
    end

    if not app.game then return end

    -- The camera glides toward the world's scale (a molt pulls it back).
    local targetScale = (app.game.mode == "title") and 1 or ((app.game.world and app.game.world.scale) or 1)
    fx.viewScale = fx.viewScale + (targetScale - fx.viewScale) * math.min(1, dt * 1.6)
    if app.settings.reducedMotion then fx.viewScale = targetScale end
    if math.abs(fx.viewScale - targetScale) < 0.0005 then fx.viewScale = targetScale end
    -- CHITIN AT YOUR CREATURE's flash and light count down in every mode
    -- (never frozen in the meat collection: tests/test_clear.lua).
    Clarity.stepPips(fx.pips, dt, app.game.shields or 0, (app.game.stats and app.game.stats.shieldMax) or 0)

    -- The water descends with the run (the title stays in the shallows).
    local depth = (app.game.mode == "title") and 1 or Waves.sector(app.game.wave)
    if app.background then app.background:glide(dt, depth) end

    -- A mode change (start, pause, wave clear, game over) invalidates any time
    -- carried over from the previous mode, so the new mode never inherits it.
    if app.game.mode ~= prevMode then
        acc = 0
        if app.game.mode == "playing" and (prevMode == "title" or prevMode == "gameover") then
            if not ui.resuming then ui.discardSavedRun() end          -- (a new run: no older run to continue)
            ui.resuming = nil
            Effects.clear()
            app.flash, app.dashFx, fx.ghosts, fx.chunks = 0, nil, {}, {}
            -- A new run starts at its own size, water and light, not gliding
            -- back from the last run's depth (the owner's report, 2026-12-03:
            -- HUNT AGAIN after a deep run drew the arena shrunk, the camera
            -- easing back over 2-3 s and the water's colour over about 6).
            fx.viewScale = (app.game.world and app.game.world.scale) or 1
            fx.pips = Clarity.newPips()                               -- (a new run's chitin: no crack carried over)
            if app.background then app.background:snap(Waves.sector(app.game.wave)) end
            fx.ambient = nil
            Sound.restartMusic()
        end
        prevMode = app.game.mode
    end
    -- The settings panel previews a combat song just chosen there.
    -- The run's depth darkens the music (0 on the title and its previews).
    local depth = (app.game and app.game.mode ~= "title" and app.game.wave and not (ui.settingsOpen and ui.musicPreview))
        and (Waves.sector(app.game.wave) - 1) or 0
    Sound.loop("crackle", fx.crackleLevel(app.game))
    Sound.loop("heartbeat", fx.heartLevel(app.game))
    Sound.update(dt, (ui.settingsOpen and ui.musicPreview) and "preview" or (app.game and app.game.mode), depth,
        app.game and app.game.boss and app.game.boss.kind)
    fx.updateLight()
    fx.updateTide(dt)
    app.comboPop = math.max(0, app.comboPop - dt * 3)
    ui.updateSplash()

    -- A trigger the pad's map gives YOUR BODY (pollGamepads).
    if pending.body then
        pending.body = false
        if (app.game.mode == "playing" or app.game.mode == "waveclear") and not ui.body.open then ui.openBody() end
    end
    if app.game.mode == "paused" then
        pending.dash, pending.bomb = false, false
        return
    end


    -- A freeze frame: the world holds still for a heartbeat after a big hit.
    if fx.hitstop > 0 then
        fx.hitstop = fx.hitstop - dt
        acc = 0
        updateBank(dt)
        return
    end

    acc = acc + dt * ((ui.dev and ui.devSpeed) or 1)     -- the dev speed cheat
        * (app.settings.gameSpeed or 1)                       -- (GAME SPEED, accessibility: settings.lua)
    -- Keyboard wins when both are in use; otherwise the gamepad steers.
    local padX, padY = pollGamepads()
    if app.game.mode == "draft" then
        -- The keyboard moves the draft focus by key presses; the stick and
        -- D-pad move it here.
        syncDraftUI()
        draftUI.age = draftUI.age + dt
        updateDraftNav(dt, padX, padY)
    end
    if app.game.mode == "shop" then
        ui.shopUpdate(dt, padX, padY)
        ui.inShop = true
    elseif ui.inShop then
        ui.inShop, app.toast = false, nil                  -- the shop's last line stays in the shop
        fx.inPlace = nil
    end
    local kx = axis(keys.leftArrow or keys.leftA, keys.rightArrow or keys.rightD)
    local ky = axis(keys.upArrow or keys.upW, keys.downArrow or keys.downS)
    if kx ~= 0 or ky ~= 0 then
        input.moveX, input.moveY = kx, ky
    else
        input.moveX, input.moveY = padX, padY
    end
    input.dash, input.bomb = pending.dash, pending.bomb
    local steps = 0
    while acc >= FIXED_DT and steps < MAX_STEPS do
        acc = acc - FIXED_DT
        steps = steps + 1

        ui.steerHandoff(input)
        -- Events raised between ticks (a choice on a screen: the tide, the
        -- shop's leaving) are handled now, before the tick clears the list;
        -- they were lost (the risky tide's toast never showed).
        local early = app.game.events
        if early then
            for i = 1, #early do handleEvent(early[i]) end
        end
        Game.update(app.game, FIXED_DT, input)
        -- Presses are consumed by the first tick that sees them.
        input.dash, input.bomb = false, false
        pending.dash, pending.bomb = false, false

        local events = app.game.events
        if events then
            for i = 1, #events do
                handleEvent(events[i])
            end
            for i = #events, 1, -1 do events[i] = nil end   -- (handled: never twice)
        end

        if app.game.mode ~= prevMode then
            acc = 0
            prevMode = app.game.mode
            break
        end
    end

    -- Nothing to press Dash or Bomb on outside of play.
    local m = app.game.mode
    if m ~= "playing" and m ~= "rescue" then
        pending.dash, pending.bomb = false, false
    end

    -- Small bubbles stream off the creature while it dashes.
    local pl = app.game.player
    if pl and (pl.dashTimer or 0) > 0 and m ~= "rescue" then
        fx.trailTimer = fx.trailTimer - dt
        if fx.trailTimer <= 0 then
            fx.trailTimer = 0.02
            Effects.spawn(pl.x + pl.w / 2, pl.y + pl.h / 2, 1, IVORY, 30, 2, -70)
        end
    else
        fx.trailTimer = 0
    end

    updateBank(dt)
end

function love.draw()
    fx.frameNo = (fx.frameNo or 0) + 1
    if app.background then app.background:render() end
    if app.game then renderWorld(app.game) end
    local scale, offX, offY, scaleY = ui.letterbox()
    ui.screenScale = math.max(scale, scaleY)
    SH.Text.scale = ui.screenScale

    love.graphics.setScissor(offX, offY, math.floor(VIEW_W * scale), math.floor(VIEW_H * scaleY))
    love.graphics.push()
    love.graphics.translate(offX, offY)
    love.graphics.scale(scale, scaleY)

    if app.game then
        local filtered = fx.screenBegin()
        drawPlayfield(app.game)
        ui.drawWinCreature(app.game)                          -- (swimming home from its window)
        if filtered then fx.screenEnd(app.game.mode ~= "title") end
        fx.drawLevelTexts(app.game)
        drawHUD(app.game)
        fx.drawBossBar(app.game)
        fx.drawChampionBar(app.game)
        fx.drawMorsels(app.game)
        -- The footer's prompts stay on top of menu backdrops (the title's
        -- panel covers that strip, so there it goes underneath).
        -- (On the main menu nothing covers the strip, so it goes on top.)
        -- (The credits close on any key and say so themselves: under them too.)
        local footerUnder = (app.game.mode == "title" and ui.menu ~= "main") or ui.creditsOpen
        -- (While the swarm feeds on a dead creature, the summary's keys are not live yet.)
        local feeding = app.game.mode == "gameover" and now() < ui.summaryT0()
        if footerUnder then drawFooter(app.game) end
        drawOverlay(app.game)
        if not footerUnder and not feeding then drawFooter(app.game) end
        ui.drawTip(app.game)
        Effects.draw(Effects.ui)
        ui.drawDev()
        if ui.body.open then ui.drawBody(app.game) end
        ui.drawInspect()
    end
    ui.insp.items, ui.insp.anchor = {}, nil           -- registered afresh each frame
    if not ui.body.open and not (app.game and (app.game.mode == "draft" or app.game.mode == "shop") and ui.insp.padOn) then ui.insp.padKey = nil end

    love.graphics.pop()
    love.graphics.setScissor()
    if ui.splash then ui.drawSplash() end
end

function love.keypressed(key, scancode, isrepeat)
    if isrepeat then return end
    app.lastDevice = "keyboard"
    if ui.splash then ui.skipSplash(); return end
    -- Rebinding a key takes the press as it is, before the bindings read it.
    if ui.settingsOpen and ui.settingsCapture then ui.captureKey(key, scancode); return end
    key = Controls.translate(key, scancode)            -- (the bindings: controls.lua; WASD by place)
    if not key then return end

    -- Fullscreen: F11 or Alt+Enter, from anywhere (settings panel included).
    if key == "f11" or ((key == "return" or key == "kpenter")
        and (love.keyboard.isDown("lalt") or love.keyboard.isDown("ralt"))) then
        app.settings.fullscreen = not app.settings.fullscreen
        ui.applyFullscreen()
        ui.saveSettings()
        return
    end
    -- Developer cheats: F1 toggles them, then F2-F8 (ui.devKey). Never in a
    -- store release (build.lua).
    if key == "f1" and not require("build").release then
        ui.dev = not ui.dev
        if not ui.dev then ui.devSpeed = 1 end
        ui.devNote = { text = ui.dev and "DEV CHEATS ON" or "DEV CHEATS OFF", t0 = now() }
        Sound.play("pickup")
        return
    end
    if ui.dev and app.game and ui.devKey(key) then return end
    if ui.fusionActive() then ui.fusionSkip(); return end        -- (a fusion's fanfare takes the press)
    if ui.creditsOpen then ui.closeCredits(); return end
    if ui.settingsOpen then
        ui.settingsKey(key)
        return
    end
    if ui.workshopOpen then
        ui.workshopKey(key)
        return
    end
    if ui.collection.open then
        ui.collectionKey(key)
        return
    end
    if key == "o" and app.game and (app.game.mode == "title" or app.game.mode == "paused") then
        ui.openSettings()
        return
    end
    if key == "tab" and app.game and (app.game.mode == "title" or app.game.mode == "gameover" or app.game.mode == "victory") then
        ui.openWorkshop()
        return
    end
    if ui.body.open then
        ui.bodyKey(key)
        return
    end
    if key == "i" and app.game and (app.game.mode == "playing" or app.game.mode == "waveclear" or app.game.mode == "paused") then
        ui.openBody()
        return
    end

    if app.game and (app.game.mode == "gameover" or app.game.mode == "victory") then
        if key == "return" or key == "kpenter" or key == "r" or key == "escape" or key == "backspace"
            or key == "left" or key == "right" or key == "up" or key == "down" or key == "a" or key == "d" then
            ui.summaryKey(key)
            return
        end
    end
    -- The menus. Esc never quits outright: it pauses a run, steps back from
    -- the creature screen, and on the main menu finds QUIT.
    if app.game and app.game.mode == "title" and ui.menu == "main" and ui.MENU_KEYS[key] then
        ui.menuKey(key)
        return
    end
    if key == "f" and app.game and app.game.mode == "title" and ui.cycleAspect() then return end   -- (the aspect)
    if app.game and app.game.mode == "paused" and ui.MENU_KEYS[key] then
        ui.pauseKey(key)
        return
    end
    -- The creature screen: up and down choose the Threat level (once open).
    if app.game and app.game.mode == "title" and (key == "up" or key == "down" or key == "w" or key == "s")
        and ui.stepThreat((key == "up" or key == "w") and 1 or -1) then
        return
    end
    -- A pick and the shop pause on Esc or P (the owner, 2026-12-04), but Esc
    -- first does its own job there: back to the Den from a pick it opened,
    -- or a carried card put back.
    if app.game and (app.game.mode == "draft" or app.game.mode == "shop") and (key == "escape" or key == "backspace" or key == "p") then
        local own = (key ~= "p") and ((app.game.mode == "draft" and app.game.draft and app.game.draft.fromShop)
            or (app.game.mode == "shop" and SH.ui.held))
        if own then
            if app.game.mode == "draft" then draftKey(key) else ui.shopKey(key) end
        else
            Game.keypressed(app.game, "p")
        end
        return
    end
    if key == "escape" or key == "backspace" then
        if app.game and app.game.mode == "title" then
            ui.menu = "main"
            Sound.play("pickup")
        elseif app.game and (app.game.mode == "playing" or app.game.mode == "waveclear") then
            Game.keypressed(app.game, "p")
        end
        return
    end
    if key == "m" then
        Sound.toggleMute()
        return
    end

    local slot = KEY_SLOT[key]
    if slot then keys[slot] = true end
    -- The dash and the Jaw: their keys as bound (settings.lua, controls.lua).
    if Controls.matches(key, Controls.keys.jaw) then pending.bomb = true end
    if Controls.matches(key, Controls.keys.dash) then pending.dash = true end

    if key == "kpenter" then key = "return" end
    if app.game and app.game.mode == "title" and (key == "left" or key == "right" or key == "a" or key == "d") then
        local step = (key == "left" or key == "a") and -1 or 1
        app.game:setCreature(Creatures.cycle(app.game.creatureId, step))
        Sound.play("pickup")
        return
    end
    if app.game and app.game.mode == "draft" then
        draftKey(key)
    elseif app.game and app.game.mode == "tide" then
        ui.tideKey(key)
    elseif app.game and app.game.mode == "descent" then
        ui.descentKey(key)
    elseif app.game and app.game.mode == "shop" then
        ui.shopKey(key)
    elseif app.game and Game.keypressed then
        Game.keypressed(app.game, key)
    end
end

function love.keyreleased(key, scancode)
    local slot = KEY_SLOT[Controls.translate(key, scancode) or ""]
    if slot then keys[slot] = false end
end

function love.gamepadpressed(joystick, button)
    useGamepad(joystick)
    if ui.splash then ui.skipSplash(); return end
    if ui.fusionActive() then ui.fusionSkip(); return end        -- (a fusion's fanfare takes the press)
    if not app.game then return end
    if ui.creditsOpen then ui.closeCredits(); return end
    if ui.settingsOpen then
        ui.settingsCapture = nil                        -- (rebinding is the keyboard's: a pad press cancels it)
        local k = ui.PAD_SETTINGS[button]
        if k then ui.settingsKey(k) end
        return
    end
    if ui.workshopOpen then
        local k = ui.PAD_SETTINGS[button]
        if k then ui.workshopKey(k) end
        return
    end
    if ui.body.open then
        local k = ({ dpup = "up", dpdown = "down", dpleft = "left", dpright = "right", b = "escape", y = "i",
            back = "escape", start = "escape" })[button]
        if k then ui.bodyKey(k) end
        return
    end
    if ui.collection.open then
        local k = ui.PAD_SETTINGS[button] or ((button == "rightshoulder") and "tab")
            or ((button == "leftshoulder") and "q") or ((button == "y") and "v")
        if k then ui.collectionKey(k) end
        return
    end
    -- The main and pause menus: D-pad to choose, A to take, B to step back.
    local menuPad = { dpleft = "left", dpright = "right", dpup = "up", dpdown = "down",
        a = "return", b = "escape" }
    if app.game.mode == "title" and ui.menu == "main" and (menuPad[button] or button == "start") then
        ui.menuKey(menuPad[button] or "return")
        return
    end
    if app.game.mode == "paused" and (menuPad[button] or button == "start") then
        ui.pauseKey(menuPad[button] or "escape")
        return
    end
    if app.game.mode == "tide" then
        if menuPad[button] then ui.tideKey(menuPad[button]) end
        return
    end
    if app.game.mode == "descent" then
        if menuPad[button] then ui.descentKey(menuPad[button]) end
        return
    end
    if app.game.mode == "title" and ui.menu ~= "main" and button == "x" and ui.cycleAspect() then return end   -- (the aspect)
    if app.game.mode == "title" and (button == "dpup" or button == "dpdown")
        and ui.stepThreat(button == "dpup" and 1 or -1) then
        return
    end
    if app.game.mode == "title" and button == "b" then
        ui.menu = "main"
        Sound.play("pickup")
        return
    end
    if app.game.mode == "gameover" or app.game.mode == "victory" then
        -- A (Cross) presses the focused button, B (Circle) is MAIN MENU.
        local k = (button == "dpleft" and "left") or (button == "dpright" and "right")
            or ((button == "start" or button == "a") and "return")
            or ((button == "back" or button == "b") and "escape")
        if k then
            ui.summaryKey(k)
            return
        end
    end
    if (app.game.mode == "draft" or app.game.mode == "shop") and button == "start" then
        Game.keypressed(app.game, "p")                    -- (a pick and the shop pause: the owner, 2026-12-04)
        return
    end
    if app.game.mode == "shop" then
        local k = ({ a = "return", b = "escape", x = "u", y = "i" })[button]
        if k then ui.shopKey(k) end
        return
    end
    local key, dash, bomb = Controls.button(button, app.game.mode)
    if key == "i" then                               -- inspect: a tooltip on the pick, YOUR BODY in play
        if app.game.mode == "draft" then draftKey("i") else ui.openBody() end
        return
    end
    if key == "o" then
        ui.openSettings()
        return
    end
    if key == "tab" then
        ui.openWorkshop()
        return
    end
    if dash then pending.dash = true end
    if bomb then pending.bomb = true end
    if key and app.game.mode == "title" and (key == "left" or key == "right") then
        app.game:setCreature(Creatures.cycle(app.game.creatureId, (key == "left") and -1 or 1))
        Sound.play("pickup")
    elseif key and app.game.mode == "draft" then
        draftKey(key)
    elseif key then
        Game.keypressed(app.game, key)
    end
end

-- Closing the window or QUIT GAME mid-run keeps what the run discovered,
-- as leaving to the main menu does (2026-12-05, overnight: they lost it).
function love.quit()
    pcall(ui.keepDiscoveries)
    require("platform").shutdown()
    return false
end

function love.joystickadded(joystick)
    if joystick:isGamepad() then useGamepad(joystick) end
end

function love.joystickremoved(joystick)
    triggerHeld[joystick:getID()] = nil
    -- The pad being played with came loose: pause, as on losing focus
    -- (2026-12-05, overnight: a 1.0 release basic; the creature swam on).
    if joystick == app.lastPad and app.lastDevice == "gamepad" then
        releaseAllKeys()
        if app.game and (app.game.mode == "playing" or app.game.mode == "waveclear" or app.game.mode == "rescue") then
            app.game:keypressed("p")
        end
    end
end

function love.focus(focused)
    if not focused then
        releaseAllKeys()
        acc = 0
        if app.game and (app.game.mode == "playing" or app.game.mode == "waveclear" or app.game.mode == "rescue") then
            app.game:keypressed("p")
        end
    end
end
