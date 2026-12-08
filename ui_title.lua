-- Reef Reaper -- the title: the school of unlocked creatures swimming it, the
-- unlocks, aspects and the Threat pick, the creature screen's panel and
-- roster, the difficulty badges, the title reef and logo, and the studio's
-- splash. Split from main.lua (2026-12-05); its functions fill app.ui.

local Say = require("say")
local app = require("app")
local Milestones = require("milestones")
local Creatures = require("creatures")
local Workshop = require("workshop")
local Families = require("families")
local Save = require("save")
local Sound = require("sound")
local Threat = require("threat")
local Sprites = require("sprites")
local Util = require("util")
local Kit = require("ui_kit")
local Lang = require("lang")
local Player = require("fx_player")
local School = require("titleschool")
local VIEW_W, VIEW_H, BG, VOID, IVORY, MINT = app.VIEW_W, app.VIEW_H, app.BG, app.VOID, app.IVORY, app.MINT
local CORAL, AMBER, RULE, VIOLET, tint, now = app.CORAL, app.AMBER, app.RULE, app.VIOLET, app.tint, app.now
local fx, ui, fonts, prompts = app.fx, app.ui, app.fonts, app.prompts
local hex = Util.hex
local drawDim, drawPanel = Kit.drawDim, Kit.drawPanel
local drawPlayer = Player.drawPlayer

ui.LOCKED_TINT = { 0.22, 0.25, 0.4 }             -- a locked creature: a dim slate silhouette

-- The title's school (titleschool.lua; the owner, 2026-12-08): every creature
-- the profile has unlocked swims the main menu's open water, swims into its
-- roster well when the creature screen opens, and out again on the way back.
-- The chosen one is the game's real player (Game:placePlayer), whose swim rig
-- follows as in play, so when a run starts the same creature, bent the same
-- way, is yours; the rest are drawn on rigs of their own. Nothing waits on a
-- swim: the keys, pad and mouse work all through it.
-- ui.titleWater (set by ui.drawMainMenu) and ui.rosterRects (ui.drawRoster)
-- say where they may be.
ui.titleRigs = {}                                -- [creature] = its swim rig

-- A creature's own rig (fx.rigFor keeps one, the player's: fx.rig).
function ui.titleRig(id, art, x, y)
    local rig = ui.titleRigs[id]
    if rig and rig.art == art then return rig end
    local players = fx.rig
    fx.rig = nil
    rig = fx.rigFor(art, x, y)
    fx.rig = players
    ui.titleRigs[id] = rig
    return rig
end

-- How far a creature's art reaches from its middle, whichever way it faces.
function ui.swimReach(art)
    local e = app.sprites and app.sprites.entities[art]
    return e and math.max(e.ay, e.h - e.ay) * Sprites.SCALE or 60
end

function ui.updateTitleSwim(dt)
    local g = app.game
    if not (g and g.mode == "title" and g.player and g.player.w) then
        ui.school = nil
        return
    end
    if dt <= 0 then return end
    local sc = ui.school or School.new(love.math.random)
    ui.school = sc
    School.sync(sc, Creatures.ORDER, g.unlocked)
    local list = sc.list
    for i = 1, #list do
        local m = list[i]
        if not m.art then
            m.art = app.playerArt({ creatureId = m.id })
            m.r = ui.swimReach(m.art)
        end
    end
    local still = app.settings.reducedMotion
    School.update(sc, dt, (ui.menu == "main") and "main" or "select", ui.titleWater, ui.rosterRects, g.creatureId, still)
    for i = 1, #list do
        local m = list[i]
        if m.id ~= g.creatureId and m.at ~= "home" and m.at ~= "new" and app.sprites then
            local rig = ui.titleRig(m.id, m.art, m.x, m.y)
            if rig then
                if m.at == "settle" then rig.idle = 1 end     -- (upright at once)
                fx.stepRig(rig, nil, m.x, m.y, dt)
                rig.gain = rig.gain * (1 - m.flat)           -- (its wave dies as it comes to rest)
            end
        end
    end
    local me = sc.by[g.creatureId]
    if not me then                                            -- (locked: a silhouette in its well, nowhere else)
        ui.swim = nil
        return
    end
    if me.at == "new" then return end
    local s = ui.swim
    if not s then
        s = { x = me.x, y = me.y, vx = 0, vy = 0, retarget = 0 }
        ui.swim = s
    end
    if app.sprites then fx.rig = ui.titleRig(me.id, me.art, me.x, me.y) or fx.rig end
    local home = me.at == "home"
    if not home or still or s.id ~= me.id or not s.home then
        -- Swimming with the school, or just come to (or chosen in) its well.
        s.x, s.y, s.vx, s.vy, s.retarget = me.x, me.y, 0, 0, 0
        s.id, s.home, s.dart = me.id, home, nil
    else
        -- In its well: a small wander, eased toward random points.
        local rnd, hw, hh = love.math.random, 8, 5
        s.retarget = s.retarget - dt
        if s.retarget <= 0 then
            s.tx = me.x + (rnd() * 2 - 1) * hw
            s.ty = me.y + (rnd() * 2 - 1) * hh
            s.retarget = 1.1 + rnd() * 1.9
            s.dart = (rnd() < 0.22) and 0.22 or nil      -- now and then a dash-quick dart
        end
        if s.dart then
            s.dart = s.dart - dt
            if s.dart <= 0 then s.dart = nil end
        end
        local dx, dy = s.tx - s.x, s.ty - s.y
        local d = math.sqrt(dx * dx + dy * dy)
        if d > 1 then
            s.vx, s.vy = s.vx + dx / d * 420 * dt, s.vy + dy / d * 420 * dt
        end
        -- Glide in to the point: the closer, the slower (a dart overrides).
        local cap = s.dart and 380 or math.min(115, d * 2.2 + 25)
        local sp = math.sqrt(s.vx * s.vx + s.vy * s.vy)
        if sp > cap then s.vx, s.vy = s.vx / sp * cap, s.vy / sp * cap end
        s.x = math.max(me.x - hw, math.min(me.x + hw, s.x + s.vx * dt))
        s.y = math.max(me.y - hh, math.min(me.y + hh, s.y + s.vy * dt))
    end
    g:placePlayer(s.x, s.y)
end

