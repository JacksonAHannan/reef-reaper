-- Reef Reaper -- the simulation's events as seen and heard: the hit-stop,
-- the shake, and handleEvent, which turns each event game.lua raises into
-- its sounds, particles, rings, texts and screens. Split from main.lua
-- (2026-12-05); its functions fill app.fx and app.ui.

local Waves = require("waves")
local Boss = require("boss")
local Champions = require("champions")
local Families = require("families")
local Lang = require("lang")
local app = require("app")
local Sound = require("sound")
local Effects = require("effects")
local Pool = require("pool")
local Descent = require("descent")
local Util = require("util")
local DmgFeed = require("dmgfeed")
local VIEW_W, VIEW_H, VOID, IVORY, MINT = app.VIEW_W, app.VIEW_H, app.VOID, app.IVORY, app.MINT
local CORAL, AMBER, VIOLET, now, ROMAN, fx = app.CORAL, app.AMBER, app.VIOLET, app.now, app.ROMAN, app.fx
local ui, rumble = app.ui, app.rumble
local hex = Util.hex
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

-- A hit's step against your normal damage (dmgfeed.lua): its sound's pitch
-- drops for a big one (W78; the volume as before).
local function hitPitch(e)
    local g = app.game
    local normal = g and g.stats and g.stats.damage or 1
    return DmgFeed.PITCH[DmgFeed.step(e.dealt or 0, normal)]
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
            app.toast = { text = ui.TIDES.name(e.tide), color = ui.LUMEN[def.lamp][2], t0 = now(), life = 3.4,
                danger = Lang.t("tide.line.danger", { danger = ui.TIDES.dangerShort(e.tide) }),
                reward = Lang.t("tide.line.reward", { reward = select(2, ui.tideReward(e.tide)) }) }
            Sound.play("bombready")
        else
            Sound.play("pickup")
        end
    elseif kind == "currentwarn" then
        app.toast = { text = Lang.t((e.dir > 0) and "toast.current.right" or "toast.current.left"), color = AMBER, t0 = now() }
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
        app.toast = { text = Lang.t("toast.swap", { card = Lang.upper(Pool.name(e.to)), tier = ROMAN[e.tier], old = Lang.upper(Pool.name(e.from)) }),
            color = AMBER, t0 = now() }
    elseif kind == "rank" then
        ui.tip("families")
        -- A family rank reached (the item overhaul: families.lua).
        app.toast = { text = Lang.t("toast.rank", { family = Lang.upper(Families.name(e.family)), step = e.rank,
            rank = Lang.upper(Families.rankName(Families.RANKS[e.family][e.rank])) }),
            color = AMBER, t0 = now() }
        Sound.play("bombready")
        Sound.play("wave", 1.2)
        Effects.spawn(x, y, 30, AMBER, 240, 3)
    elseif kind == "trophy" then                     -- a boss's trophy taken, or one firing (trophyfx.lua)
        if e.taken then
            app.toast = { text = Lang.t("toast.trophy", { card = Pool.def(e.id) and Lang.upper(Pool.name(e.id)) or "?" }), color = AMBER, t0 = now() }
            Sound.play("bombready", 0.8)
        elseif e.cue == "barb" then
            Effects.spawn(x, y, 8, hex("#9BFF3C"), 110, 2)
        elseif e.cue == "flare" then
            Effects.addRing(x, y, 90, 0.3)
            Effects.spawn(x, y, 24, AMBER, 220, 3)
            Sound.play("bombready", 1.3)
        elseif e.cue == "gullet" then
            Effects.addRing(x, y, 60, 0.25)
            Sound.play("shieldup", 1.2)
        elseif e.cue == "hinge" then
            Effects.spawn(x, y, 6, IVORY, 80, 2)
        elseif e.cue == "arms" then
            Effects.addRing(x, y, e.radius or 160, 0.2)
        elseif e.cue == "jet" then
            Effects.spawn(x, y, 14, IVORY, 200, 2)
        elseif e.cue == "polyp" then
            fx.hpFlash = 1
        end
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
        if e.volley then
            -- A formation's volley on the beat (beat.lua): every 1.6-2.4 s, so
            -- the sniper's charge at half its level and a little lower.
            ui.tip("volley")
            Sound.play("snipercharge", 0.9, 0, 0.5)
        else
            Sound.play("snipercharge")
        end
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
        app.toast = { text = Lang.t("toast.pearls", { n = e.pearls or 0 }), color = AMBER, t0 = now() }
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
        if e.twin then Effects.addSprite("cardfx_marks", "twin_burst", x, y, false, 0, { glow = 0.9 }) end   -- (the Shadow Twin bursting: art job 7)
        Effects.spawn(x, y, 18, VOID, 120, 4, -30)
        Sound.play("ink_whoosh", 1, fx.panX(x))
    elseif kind == "shieldup" then
        if e.heal then fx.hpFlash = 1 end                      -- (a heal: the HUD's health bar lights)
        Sound.play("shieldup")
        Effects.addSprite("scrap_sparkle", "sparkle", x, y)
        Effects.spawn(x, y, 14, MINT, 160, 3)
    elseif kind == "bossenter" then
        ui.tip("boss")
        app.toast = { text = e.bossKind and Lang.upper(Boss.name(e.bossKind)) or Lang.t("toast.boss"), color = CORAL, t0 = now() }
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
        Sound.play("hit", 0.8 * hitPitch(e))
    elseif kind == "bossblock" then
        if e.parry then                                  -- a parry: a dash bite on a limb mid-strike
            Effects.addRing(x, y, 120, 0.35)
            Effects.spawn(x, y, 22, IVORY, 320, 3)
            Effects.spawn(x, y, 10, fx.EMBER, 220, 2)
            app.toast = { text = Lang.t("toast.parried"), color = AMBER, t0 = now() }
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
        app.toast = { text = Lang.t("toast.close_dodge"), color = MINT, t0 = now() }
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
    elseif kind == "armorregrow" then                  -- its armor back whole, at its next big move or phase (bosskit.lua Kit.rearm)
        Effects.addRing(x, y, 140, 0.35)
        Effects.spawn(x, y, 12, AMBER, 200, 2)
        Sound.play("parry", 0.6)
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
        app.toast = { text = Lang.t("toast.swallowed"), color = CORAL, t0 = now() }
        shake(0.5)
        rumble(0.7, 0.9, 0.4)
    elseif kind == "swallowburst" then                 -- it bit its way out
        Effects.gore(x, y, 3, Effects.world)
        Effects.addRing(x, y, 200, 0.45)
        app.toast = { text = Lang.t("toast.burst_out"), color = MINT, t0 = now() }
        Sound.play("parry"); Sound.duck(0.6, 0.08)
        app.flash = math.max(app.flash, 0.16)
        freeze(0.1)
        shake(0.5)
    elseif kind == "channelbreak" then                 -- three: the channel broken, the boss stunned and open
        Effects.addRing(x, y, 160, 0.4)
        Effects.spawn(x, y, 28, MINT, 340, 3)
        app.toast = { text = Lang.t("toast.broken"), color = MINT, t0 = now() }
        Sound.play("parry"); Sound.duck(0.6, 0.08)
        app.flash = math.max(app.flash, 0.14)
        freeze(0.1)
        shake(0.4)
    elseif kind == "bossenrage" then                   -- the channel completed: it enrages
        app.toast = { text = Lang.t("toast.enraged"), color = CORAL, t0 = now() }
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
        -- Its wall (tell_column, art job 45), at the column's x till it
        -- starts across (fx_enemies.lua drawTelegraphs); from the right
        -- wall, flipped.
        if e.column then
            fx.columnWarns = fx.columnWarns or {}
            fx.columnWarns[#fx.columnWarns + 1] = { x = x, t0 = now(), flip = e.zone == "right" }
        end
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
        app.toast = { text = Lang.t("toast.boss_falls", { boss = e.bossKind and Lang.upper(Boss.name(e.bossKind)) or Lang.t("toast.boss") }),
            color = AMBER, t0 = now() }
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
    elseif kind == "beat" then                       -- Pounding Heart: the beat (its mark, art job 7)
        -- Twice the art's size: at 1 the tight rings lie inside the creature's
        -- body, which the creature marker redraws over every effect.
        Effects.addSprite("cardfx_marks", "beat", x, y, false, 0, { glow = 0.9, k = 2 })
        Sound.play("bombready", 0.8)
    elseif kind == "refund" then
        Effects.spawn(x, y, 8, MINT, 120, 2)
        Sound.play("bombready", 1.5)
    elseif kind == "graze" then                         -- a shot swum close past (game.lua Game.grazed, W56)
        -- Paid: a few mint flecks at the creature's edge where it went by,
        -- and the close dodge's glint, higher and at a quarter of its level.
        -- (Unpaid, past the wave's cap, nothing: it is only counted.)
        if e.paid then
            Effects.spawn(x, y, 3, MINT, 70, 2)
            Sound.play("closedodge", 1.35, fx.panX(x), 0.25)
            ui.tip("graze")
        end
    elseif kind == "lurecast" then
        Sound.play("dash", 1.45)                          -- the Anglerfish flicks a lure out
    elseif kind == "lurebite" then
        Effects.gore(x, y, 0.6)
        if e.enemy then fx.hitFlash[e.enemy] = 0.07 end
        Sound.play("hit", 1.25)
    elseif kind == "escabite" then                    -- Biting Esca: the nearest burns again
        Effects.spawn(x, y, 6, AMBER, 110, 2, -20)
        if e.enemy then fx.hitFlash[e.enemy] = 0.07 end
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
        app.toast = { text = Lang.t("toast.carrier"), color = AMBER, t0 = now() }
        Sound.play("convoy_horn", nil, fx.panX(x))
    elseif kind == "convoyescape" then
        app.toast = { text = Lang.t("toast.carrier_gone"), color = CORAL, t0 = now() }
        Sound.play("warp", 0.6, fx.panX(x))
    elseif kind == "convoyloot" then
        app.toast = { text = Lang.t("toast.carrier_loot"), color = MINT, t0 = now() }
        Sound.play("levelup", 0.8)
        Effects.gore(x, y, 2)
    elseif kind == "latch" then                         -- (a Latcher clinging: attackers.lua)
        Sound.play("latch_on", nil, fx.panX(x))
        ui.tip("latch")
    elseif kind == "unlatch" then
        Sound.play("latch_off", nil, fx.panX(x))
        Effects.spawn(x, y, 4, IVORY, 140, 2)
    elseif kind == "descent" then                       -- (an event taken between depths: descent.lua)
        app.toast = { text = Descent.name(e.id), color = AMBER, t0 = now() }
        Sound.play("pickup")
    elseif kind == "biome" then                         -- (a new depth's first wave: waves.lua Waves.BIOMES)
        fx.themeBanner = { name = Waves.biomeName(e.id), blurb = Waves.biomeBlurb(e.id), t0 = now() }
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
        fx.themeBanner = { name = Champions.name(e.id), blurb = Champions.blurb(e.id), t0 = now() }
        Sound.play("wave", 0.8)
        shake(0.35)
        ui.tip("champion")
    elseif kind == "championdown" then
        app.toast = { text = Lang.t("toast.champion_eaten"), color = MINT, t0 = now() }
        Sound.play("bossdeath", 0.7)
        Effects.gore(x, y, 2.5)
        shake(0.5)
    elseif kind == "championtell" then
        -- (A chained lunge's first tell and the peal's lower: a different
        -- word, the same sound. Pitch, not loudness.)
        local tell = { lunge = "tell_hook", lunge2 = "tell_hook", flare = "snipercharge", peal = "tell_pulse" }
        local pitch = { lunge2 = 0.75, peal = 0.65 }
        Sound.play(tell[e.move] or "tell_pulse", pitch[e.move] or 0.9, fx.panX(x))
    elseif kind == "championtoll" then
        Sound.play("bomb", e.peal and 0.5 or 0.55, fx.panX(x))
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
        Sound.play("hit", hitPitch(e))
        Effects.addSprite("hit_spark", "spark", x, y)
        if e.enemy then fx.hitFlash[e.enemy] = 0.07 end
        Effects.spawn(x, y, 3, GORE.blood, 90, 2, 80)
    elseif kind == "shieldbreak" then
        if (e.hurt or 0) > 0 then fx.hpFlash = 1 end           -- (health lost: the HUD's health bar flashes)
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
        app.toast = { text = Lang.t((e.form == 3) and "toast.molt.leviathan" or "toast.molt.adult"), color = AMBER, t0 = now() }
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
        fx.themeBanner = { name = Waves.themeName(e.id), blurb = Waves.themeBlurb(e.id), t0 = now() }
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

return {
    handleEvent = handleEvent,
}
