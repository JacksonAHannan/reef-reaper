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

local Lang = require("lang")

local Tips = {}

Tips.PLAY_TIME = 8
Tips.FADE = 0.4
Tips.MENU_MIN = 6
Tips.MENU_TIME = 30

Tips.DEFS = {
    eat = { mode = "playing" },
    dash = { mode = "playing" },
    levels = { mode = "draft", kind = "stat" },
    shop = { mode = "shop", kind = "shop", without = { "tray" } },
    water = { mode = "shop", kind = "shop" },
    tiers = { mode = "shop", kind = "shop" },
    tray = { mode = "shop", kind = "shop" },
    routes = { mode = "shop", kind = "shop" },
    variants = { mode = "shop" },
    families = { mode = "shop", kind = "shop" },
    fusion = { mode = "shop", kind = "shop" },
    boss = { mode = "playing" },
    trophy = { mode = "draft", kind = "trophy" },
    molt = { mode = "shop", kind = "molt" },
    champion = { mode = "playing" },
    coil = { mode = "playing" },
    chain = { mode = "playing" },
    mend = { mode = "playing" },
    shell = { mode = "playing" },
    vent = { mode = "playing" },
    convoy = { mode = "playing" },
    net = { mode = "playing" },
    seep = { mode = "playing" },
    sardines = { mode = "playing" },
    whale = { mode = "playing" },
    ray = { mode = "playing" },
    latch = { mode = "playing" },
    graze = { mode = "playing" },               -- (close calls pay: W56)
    volley = { mode = "playing" },
    descent = { mode = "descent" },
    keystone = { mode = "shop", kind = "keystones" },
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

-- A tip's title (lang/en.lua "tip.<id>.title").
function Tips.title(id) return Lang.t("tip." .. id .. ".title") end

-- A tip's text with the player's buttons filled in (prompts: a controls.lua
-- PROMPTS table, its names the text's {placeholders}), as the run in state
-- reads it (nil: the full game). d.without: the systems whose absence picks
-- "tip.<id>.text_without_<system>". A creature whose attack the text is
-- wrong about reads its own, "tip.<id>.text.<creature>", as the Workshop's
-- texts do (W75: the Tiger, the Moray and the Anglerfish spit nothing).
function Tips.text(id, prompts, state)
    local key = "tip." .. id .. ".text"
    for _, system in ipairs(Tips.DEFS[id].without or {}) do
        if not require("milestones").runHas(state, system) then key = key .. "_without_" .. system end
    end
    local creature = state and state.creatureId
    if creature and Lang.has(key .. "." .. creature) then key = key .. "." .. creature end
    return Lang.t(key, setmetatable({}, { __index = function(_, k) return (prompts and prompts[k]) or k:upper() end }))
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