-- One of the school, at the size and light it has now (m.well: 0 in the open
-- water, 1 as a well draws a creature that is not chosen).
function ui.drawSwimmer(state, m)
    local k = 1 - (1 - School.WELL_SCALE) * m.well
    love.graphics.push()
    love.graphics.translate(m.x, m.y)
    love.graphics.scale(k, k)
    love.graphics.translate(-m.x, -m.y)
    local rig = ui.titleRigs[m.id]
    if m.id == state.creatureId then
        drawPlayer(state)
    elseif rig and app.sprites then
        local anim = app.sprites.entities[rig.art].anims.idle
        local frame = (m.flat > 0.5) and 1 or app.sprites:frameAt(rig.art, "idle", now())
        fx.fillRigMesh(rig, rig.mesh, "idle", frame, false)
        love.graphics.setColor(1, 1, 1, 1 - 0.3 * m.well)
        love.graphics.draw(rig.mesh)
        local light = 1 - m.well                       -- (a well's creature carries no glow)
        if anim.glow and rig.glowMesh and light > 0.01 then
            love.graphics.setBlendMode("add")
            if rig.haloMesh then
                fx.fillRigMesh(rig, rig.haloMesh, anim.glow, frame, false)
                love.graphics.setColor(1, 1, 1, 0.5 * light)
                love.graphics.draw(rig.haloMesh)
            end
            fx.fillRigMesh(rig, rig.glowMesh, anim.glow, frame, false)
            love.graphics.setColor(1, 1, 1, 0.95 * light)
            love.graphics.draw(rig.glowMesh)
            love.graphics.setBlendMode("alpha")
        end
    end
    love.graphics.pop()
end

-- The school, the chosen one on top; swimming: only those not in their wells.
function ui.drawSchool(state, swimming)
    local sc = ui.school
    if not sc then return end
    local mine
    for i = 1, #sc.list do
        local m = sc.list[i]
        if m.at ~= "new" and not (swimming and m.at == "home") then
            if m.id == state.creatureId then mine = m else ui.drawSwimmer(state, m) end
        end
    end
    if mine then ui.drawSwimmer(state, mine) end
end

-- A run began from the title. The title slides away around the creature
-- (ui.TITLE_OUT seconds) while it swims from where it was down to its home
-- band (the spawn point the game just chose), out of the incoming school's
-- path; then the controls are yours. With reduced motion the title simply
-- goes and the run starts at the spawn point.
ui.TITLE_OUT = 0.65

function ui.titleToRun()
    local s = ui.swim
    -- Still swimming (a run started mid-swim, or CONTINUE from the main menu):
    -- from where that creature is, on its own rig.
    local me = ui.school and ui.school.by[app.game.creatureId]
    if me and me.at ~= "new" and me.at ~= "home" then
        s = me
        fx.rig = ui.titleRigs[me.id] or fx.rig
    end
    ui.swim, ui.school = nil, nil
    if app.settings.reducedMotion or not s then return end
    local p = app.game.player
    local hx, hy = p.x + p.w / 2, p.y + p.h / 2
    app.game:placePlayer(s.x, s.y)
    ui.handoff = { x0 = s.x, y0 = s.y, x1 = hx, y1 = hy, t0 = now() }
    ui.titleOutT0 = now()
end

-- During the handoff: steer the creature home and hold the controls back.
function ui.steerHandoff(input)
    local h = ui.handoff
    if not h then return end
    local k = (now() - h.t0) / ui.TITLE_OUT
    if k >= 1 or app.game.mode ~= "playing" then
        ui.handoff = nil
        return
    end
    local e = k * k * (3 - 2 * k)
    app.game:placePlayer(h.x0 + (h.x1 - h.x0) * e, h.y0 + (h.y1 - h.y0) * e)
    input.moveX, input.moveY, input.dash, input.bomb = 0, 0, false, false
end

-- The systems the profile has yet to open (milestones.lua Milestones.closed),
-- or nil for none: none under the dev cheat.
function ui.closedSystems()
    if ui.devAllCreatures then return nil end
    return Milestones.closed(ui.profile)
end

-- Hand the game the creatures the profile has unlocked (all of them while
-- the dev cheat says so), and the profile's Workshop for the next run (a run
-- continued from a save brings its own, which HUNT AGAIN must not keep).
function ui.syncUnlocks()
    if app.game and ui.profile then app.game:setTrees(ui.profile.tree, Workshop.prestiges(ui.profile)) end
    if app.game then app.game:setAimAssist(app.settings.aimAssist ~= false) end
    if app.game then app.game:setUnlocked((not ui.devAllCreatures) and Creatures.unlocked(ui.profile) or nil) end
    if app.game then app.game:setLockedItems((not ui.devAllCreatures) and Milestones.locked(ui.profile) or nil) end
    if app.game then app.game:setPerks(Milestones.perks(ui.profile, ui.devAllCreatures)) end
    if app.game then app.game:setGates(ui.closedSystems()) end        -- (the next run's: a new profile's steps)
    if app.game then app.game:setAspects(ui.aspects()) end
    if app.game then app.game:setThreat(ui.threatLevel()) end
end

