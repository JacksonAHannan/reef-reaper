-- Reef Reaper -- first-time tips (2026-12-04; the gap to a 1.0 release:
-- "a first-run path"; the owner approved the night's decisions ahead).
-- Pure Lua: no LOVE calls.
--
-- One short note the first time each part of the game appears, beside it,
-- never pausing the game or taking input (the design library: teach through
-- the real task, routine information inline rather than modal, and never
-- block a returning player with repeated tours). Each is shown once a
-- profile (save.lua tips.<id>), and the settings can turn them all off.
--
-- Each tip: its screen (mode, and the shop's or draft's kind when it
-- matters), a title, and a line or two. %name% in the text is the player's
-- button for it (controls.lua PROMPTS), so it reads right on a keyboard and
-- on a pad. In play a tip shows for PLAY_TIME s; on a menu screen until the
-- screen changes, MENU_TIME s at most, or MENU_MIN s when another waits.
-- A new profile meets some systems in steps (milestones.lua): a system's tip
-- shows when the run first has it (Tips.applies), and a tip that speaks of
-- one the run lacks reads otherwise (def.without).

local Tips = {}

Tips.PLAY_TIME = 8
Tips.FADE = 0.4
Tips.MENU_MIN = 6
Tips.MENU_TIME = 30

Tips.DEFS = {
    eat = { mode = "playing", title = "EAT TO GROW",
        text = "Your spit aims itself. Swim over the meat fish drop: it grows you, and it is what you spend in the shop." },
    dash = { mode = "playing", title = "DASH",
        text = "%dash% dashes. Every dash is untouchable; your dashes come back together a moment after the last." },
    levels = { mode = "draft", kind = "stat", title = "A LEVEL GROWN",
        text = "Each level is a stat upgrade: pick one of three. They stack." },
    shop = { mode = "shop", kind = "shop", title = "THE SHOP",
        text = "Put a card on its part of your body to grow it. Each part grows two; a third sends one to the tray.",
        without = { tray = "Put a card on its part of your body to grow it. Each part grows two; a third replaces one, which is sold." } },
    water = { mode = "shop", kind = "shop", title = "CHOOSE THE WATER",
        text = "You leave by choosing the next wave's water. Calm Waters mends you; a riskier one pays more." },
    tiers = { mode = "shop", kind = "shop", title = "TIERS",
        text = "%upgrade% upgrades a grown card to II, then III. %inspect% shows what each tier does." },
    tray = { mode = "shop", kind = "shop", title = "THE TRAY",
        text = "A card swapped off your body now waits in the tray: grow it back later, or sell it. Banish drops an offer from the run for good." },
    routes = { mode = "shop", kind = "shop", title = "THEMED WATERS",
        text = "Before a themed wave, each water leads to its own theme, named on it. Your choice of water is your choice of wave." },
    variants = { mode = "shop", title = "A VARIANT",
        text = "A card can come as a variant, with a job of its own: Glowing, Nacre, Iridescent or Abyssal. %inspect% says what it does." },
    families = { mode = "shop", kind = "shop", title = "A FAMILY RANKED",
        text = "Grow two, four or six cards of one family and it gains a new rule. Each common Venom card grown also adds to your poison." },
    fusion = { mode = "shop", kind = "shop", title = "A FUSION",
        text = "Amber dashes mark a card that fuses with one in its part: grow both to III and they become one." },
    boss = { mode = "playing", title = "A BOSS",
        text = "Keep hitting it or its armor regrows. When it channels its big move, three dash bites break it." },
    graft = { mode = "draft", kind = "graft", title = "A GRAFT",
        text = "The boss's body breaks into parts. The one you take grafts on for the rest of the run." },
    molt = { mode = "shop", kind = "molt", title = "A MOLT",
        text = "Each boss beaten, you molt: new parts open on your body, and this shop sells cards for them." },
    champion = { mode = "playing", title = "A CHAMPION",
        text = "Spit barely scratches its armour; your dash bites go through. The wave ends when it is eaten." },
    coil = { mode = "playing", title = "A COILER",
        text = "Its ring follows you as it closes; swimming never gets out. Dash out (%dash%) as it tightens." },
    chain = { mode = "playing", title = "CHAIN JELLIES",
        text = "Their current runs and rests by turns. Slip through while it is dim, or dash through it (%dash%)." },
    mend = { mode = "playing", title = "A CLEANER WRASSE",
        text = "It mends the wounded fish near it. Eat it first." },
    shell = { mode = "playing", title = "A SHIELDBACK",
        text = "Spit glances off its shell. Bite through it with a dash (%dash%), or keep spitting till it cracks." },
    vent = { mode = "playing", title = "A VENT",
        text = "Watch the seabed: a rumble, then scalding water to the top. It scalds the fish too." },
    convoy = { mode = "playing", title = "A CARRIER",
        text = "Eat it before it reaches the far side, and its hold is yours: a free upgrade." },
    net = { mode = "playing", title = "A GHOST NET",
        text = "Fish caught in it are stuck: easy meat. It slows you; a dash (%dash%) tears through it, and frees the fish there." },
    seep = { mode = "playing", title = "A COLD SEEP",
        text = "Dash (%dash%) into a column of bubbles and it carries you straight up, further. Fish in it are slowed." },
    sardines = { mode = "playing", title = "A BAIT BALL",
        text = "Each fry rams you as any fish does. Dash through the ball (%dash%) to eat a mouthful at once." },
    whale = { mode = "playing", title = "A WHALE FALL",
        text = "Fish feeding on the carcass are worth twice the meat. Dash low over it (%dash%) to tear meat away." },
    ray = { mode = "playing", title = "AN ELECTRIC RAY",
        text = "Its current sweeps the whole water: no gap. Dash through it (%dash%) as it reaches you." },
    latch = { mode = "playing", title = "A LATCHER",
        text = "It clings and slows you, and bites if left on. A dash (%dash%) shakes it off, bitten." },
    descent = { mode = "descent", title = "THE DESCENT",
        text = "Between depths you sink past three things: stop at one. What it gives is yours in the molt's shop." },
    keystone = { mode = "shop", kind = "keystones", title = "A KEYSTONE",
        text = "A keystone changes one rule of the game for the rest of the run." },
}

-- The shop's own tips, one a visit, in this order.
Tips.SHOP_ORDER = { "shop", "water", "tiers", "tray", "routes", "variants" }

-- The tips that came with the systems opening in steps: a profile from before
-- them has met those systems (save.lua counts these read).
Tips.OPENING = { "tray", "routes", "variants" }

-- Whether the run in state, on its shop screen, shows what tip id is about:
-- true for a tip with no such condition.
function Tips.applies(id, state)
    local shop = state and state.shop
    if id == "tray" then return require("milestones").runHas(state, "tray") end
    if id == "routes" then return (shop and shop.routes) ~= nil end
    if id == "variants" then return (shop and shop.variants and next(shop.variants)) ~= nil end
    return true
end

-- A tip's text with the player's buttons filled in (prompts: a controls.lua
-- PROMPTS table), as the run in state reads it (nil: the full game).
function Tips.text(id, prompts, state)
    local d = Tips.DEFS[id]
    local text = d.text
    for system, other in pairs(d.without or {}) do
        if not require("milestones").runHas(state, system) then text = other end
    end
    return (text:gsub("%%(%w+)%%", function(k) return (prompts and prompts[k]) or k:upper() end))
end

-- Whether a tip is still to show for this profile (and tips are on).
function Tips.due(profile, on, id)
    if not on or not Tips.DEFS[id] then return false end
    return not (profile and profile.tips and profile.tips[id])
end

-- Mark a tip shown.
function Tips.mark(profile, id)
    if not profile then return end
    profile.tips = profile.tips or {}
    profile.tips[id] = 1
end

-- Whether a tip belongs on this screen (mode, and its kind when it names one).
function Tips.fits(id, mode, kind)
    local d = Tips.DEFS[id]
    return d ~= nil and d.mode == mode and (d.kind == nil or d.kind == kind)
end

return Tips