-- Aspects (the owner's pick, 2026-12-02): a creature's first prestige opens
-- its aspect, a family kept in its water every run (families.lua), chosen on
-- the creature screen (F, or the pad's Square/X): none, then each family not
-- native to it.
function ui.aspectOpen(creature)
    return ui.profile and Workshop.prestigeOf(ui.profile, creature) >= 1 or false
end
function ui.aspects()
    local out = {}
    for _, id in ipairs(Creatures.ORDER) do
        local fam = ui.profile and ui.profile.aspect and ui.profile.aspect[id]
        if fam and ui.aspectOpen(id) then out[id] = fam end
    end
    return out
end
function ui.cycleAspect()
    local id = app.game and app.game.creatureId
    if not (id and ui.aspectOpen(id)) then return false end
    local choices = Families.aspectChoices(id)
    ui.profile.aspect = ui.profile.aspect or {}
    local cur, at = ui.profile.aspect[id], 0
    for i, f in ipairs(choices) do if f == cur then at = i end end
    ui.profile.aspect[id] = choices[at + 1]                      -- (past the last: none)
    pcall(Save.write, love.filesystem, ui.profile)
    ui.syncUnlocks()
    Sound.play("hit", 1.4)
    return true
end

-- Threat (threat.lua): the level the next run is played at, chosen on the
-- creature screen with up/down among the levels the chosen creature has opened
-- (save.lua Save.openLevel; all of them with the F10 cheat). Each creature's
-- choice is kept for the session, starts at its deepest, and moves to a level
-- a win has just opened for it (ui.followOpened).
function ui.threatOpen()
    if ui.devAllCreatures then return Threat.MAX end
    return Save.openLevel(ui.profile, app.game and app.game.creatureId)
end

function ui.threatLevel()
    local open = ui.threatOpen()
    local id = app.game and app.game.creatureId or ""
    ui.threatChoices = ui.threatChoices or {}
    ui.threatChoices[id] = ui.threatChoices[id] or open
    return math.max(0, math.min(ui.threatChoices[id], open))
end

function ui.stepThreat(dir)
    local open = ui.threatOpen()
    if open <= 0 then return false end
    local before = ui.threatLevel()
    local level = math.max(0, math.min(open, before + dir))
    ui.threatChoices[app.game and app.game.creatureId or ""] = level
    if app.game then app.game:setThreat(level) end
    if level ~= before then Sound.play("hit", 1.5 - 0.15 * level) end   -- deeper, lower
    return true
end

-- A win that opened a deeper level for its creature (save.lua Save.record's
-- beat) moves that creature's choice there (the owner, 2026-12-07: "Newly
-- opened depth"), so the next run, HUNT AGAIN's too, is played at it. A win
-- that opened nothing leaves the choice where it was.
function ui.followOpened(beat)
    if not (beat and beat.threat) then return end
    ui.threatChoices = ui.threatChoices or {}
    ui.threatChoices[beat.creature] = beat.threat
end

-- Choose the creature for the next run: its depth comes with it, so a level
-- another creature had chosen never goes to a creature that has not opened it.
function ui.chooseCreature(id)
    if not (app.game and app.game:setCreature(id)) then return false end
    app.game:setThreat(ui.threatLevel())
    return true
end

-- The depth picker on the creature screen (the owner, 2026-11-30: five
-- zones, "a bar going down indicating what the difficulty is set to and
-- detailed pixel art for each layer"). The water column, surface to trench,
-- one band a zone (the depth_zones art; plain bands of the zone's water until
-- it is drawn), each band two levels, its I above and its II below (the
-- owner, 2026-12-04: ten levels); the chosen half bracketed and the levels
-- not yet opened dimmed.
-- Beside it: the zone's name, its Pearls bonus, and the rules it adds to the
-- zones above (deeper holds everything above it). The pixel font draws a
-- little taller than it reports, so each line keeps GAP clear of the next.
ui.THREAT_GAP = 6
ui.DEPTH_BAND = { w = 108, h = 39 }           -- a band: 36 x 13 art px at 3x
ui.DEPTH_ANIM = { [0] = "sunlight", "twilight", "midnight", "abyssal", "hadal" }
ui.DEPTH_WATER = { [0] = hex("#5CC2EB"), hex("#2159A0"), hex("#0F1F4D"), hex("#0D0A24"), hex("#07050F") }
-- What a level not yet opened says in its place on the column: "band" for the
-- first locked level of a zone whose I is locked too (LOCKED, centred on the
-- whole band, 39 px: room for the word); "half" for a II whose I is open
-- (only its numeral, dimmed: the half band is 19 px, and the word, drawn taller
-- than the font reports, ran under the amber bracket round the I above it,
-- W32); nil for the level below a "band" one, which the same word covers.
function ui.depthLockKind(lv, open)
    if lv <= open then return nil end
    if lv % 2 == 0 then return "band" end
    if lv - 1 <= open then return "half" end
    return nil
end

function ui.threatPickLayout(w)
    local open, level = ui.threatOpen(), ui.threatLevel()
    local smallH = Say.height(fonts.small)
    local G = ui.THREAT_GAP
    local tw = w - ui.DEPTH_BAND.w - 20
    -- The text column, as lines: { text, font, color, alpha }.
    local lines = {}
    local function add(text, font, color, alpha) lines[#lines + 1] = { text, font, color, alpha } end
    add(Threat.name(level):upper(), fonts.mid, level > 0 and CORAL or IVORY, 1)
    add(level > 0 and Lang.t("depth.pearls", { pct = math.floor((Threat.coreMul(level) - 1) * 100 + 0.5) })
        or Lang.t("depth.base_game"), fonts.small, AMBER, level > 0 and 1 or 0.75)
    -- What it adds to the zones above, a few words a rule (threat.lua short).
    local rules = Threat.added(level)
    if #rules > 0 then
        add(Lang.t(level > 1 and "depth.adds_all" or "depth.adds"), fonts.small, IVORY, 0.45)
        for _, r in ipairs(rules) do add(Lang.t("depth.rule", { rule = Threat.ruleShort(r) }), fonts.small, IVORY, 0.9) end
    end
    -- How the next level opens: at Sunlight I in full; deeper, where the rules
    -- fill the column, in two lines (the panel must not grow off the screen).
    if level == open and open < Threat.MAX then
        add(Lang.t(open == 0 and "depth.win_open" or "depth.win_next",
            { depth = Lang.upper(Threat.name(open)), next = Lang.upper(Threat.name(open + 1)) }), fonts.small, AMBER, 0.6)
    end
    -- Each wrapped line printed on its own (the pixel font draws taller than
    -- it reports: the big name's two lines overlapped).
    local textH = 0
    for k, l in ipairs(lines) do
        local _, wrapped = Say.wrap(l[2], l[1], tw)
        l.wrapped, l.lineH = wrapped, Say.height(l[2]) + ((l[2] == fonts.mid) and 6 or 2)
        l.h = #wrapped * l.lineH
        textH = textH + l.h + ((k <= 2) and G or 2)
    end
    local barH = (Threat.ZONES[Threat.MAX].zone + 1) * ui.DEPTH_BAND.h
    local h = smallH + G + math.max(barH, textH)
    return { h = h, open = open, level = level, tw = tw, lines = lines, barH = barH }
end

function ui.drawThreatPick(x, y, w)
    local L = ui.threatPickLayout(w)
    local level, open = L.level, L.open
    local smallH = Say.height(fonts.small)
    local G = ui.THREAT_GAP
    local B = ui.DEPTH_BAND
    local t = now()
    -- The label and the hint.
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.6))
    Say.print(Lang.t("depth.label"), x, y)
    if open > 0 then
        love.graphics.setColor(tint(AMBER, 0.85))
        Say.printf(Lang.t((app.lastDevice == "keyboard") and "depth.hint_keys" or "depth.hint_pad"), x, y, w, "right")
    end
    y = y + smallH + G
    -- The water column: a band a zone, surface to trench.
    local art = app.sprites and app.sprites.entities.depth_zones and app.sprites or nil
    local zones = Threat.ZONES[Threat.MAX].zone
    local half = B.h / 2
    for z = 0, zones do
        local by = y + z * B.h
        local anim = ui.DEPTH_ANIM[z]
        local dim = (2 * z > open) and 0.35 or 1
        if art and art:has("depth_zones", anim) then
            -- (Its pivot is its top-left corner: drawn from there.)
            art:drawTopLeft("depth_zones", anim, art:frameAt("depth_zones", anim, t), x, by, false, dim)
            if art:has("depth_zones", anim .. "_glow") and z <= open then
                love.graphics.setBlendMode("add")
                art:drawTopLeft("depth_zones", anim .. "_glow", art:frameAt("depth_zones", anim .. "_glow", t),
                    x, by, false, 0.8)
                love.graphics.setBlendMode("alpha")
            end
        else
            local c = ui.DEPTH_WATER[z]
            love.graphics.setColor(c[1], c[2], c[3], dim)
            love.graphics.rectangle("fill", x, by, B.w, B.h)
        end
    end
    -- Each level, a half band: its I or II, a faint line between them, and
    -- dark water over the levels not yet opened ("LOCKED" once a zone, or on
    -- its II alone when its I is open).
    love.graphics.setFont(fonts.small)
    local P0 = Sprites.SCALE
    for lv = 0, Threat.MAX do
        local hy = y + lv * half
        if lv > open then
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.5)
            love.graphics.rectangle("fill", x, hy, B.w, half)
            local kind = ui.depthLockKind(lv, open)
            if kind == "band" then                         -- (LOCKED, centred on the whole band)
                love.graphics.setColor(tint(IVORY, 0.4))
                Say.printf(Lang.t("depth.locked"), x, hy + (B.h - smallH) / 2, B.w, "center")
            elseif kind == "half" then                     -- (a half band cannot hold the word clear of the bracket above it)
                love.graphics.setColor(tint(IVORY, 0.4))
                Say.print(Threat.ZONES[lv].half, x + 4, hy + (half - smallH) / 2)
            end
        else
            love.graphics.setColor(tint(IVORY, 0.75))
            Say.print(Threat.ZONES[lv].half, x + 4, hy + (half - smallH) / 2)
        end
        if lv % 2 == 1 then                            -- (the line between a zone's I and II)
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.45)
            love.graphics.rectangle("fill", x, hy - math.floor(P0 / 2), B.w, P0 - 1)
        end
    end
    -- A bone rim round the column, an art pixel wide, lit top and left and
    -- steel bottom and right: the deep bands are the panel's own dark, and
    -- without it the Midnight down to the trench melted into it (the art
    -- agent's note, 2026-11-30).
    local P, H = Sprites.SCALE, (zones + 1) * B.h
    love.graphics.setColor(fx.CRUST[1], fx.CRUST[2], fx.CRUST[3], 0.9)
    love.graphics.rectangle("fill", x - P, y - P, B.w + 2 * P, P)
    love.graphics.rectangle("fill", x - P, y, P, H)
    love.graphics.setColor(0.35, 0.39, 0.53, 0.9)                  -- steel
    love.graphics.rectangle("fill", x - P, y + H, B.w + 2 * P, P)
    love.graphics.rectangle("fill", x + B.w, y, P, H)
    -- The chosen level: an amber bracket round its half band and a pointer at its side.
    local pulse = app.settings.reducedMotion and 1 or (0.75 + 0.25 * ui.wave(3))
    local sy = y + level * half
    love.graphics.setLineWidth(3)
    love.graphics.setColor(tint(AMBER, pulse))
    love.graphics.rectangle("line", x - 1, sy - 1, B.w + 2, half + 2)
    love.graphics.setLineWidth(1)
    love.graphics.polygon("fill", x + B.w + 4, sy + half / 2, x + B.w + 12, sy + half / 2 - 7, x + B.w + 12, sy + half / 2 + 7)
    -- Beside it: the zone, its bonus, the rules it adds.
    local tx, ty = x + B.w + 20, y
    for k, l in ipairs(L.lines) do
        love.graphics.setFont(l[2])
        love.graphics.setColor(tint(l[3], l[4]))
        for m, line in ipairs(l.wrapped) do Say.print(line, tx, ty + (m - 1) * l.lineH) end
        ty = ty + l.h + ((k <= 2) and G or 2)
    end
    love.graphics.setFont(fonts.small)
    return y + math.max(L.barH, ty - y)
end

-- out (0..1): the title sliding away as a run starts (the reef fades, the
-- logo rises and the panel drops); the creature is in play by then.
local function drawTitle(state, out)
    out = out or 0
    -- The blood reef (bg_title) once its art exists; until then the water, dimmed.
    if not ui.drawTitleReef(1 - out) then drawDim(0.68 * (1 - out)) end

    local top = 34 - math.floor(260 * out)
    if ui.has("logo", "drip") then
        -- Smaller here than on the main menu (ui.LOGO_SMALL), so the creature
        -- panel keeps its room; a layer scales about its centre, so the
        -- layer box is set back by the scaled-away half.
        local e = app.sprites.entities.logo
        local lw, lh = e.w * Sprites.SCALE, e.h * Sprites.SCALE
        local ls = ui.LOGO_SMALL
        local motion = not app.settings.reducedMotion
        local t = now()
        local lx, ly = math.floor((VIEW_W - lw) / 2), top - math.floor(lh * (1 - ls) / 2)
        ui.layer("logo", lx, ly, lw, lh, ui.drawLogo, lx, ly, nil,
            motion and 0.03 * math.sin(t * 0.9) or 0, ls * (motion and (1 + 0.02 * math.sin(t * 1.3)) or 1),
            motion and 3 * math.sin(t * 1.7) or 0, 0.5)
        top = top + math.floor(lh * ls)
    else
        love.graphics.setFont(fonts.big)
        love.graphics.setColor(tint(MINT, 1))
        Say.printf("REEF REAPER", 0, top, VIEW_W, "center")
        top = top + Say.height(fonts.big)
    end
    local prof = ui.profile
    if prof and prof.runs > 0 then
        ui.shadowPrintf(Lang.t("title.stats", { pearls = prof.cores, wave = prof.best.wave, runs = prof.runs, wins = prof.wins }),
            0, 10, VIEW_W - 16, "right", AMBER, 0.8)
    end

    -- The creature screen (reworked again, the user's playtest notes,
    -- 2026-11-29: "the threat level text in the creature selection screen"
    -- overlapped). The roster across the top; on the left the chosen one's
    -- name, description, what sets it apart and its record; on the right the
    -- Threat picker (ui.drawThreatPick); the call to hunt and the warning at
    -- the foot. The controls table is gone: a run's footer shows every key it
    -- uses, and this screen's footer its own. Everything is measured first
    -- and the panel fits it, each line kept clear of the next (the pixel font
    -- draws a little taller than it reports).
    local c = Creatures.get(state.creatureId)
    local locked = state.unlocked and not state.unlocked[state.creatureId]
    local p = prompts()
    local gorge = (c.jaw == "gorge")
    local glob = (c.weapon == "glob")
    local smallH, midH = Say.height(fonts.small), Say.height(fonts.mid)
    local G = ui.THREAT_GAP
    local lineH = smallH + 2
    local w = ui.TITLE_W
    local rw = ui.TITLE_RIGHT_W                      -- the right column
    local lw = w - 48 - 40 - rw                      -- the left column
    local labelW = 96                                -- (a translation's longer labels widen it, up to 40% of the column)

    -- Measure: the left column (name, description, traits, record)...
    local nameFont = (Say.width(fonts.big, Creatures.name(c.id):upper()) <= lw) and fonts.big or fonts.mid
    local _, blurbLines = Say.wrap(fonts.small, Creatures.blurb(c.id), lw)
    local spitNote = Creatures.note(c.id, "spit")
    -- (Each row: its label, then what it says; their words in "trait.*".)
    local traits = {
        { Lang.t(glob and "trait.spit" or "trait.no_spit"),
          glob and (spitNote and Lang.t("trait.spit.auto_note", { note = spitNote }) or Lang.t("trait.spit.auto"))
              or (Creatures.note(c.id, "weapon") or "") },
        { Lang.t("trait.dash"), Lang.t((c.weapon == "none" and c.dashBurst) and "trait.dash.bites" or "trait.dash.darts") },
    }
    if c.jaw then traits[#traits + 1] = { Lang.t(gorge and "trait.gorge" or "trait.jaw"), Creatures.note(c.id, "jaw") or "" } end
    if not locked then
        local fam = ui.aspectOpen(state.creatureId) and ui.profile.aspect and ui.profile.aspect[state.creatureId]
        traits[#traits + 1] = { Lang.t("trait.aspect"), (not ui.aspectOpen(state.creatureId)) and Lang.t("trait.aspect.shut")
            or (fam and Lang.t("trait.aspect.on", { family = Families.name(fam):lower() }) or Lang.t("trait.aspect.none")) }
    end
    for _, r in ipairs(traits) do labelW = math.max(labelW, math.min(math.floor(lw * 0.4), Say.width(fonts.small, r[1]) + 12)) end
    local rec = ui.profile and ui.profile.creature and ui.profile.creature[state.creatureId]
    local record = (rec and (rec.runs or 0) > 0)
        and Lang.t("title.record", { runs = rec.runs or 0, wins = rec.wins or 0, wave = rec.bestWave or 0 }) or nil
    local badge = ui.creatureBadge(state.creatureId)
    local leftH = Say.height(nameFont) + G + #blurbLines * smallH + 12
    for _, r in ipairs(traits) do
        local _, lines = Say.wrap(fonts.small, r[2], lw - labelW)
        leftH = leftH + #lines * lineH
    end
    if record then leftH = leftH + 12 + smallH end
    -- ...the right column (the Threat picker)...
    -- (MODIFY CREATURE at the right column's foot: under the panel it fell
    -- off the screen for the creatures with the longest text.)
    local rightH = ui.threatPickLayout(rw).h + ui.MODIFY_H
    local bodyH = math.max(leftH, rightH)
    -- ...and the foot: the call to hunt (or the lock), then the warning.
    local inner = w - 48
    -- The rescue only for a creature with a Jaw (the Moray's; the Eel's gorge).
    local warn = Lang.t((not c.jaw) and "title.warn" or (gorge and "title.warn_gorge" or "title.warn_jaw"))
    local _, warnLines = Say.wrap(fonts.small, warn, inner)
    local warnH = #warnLines * smallH
    local ctaH = midH + G + (locked and (smallH + 4) or 0)
    local y0 = top + 12
    local h = 12 + ui.ROSTER_H + 18 + bodyH + 22 + ctaH + 24     -- the foot clears the frame
    local showWarn = y0 + h + 8 + warnH <= VIEW_H - 14
    if showWarn then h = h + 8 + warnH end

    local x, y = (VIEW_W - w) / 2, y0
    if out > 0 then
        -- The logo rose by 260 above; the panel keeps its size and drops away.
        y = y + 260 * out + math.floor(VIEW_H * out * out)
    end
    drawPanel(x, y, w, h)

    local bodyY = ui.drawRoster(state, x, y + 12, w, out) + 18
    local lx, rx = x + 24, x + 24 + lw + 40

    -- The left column.
    local ly = bodyY
    love.graphics.setFont(nameFont)
    love.graphics.setColor(tint(IVORY, locked and 0.55 or 1))
    Say.print(Creatures.name(c.id):upper(), lx, ly)
    if badge then ui.drawBadge(badge, lx + Say.width(nameFont, Creatures.name(c.id):upper()) + 30, ly + Say.height(nameFont) / 2, 15) end
    ly = ly + Say.height(nameFont) + G
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, 0.85))
    Say.printf(Creatures.blurb(c.id), lx, ly, lw, "left")
    ly = ly + #blurbLines * smallH + 12
    for _, r in ipairs(traits) do
        love.graphics.setColor(tint(AMBER, 0.9))
        ui.fitPrintf(r[1], lx, ly, labelW - 8, "left")
        love.graphics.setColor(tint(IVORY, 1))
        Say.printf(r[2], lx + labelW, ly, lw - labelW, "left")
        local _, lines = Say.wrap(fonts.small, r[2], lw - labelW)
        ly = ly + #lines * lineH
    end
    if record then
        ly = ly + 12
        love.graphics.setColor(tint(IVORY, 0.5))
        Say.print(record, lx, ly)
    end

    -- The right column, behind a bone seam.
    love.graphics.setColor(tint(RULE, 1))
    love.graphics.rectangle("fill", rx - 21, bodyY + 4, 2, bodyH - 8)
    ui.drawThreatPick(rx, bodyY, rw)
    -- MODIFY CREATURE (ui.MODIFY), at the right column's foot, its pad / key
    -- under it (this screen's footer lies under the panel's art, unseen).
    do
        local b = ui.MODIFY
        local bw = ui.bigButtonW(b)
        local by = bodyY + bodyH - 36
        ui.placeButton("modify1", b, rx + bw * 0.85 / 2, by, bw, 38, ui.modifyFocus == 1, 0.85, false, 7)
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(IVORY, 0.6))
        Say.printf(p.workshop, rx, math.floor(by + 22), bw * 0.85, "center")
    end

    -- The foot.
    local ctaY = bodyY + bodyH + 22
    love.graphics.setFont(fonts.mid)
    if locked then
        local denied = fx.lockedAt and now() - fx.lockedAt < 0.4
        ui.heading(Lang.t("title.locked"), x, ctaY, w, denied and CORAL or IVORY, CORAL, denied and 6 or 2)
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(AMBER, 1))
        Say.printf(Lang.t("title.to_unlock", { how = Creatures.unlockText(c.id) }), x, ctaY + midH + G, w, "center")
    else
        ui.heading(Lang.t("title.hunt", { key = p.start }), x, ctaY, w, AMBER, CORAL, 3)
    end
    if showWarn then
        love.graphics.setFont(fonts.small)
        love.graphics.setColor(tint(CORAL, 0.95))
        Say.printf(warn, x + 24, ctaY + ctaH + 8, inner, "center")
    end
    -- The ones still on their way to their wells (ui.drawRoster): over the panel.
    if out == 0 and app.sprites then ui.drawSchool(state, true) end
end

-- The roster on the creature screen: one well per creature, in
-- Creatures.ORDER. The chosen one is lit and alive (the real player swims in
-- its well at full size, clipped to it); the rest hold their idle pose at
-- two thirds (2x, so every pixel stays whole), a locked one as a slate
-- silhouette. A creature still swimming here leaves its well empty
-- (drawTitle draws it over the panel). Arrows at the ends; a click on a well chooses it (ui.rosterAt).
-- Returns the y under the row.
ui.ROSTER_H = 116
function ui.drawRoster(state, x, y, w, out)
    local n = #Creatures.ORDER
    local arrowW, gap, pad = 28, 8, 24
    local slotW = math.floor((w - 2 * pad - 2 * arrowW - (n - 1) * gap) / n)
    local rowW = n * slotW + (n - 1) * gap
    local x0 = math.floor(x + (w - rowW) / 2)
    local h = ui.ROSTER_H
    ui.rosterRects = {}
    for i, id in ipairs(Creatures.ORDER) do
        local sx = x0 + (i - 1) * (slotW + gap)
        local chosen = (id == state.creatureId)
        local isLocked = state.unlocked and not state.unlocked[id]
        local cx, cy = sx + slotW / 2, y + h / 2
        if chosen then
            ui.button("focus", sx, y, slotW, h)
        elseif ui.has("ui_panel", "inset") then
            app.sprites:drawNineSlice("ui_panel", "inset", sx, y, slotW, h, 1)
        else
            love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.9)
            love.graphics.rectangle("fill", sx, y, slotW, h)
        end
        local art = app.playerArt({ creatureId = id })
        local m = ui.school and ui.school.by[id]
        local away = out == 0 and m ~= nil and m.at ~= "home" and m.at ~= "new"
        if app.sprites and chosen and out == 0 then
            local px, py, pw, ph = love.graphics.getScissor()
            local x1, y1 = love.graphics.transformPoint(sx + 4, y + 4)
            local x2, y2 = love.graphics.transformPoint(sx + slotW - 4, y + h - 4)
            love.graphics.intersectScissor(math.floor(x1), math.floor(y1),
                math.max(0, math.floor(x2 - x1)), math.max(0, math.floor(y2 - y1)))
            if isLocked then
                app.sprites.tint = ui.LOCKED_TINT                -- a silhouette until it is earned
                app.sprites:draw(art, "idle", app.sprites:frameAt(art, "idle", now()), cx, cy, false, 0.85)
                app.sprites.tint = nil
            elseif not away then
                drawPlayer(state)                               -- the real player swims a small window
            end
            love.graphics.setScissor(px, py, pw, ph)
        elseif app.sprites and not chosen and not away then
            love.graphics.push()
            love.graphics.translate(math.floor(cx), math.floor(cy))
            love.graphics.scale(2 / 3, 2 / 3)
            if isLocked then app.sprites.tint = ui.LOCKED_TINT end
            app.sprites:draw(art, "idle", 1, 0, 0, false, isLocked and 0.85 or 0.7)
            app.sprites.tint = nil
            love.graphics.pop()
        end
        local badge = ui.creatureBadge(id)
        if badge then ui.drawBadge(badge, sx + slotW - 22, y + 20, 15) end
        ui.rosterRects[i] = { cx = cx, cy = cy, hw = slotW / 2, hh = h / 2 }
        -- Hovered (the mouse): an UPGRADES button into this creature's
        -- Workshop (the user's playtest notes, 2026-11-29).
        ui.rosterUpRects = ui.rosterUpRects or {}
        ui.rosterUpRects[i] = nil
        if ui.rosterHover == i then
            local bw, bh = slotW - 6, 24
            local bx, by = sx + 3, y + h - bh - 4
            ui.button(ui.rosterUpHot == i and "focus" or "normal", bx, by, bw, bh)
            love.graphics.setFont(fonts.small)
            love.graphics.setColor(tint(AMBER, 1))
            local label = Lang.t("title.upgrades")
            Say.print(label, math.floor(bx + (bw - Say.width(fonts.small, label)) / 2),
                by + math.floor((bh - Say.height(fonts.small)) / 2) + (fonts.pixel and 1 or 0))
            ui.rosterUpRects[i] = { bx, by, bw, bh }
        end
    end
    -- The arrows: left/right (or the D-pad) step through the roster.
    love.graphics.setFont(fonts.mid)
    local motion = not app.settings.reducedMotion
    local nudge = motion and math.floor(4 * math.max(0, math.sin(now() * 4)) + 0.5) or 0
    local ay = y + (h - Say.height(fonts.mid)) / 2
    love.graphics.setColor(tint(AMBER, 0.6 + 0.4 * ui.wave(4)))
    Say.print("<", x0 - arrowW + 4 - nudge, ay)
    Say.print(">", x0 + rowW + arrowW - 4 - Say.width(fonts.mid, ">") + nudge, ay)
    return y + h
end

-- Difficulty badges (the user's playtest notes, 2026-11-29): a creature's
-- and an item's deepest zone won. The zones are ordered, so the colours
-- climb one ramp, cool to hot (ivory at the Sunlight Zone to gold at the
-- Hadal), and the zone's initial is always printed on it: colour is never
-- the only channel.
fx.THREAT_COLORS = { [0] = IVORY, hex("#5AB4F5"), VIOLET, CORAL, AMBER }
-- The hand-drawn badges (zone_badges_small 20 px, zone_badges_large 30 px,
-- shown 1:1 like the card art), a frame a zone; the zone's initial is
-- printed on the badge's dark plate, in the zone's colour. A plain pill
-- r tall-half until the art loads. Where the letters would be tiny (r under
-- 14: the small sheet's 5 px caps, 0.6 mm on a 7-inch screen) the callers draw
-- the badge bare (no letters): the frame is a zone's own, and the name of the
-- depth is written where there is room (the Steam Deck audit, the owner's pick:
-- a large badge on the roster and by the name, no tiny letters on grids).
ui.ZONE_FRAME = { [0] = "sunlight", "twilight", "midnight", "abyssal", "hadal" }
function ui.drawBadge(level, cx, cy, r, bare)
    level = Threat.clamp(level)
    local zone = Threat.ZONES[level].zone               -- (the zone's badge and colour; its I or II printed: "MII")
    local c = fx.THREAT_COLORS[zone]
    local label = Threat.badge(level)
    local sheet = (r >= 14) and "zone_badges_large" or "zone_badges_small"
    if app.sprites and app.sprites.entities[sheet] then
        local x, y = math.floor(cx + 0.5), math.floor(cy + 0.5)
        app.sprites:drawScaled(sheet, "zones", app.sprites:named(sheet, "zones", ui.ZONE_FRAME[zone]), x, y, 0, 1 / Sprites.SCALE, 1)
        if bare then return end
        -- (The pixel font at the badge's own scale, 1x or 2x, to fit its plate.)
        local k = (r >= 14) and 2 or 1
        ui.badgeFonts = ui.badgeFonts or {}
        if ui.badgeFonts[k] == nil then ui.badgeFonts[k] = app.sprites:font("font_pixel_small", k) or false end
        local font = ui.badgeFonts[k] or fonts.small
        love.graphics.setFont(font)
        love.graphics.setColor(c[1], c[2], c[3], 1)
        Say.print(label, math.floor(x - Say.width(font, label) / 2 + 0.5), math.floor(y - Say.height(font) / 2 + 0.5))
        return
    end
    local font = (r >= 14) and fonts.hud or fonts.small
    local hw = math.max(r, Say.width(font, label) / 2 + 5)
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.9)
    love.graphics.rectangle("fill", cx - hw - 2, cy - r - 2, 2 * hw + 4, 2 * r + 4, r + 2, r + 2)
    love.graphics.setColor(c[1], c[2], c[3], 1)
    love.graphics.rectangle("fill", cx - hw, cy - r, 2 * hw, 2 * r, r, r)
    if bare then return end
    love.graphics.setFont(font)
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 1)
    Say.print(label, math.floor(cx - Say.width(font, label) / 2 + 0.5),
        math.floor(cy - Say.height(font) / 2 + (fonts.pixel and 1 or 0) + 0.5))
end

-- A creature's badge: the highest Threat it has won at, or nil.
function ui.creatureBadge(id)
    local e = ui.profile and ui.profile.creature and ui.profile.creature[id]
    if e and (e.wins or 0) > 0 then return e.threat or 0 end
    return nil
end

-- The roster well under a window point (index into Creatures.ORDER), if any.
function ui.rosterAt(mx, my)
    local scale, offX, offY, scaleY = ui.letterbox()
    local vx, vy = (mx - offX) / scale, (my - offY) / scaleY
    for i, r in pairs(ui.rosterRects or {}) do
        if math.abs(vx - r.cx) <= r.hw and math.abs(vy - r.cy) <= r.hh then return i end
    end
    return nil
end

-- The title reef (bg_title, art/STYLE.md "Menu backdrops"): the flesh walls,
-- then their living lights (drift_glow: plumes, anemone tips, polyps, jelly
-- rims, the lure, glowing snow) with the baked halo, breathing with the
-- music's beat as the enemies' lights do (fx.light). False without the art.
-- The reef's water (the user, 2026-11-29: "use some of the shading and
-- filter tricks for the reef part of the main menu"): in one pass over the
-- reef art, caustic light ripples across it (brightest near the surface)
-- and the water sways it sideways a whole art pixel at a time, both worked
-- out per art pixel (pix screen px each, from origin) so it stays pixel
-- art. Reduced motion holds both still.
ui.REEF_SHADER = [[
extern number time;
extern vec2 pix;
extern vec2 origin;
extern number caustic;
extern number warp;
extern vec2 texel;
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec2 a = floor((sc - origin) / pix);
    float off = floor(warp * sin(a.y * 0.21 + time * 1.1) * step(0.0, a.y) + 0.5);
    vec4 px = Texel(tex, tc + vec2(off * texel.x, 0.0));
    vec2 p = a * 0.085;
    float w = sin(p.x * 1.1 + time * 0.55) + sin(p.y * 1.4 - time * 0.4) + sin((p.x - p.y) * 0.8 + time * 0.7);
    float c = pow(max(0.0, 1.0 - abs(w) * 0.85), 3.0);
    c = floor(c * 4.0) / 4.0;
    float depth = clamp(1.0 - a.y / 240.0, 0.15, 1.0);
    px.rgb += px.rgb * c * caustic * depth;
    return px * color;
}
]]

-- Living light (the user: "bioluminescent color changes on parts of the
-- menu to make it feel extra alive"): the cool lights (cyan through violet to
-- magenta) drift through that range in a slow wave that travels across the
-- screen, as a comb jelly's colour runs along its rows, and swell on the
-- music's beat. Warm lights (the angler's amber lure, the flesh's reds) keep
-- their colour, and so do the buttons' lamps, whose colour names their
-- action (design library, color.md: colour that carries meaning stays put).
ui.LIVING_SHADER = [[
extern number time;
extern number beat;
extern number amount;
extern number res;
vec3 rgb2hsv(vec3 c) {
    vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
    vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
    vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
    float d = q.x - min(q.w, q.y);
    float e = 1.0e-10;
    return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}
vec3 hsv2rgb(vec3 c) {
    vec4 K = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
    vec3 p = abs(fract(c.xxx + K.xyz) * 6.0 - K.www);
    return c.z * mix(K.xxx, clamp(p - K.xxx, 0.0, 1.0), c.y);
}
vec4 effect(vec4 color, Image tex, vec2 tc, vec2 sc) {
    vec4 px = Texel(tex, tc);
    vec3 hsv = rgb2hsv(px.rgb);
    float cool = smoothstep(0.40, 0.46, hsv.x) * (1.0 - smoothstep(0.93, 0.98, hsv.x)) * step(0.15, hsv.y);
    vec2 u = sc / res;
    float wave = 0.5 + 0.5 * sin(u.x * 5.0 - u.y * 3.0 + time * 0.8);
    float shift = amount * cool * (0.16 * wave + 0.10 * sin(time * 0.31 + u.y * 2.0));
    hsv.x = fract(hsv.x + shift);
    hsv.z = min(1.0, hsv.z * (1.0 + 0.3 * beat * cool));
    return vec4(hsv2rgb(hsv), px.a) * color;
}
]]

function ui.shader(key, src)
    ui.shaders = ui.shaders or {}
    if ui.shaders[key] == nil then
        local ok, sh = pcall(love.graphics.newShader, src)
        ui.shaders[key] = ok and sh or false
    end
    return ui.shaders[key] or nil
end

-- Set the living-light shader for the draws that follow (nil when shaders
-- are unavailable). res is the height the wave is measured against.
function ui.livingLight(res)
    local sh = ui.shader("living", ui.LIVING_SHADER)
    if not sh then return nil end
    local calm = app.settings.reducedMotion
    sh:send("time", calm and 0 or now())
    sh:send("beat", calm and 0 or fx.light.beat)
    sh:send("amount", 1)
    sh:send("res", res or love.graphics.getHeight())
    love.graphics.setShader(sh)
    return sh
end

-- Light rays slanting down through the water from the surface, swaying
-- slowly (as in the Shallows: background.lua), and drawn additive.
-- (Spread across the 16:9 view, between the widened walls; five where the
-- 960-wide title had four.)
ui.REEF_RAYS = { { 250, 42, 0.07 }, { 480, 30, 0.05 }, { 700, 52, 0.06 }, { 900, 34, 0.05 }, { 1080, 26, 0.04 } }
function ui.drawReefRays(alpha)
    local t = app.settings.reducedMotion and 0 or now()
    local c = hex("#CFF5A6")
    love.graphics.setBlendMode("add")
    for i, r in ipairs(ui.REEF_RAYS) do
        local x0 = r[1] + 40 * math.sin(t * 0.13 + i * 2.1)
        local w = r[2]
        local a = r[3] * (0.75 + 0.25 * math.sin(t * 0.4 + i)) * alpha
        love.graphics.setColor(c[1], c[2], c[3], a)
        love.graphics.polygon("fill", x0, 0, x0 + w, 0, x0 + w - 190, 560, x0 - 190 - w * 0.6, 560)
        love.graphics.setColor(c[1], c[2], c[3], a * 0.5)
        love.graphics.polygon("fill", x0 + w * 0.25, 0, x0 + w * 0.75, 0, x0 + w * 0.6 - 120, 360, x0 - 120, 360)
    end
    love.graphics.setBlendMode("alpha")
end

-- The reef: the art in its water (REEF_SHADER), rays through it, then its
-- living lights (drift_glow, halo and all) through LIVING_SHADER on the
-- music's beat, then a vignette and the near motes for depth.
function ui.drawTitleReef(alpha)
    local bg = ui.firstAnim("bg_title")
    if not bg then return false end
    local f = app.sprites:frameAt("bg_title", bg, ui.t())
    local e = app.sprites.entities.bg_title
    local calm = app.settings.reducedMotion
    -- Centred by its own width (16:9: a 4:3 sheet sits in dark water until
    -- the wider one is drawn; the 427-wide one fills the view).
    local bx = math.floor((VIEW_W - e.w * Sprites.SCALE) / 2)
    if bx > 0 then
        love.graphics.setColor(VOID[1], VOID[2], VOID[3], alpha)
        love.graphics.rectangle("fill", 0, 0, VIEW_W, VIEW_H)
    end
    local sh = ui.shader("reef", ui.REEF_SHADER)
    if sh then
        local scale, offX, offY, scaleY = ui.letterbox()
        local img = e.image
        sh:send("time", calm and 0 or now())
        sh:send("pix", { Sprites.SCALE * scale, Sprites.SCALE * scaleY })
        sh:send("origin", { offX + bx * scale, offY })
        sh:send("caustic", 0.45)
        sh:send("warp", calm and 0 or 1)
        sh:send("texel", { 1 / img:getWidth(), 1 / img:getHeight() })
        love.graphics.setShader(sh)
    end
    app.sprites:drawTopLeft("bg_title", bg, f, bx, 0, false, alpha)
    love.graphics.setShader()
    ui.drawReefRays(alpha)
    local glow = e.anims[bg].glow
    if glow then
        local L = fx.light
        local s = Sprites.SCALE
        love.graphics.setBlendMode(ui.splitBlend())
        ui.livingLight()
        app.sprites:drawHalo("bg_title", glow, f, bx + e.ax * s, e.ay * s, false, (0.35 + 0.3 * L.beat + 0.1 * L.body) * alpha)
        app.sprites:drawTopLeft("bg_title", glow, f, bx, 0, false, (0.75 + 0.25 * math.max(L.beat, L.spark)) * alpha)
        love.graphics.setShader()
        love.graphics.setBlendMode("alpha")
    end
    -- Depth: the edges fall away into the dark.
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 0.4 * alpha)
    love.graphics.draw(fx.darkTex(), -VIEW_W * 0.25, -VIEW_H * 0.3, 0, VIEW_W * 1.5 / 128, VIEW_H * 1.6 / 128)
    fx.drawMotes()
    return true
end

-- The title card (art/STYLE.md "Title logo", 2026-11-29, drawn by hand in
-- Pixelorama: an anglerfish dangles its lure over the word, and the lure's
-- moving pool of light, baked into drip_glow, lights the letters like prey):
-- the art, then its emissive layer with the baked halo, breathing with the
-- music's beat (fx.light). The halo is kept low (0.25-0.35) so the letters
-- away from the lure stay dark and the pool reads; no RGB-split fringe. In
-- its layer canvas, so the glow is plain alpha there (ui.splitBlend).
ui.LOGO_SMALL = 0.62             -- its scale on the creature screen
ui.LOGO_MENU = 1.45              -- and on the main menu (16:9; was 1.12)
function ui.drawLogo(x, y)
    local f = app.sprites:frameAt("logo", "drip", ui.t())
    app.sprites:drawTopLeft("logo", "drip", f, x, y)
    local e = app.sprites.entities.logo
    local glow = e.anims.drip.glow
    if glow then
        local L = fx.light
        local s = Sprites.SCALE
        love.graphics.setBlendMode(ui.splitBlend())
        ui.livingLight()
        app.sprites:drawHalo("logo", glow, f, x + e.ax * s, y + e.ay * s, false, 0.25 + 0.10 * L.beat)
        app.sprites:drawTopLeft("logo", glow, f, x, y, false, 0.88 + 0.12 * math.max(L.beat, L.spark))
        love.graphics.setShader()
        love.graphics.setBlendMode("alpha")
    end
end

-- The studio's splash at boot (2026-12-05, the owner: Ulysses Bloom
-- Studios, its logo art job 32): the logo blooming over the wordmark, about
-- 2.4 s, fading in and out over the title; any key, click or button skips
-- it (that press does nothing else). The tools that drive the game clear it
-- after loading (ui.splash = nil: the screen walk, the benchmark).
ui.SPLASH = { IN = 0.35, HOLD = 1.6, OUT = 0.45, FPS = 10 }
function ui.skipSplash()
    local S = ui.SPLASH
    local t = now() - ui.splash.t0
    if t < S.IN + S.HOLD then ui.splash.t0 = now() - (S.IN + S.HOLD) end      -- (straight to its fade)
end
function ui.updateSplash()
    local S = ui.SPLASH
    if ui.splash and now() - ui.splash.t0 >= S.IN + S.HOLD + S.OUT then ui.splash = nil end
end
function ui.drawSplash()
    local S = ui.SPLASH
    local t = now() - ui.splash.t0
    local fadeOut = math.max(0, math.min(1, (t - S.IN - S.HOLD) / S.OUT))
    local a = math.min(1, t / S.IN) * (1 - fadeOut)                  -- (its content)
    local W, H = love.graphics.getDimensions()
    love.graphics.push("all")
    love.graphics.origin()
    love.graphics.setScissor()
    local scale, offX, offY, scaleY = ui.letterbox()
    love.graphics.setColor(VOID[1], VOID[2], VOID[3], 1 - fadeOut)    -- (the bars)
    love.graphics.rectangle("fill", 0, 0, W, H)
    love.graphics.setColor(BG[1], BG[2], BG[3], 1 - fadeOut)          -- (the title stays hidden until the fade)
    love.graphics.rectangle("fill", offX, offY, VIEW_W * scale, VIEW_H * scaleY)
    love.graphics.translate(offX, offY)
    love.graphics.scale(scale, scaleY)
    local cy = VIEW_H / 2 + 10
    if app.sprites and app.sprites:has("studio_logo") then
        local anim = app.sprites:has("studio_logo", "bloom") and "bloom" or "idle"
        local n = #app.sprites.entities.studio_logo.anims[anim].quads
        local f = math.min(n, math.floor(math.max(0, t - S.IN * 0.5) * S.FPS) + 1)   -- (the flower opens once)
        app.sprites:drawScaled("studio_logo", anim, f, VIEW_W / 2, VIEW_H / 2 - 60, 0, 1, a)
        cy = VIEW_H / 2 + 80
    end
    love.graphics.setFont(fonts.mid)
    love.graphics.setColor(tint(IVORY, a))
    Say.printf("ULYSSES BLOOM STUDIOS", 0, cy, VIEW_W, "center")
    love.graphics.pop()
end

-- The photosensitivity notice (1.0 readiness C12: bosses strobe to the music
-- and nothing said so): on the first title, after the splash, a short panel
-- that points at FLASHES in the settings' ACCESSIBILITY tab. Any key, click or
-- button closes it, and it is remembered (settings.flashNoticeSeen) so it
-- shows once. FLASHES itself stays off by default: the notice and one setting
-- are the player's choice, not a change to the game's look.
ui.FLASH_NOTICE_GUARD = 0.4                      -- (a press that skipped the splash must not close it)
function ui.startFlashNotice()
    ui.flashNotice = (not app.settings.flashNoticeSeen) and {} or nil
end
function ui.flashNoticeActive()
    return ui.flashNotice ~= nil and not ui.splash and app.game ~= nil and app.game.mode == "title"
end
-- A press while it is open: returns true when it took the press.
function ui.flashNoticeKey()
    if not ui.flashNoticeActive() then return false end
    if ui.flashNotice.t0 and now() - ui.flashNotice.t0 >= ui.FLASH_NOTICE_GUARD then
        ui.flashNotice = nil
        app.settings.flashNoticeSeen = true
        ui.saveSettings()
        Sound.play("pickup")
    end
    return true
end
function ui.drawFlashNotice()
    if not ui.flashNoticeActive() then return end
    local N = ui.flashNotice
    N.t0 = N.t0 or now()
    local a = math.min(1, (now() - N.t0) / 0.25)
    local w = 780
    local text = Lang.t("notice.flash.body")
    local _, lines = Say.wrap(fonts.body, text, w - 80)
    local h = 36 + Say.height(fonts.mid) + 22 + #lines * Say.height(fonts.body) + 28 + Say.height(fonts.small) + 30
    local x, y = (VIEW_W - w) / 2, math.floor((VIEW_H - h) / 2)
    drawDim(0.72 * a)
    love.graphics.push()
    love.graphics.setColor(1, 1, 1, a)
    drawPanel(x, y, w, h)
    love.graphics.setFont(fonts.mid)
    love.graphics.setColor(tint(AMBER, a))
    Say.printf(Lang.t("notice.flash.title"), x, y + 36, w, "center")
    love.graphics.setFont(fonts.body)
    love.graphics.setColor(tint(IVORY, a))
    Say.printf(text, x + 40, y + 36 + Say.height(fonts.mid) + 22, w - 80, "center")
    love.graphics.setFont(fonts.small)
    love.graphics.setColor(tint(IVORY, (0.75 + 0.2 * ui.wave(2)) * a))
    Say.printf(Lang.t(app.lastDevice == "gamepad" and "prompt.any_button" or "prompt.any_key"),
        x, y + h - 30 - Say.height(fonts.small), w, "center")
    love.graphics.pop()
end

return {
    drawTitle = drawTitle,
}
