-- Reef Reaper -- grafts: Devour the Boss (the owner's picks, 2026-11-30 and
-- 2026-12-02; research/graft-tables.md, local). Pure Lua: no LOVE calls.
--
-- After the first boss its body breaks into three parts, offered as cards:
-- the creature's three paths (a tentacle for offence, the lantern's
-- overcharge for risk, the bell for defence, which costs a layer). The one
-- taken grafts on through the molt and locks the path. After the second
-- boss, the path's two variants (from the eel's parts; one has a cost). Each
-- creature has its own (the owner's pick). A graft counts toward its
-- family's rank: one gem, two with its variant. Their rules: graftfx.lua.
-- Every number is an Estimate.

local Grafts = {}

Grafts.LIVE = true      -- (every path built, 2026-12-02: bosses 1 and 2 offer them)
Grafts.PATHS = { "tentacle", "lantern", "bell" }

-- [creature] = { [path] = { family, art, variants = { a = {}, b = {} } } }
-- (a: no cost; b: with a cost). Their words are in lang/en.lua:
-- "graft.<creature>.<path>[.<variant>].name" and ".text" (pool.lua Pool.name
-- and Pool.text).
Grafts.BY = {
    spitfin = {
        tentacle = { family = "ACID", art = "graft_spitfin_tentacle",
            variants = {
                a = {},
                b = {},
            } },
        lantern = { family = "LIGHT", art = "graft_spitfin_lantern",
            variants = {
                a = {},
                b = {},
            } },
        bell = { family = "INK", art = "graft_spitfin_bell",
            variants = {
                a = {},
                b = {},
            } },
    },
    harpoon_eel = {
        tentacle = { family = "BLOOD", art = "graft_harpoon_eel_tentacle",
            variants = {
                a = {},
                b = {},
            } },
        lantern = { family = "LIGHT", art = "graft_harpoon_eel_lantern",
            variants = {
                a = {},
                b = {},
            } },
        bell = { family = "INK", art = "graft_harpoon_eel_bell",
            variants = {
                a = {},
                b = {},
            } },
    },
    moray = {
        tentacle = { family = "BLOOD", art = "graft_moray_tentacle",
            variants = {
                a = {},
                b = {},
            } },
        lantern = { family = "LIGHT", art = "graft_moray_lantern",
            variants = {
                a = {},
                b = {},
            } },
        bell = { family = "SHELL", art = "graft_moray_bell",
            variants = {
                a = {},
                b = {},
            } },
    },
    glass_medusa = {
        tentacle = { family = "VENOM", art = "graft_glass_medusa_tentacle",
            variants = {
                a = {},
                b = {},
            } },
        lantern = { family = "LIGHT", art = "graft_glass_medusa_lantern",
            variants = {
                a = {},
                b = {},
            } },
        bell = { family = "SHELL", art = "graft_glass_medusa_bell",
            variants = {
                a = {},
                b = {},
            } },
    },
    deepshell = {
        tentacle = { family = "ACID", art = "graft_deepshell_tentacle",
            variants = {
                a = {},
                b = {},
            } },
        lantern = { family = "LIGHT", art = "graft_deepshell_lantern",
            variants = {
                a = {},
                b = {},
            } },
        bell = { family = "SHELL", art = "graft_deepshell_bell",
            variants = {
                a = {},
                b = {},
            } },
    },
    anglerfish = {
        tentacle = { family = "SPORE", art = "graft_anglerfish_tentacle",
            variants = {
                a = {},
                b = {},
            } },
        lantern = { family = "LIGHT", art = "graft_anglerfish_lantern",
            variants = {
                a = {},
                b = {},
            } },
        bell = { family = "SHELL", art = "graft_anglerfish_bell",
            variants = {
                a = {},
                b = {},
            } },
    },
}

-- The defs as cards (pool.lua's Pool.def falls back here, for the pick
-- screen and the tooltips): id "graft:<creature>:<path>[:<a|b>]".
Grafts.DEFS = {}
for c, paths in pairs(Grafts.BY) do
    for path, p in pairs(paths) do
        local id = "graft:" .. c .. ":" .. path
        Grafts.DEFS[id] = { id = id, family = p.family, part = "GRAFT", rarity = "graft", art = p.art,
            creature = c, path = path, graft = true }
        for v, d in pairs(p.variants) do
            Grafts.DEFS[id .. ":" .. v] = { id = id .. ":" .. v, family = p.family, part = "GRAFT", rarity = "graft",
                art = p.art, creature = c, path = path, variant = v, graft = true,
                cost = (v == "b") or nil }
        end
    end
end

-- The offers after boss n (1: the three paths; 2: the path's two variants).
function Grafts.offers(state, n)
    local c = state.creatureId
    if not Grafts.BY[c] then return {} end
    if n == 1 then
        local out = {}
        for _, path in ipairs(Grafts.PATHS) do out[#out + 1] = "graft:" .. c .. ":" .. path end
        return out
    end
    local g = state.graft
    if n == 2 and g and g.path and not g.variant then
        local base = "graft:" .. c .. ":" .. g.path
        return { base .. ":a", base .. ":b" }
    end
    return {}
end

-- Take a graft card.
function Grafts.take(state, id)
    local d = Grafts.DEFS[id]
    if not d then return false end
    state.graft = state.graft or {}
    state.graft.path = d.path
    if d.variant then state.graft.variant = d.variant end
    state.graft.id = id
    return true
end

-- The run's graft: its def (the variant's when it has one), or nil.
function Grafts.current(state)
    local g = state.graft
    if not (g and g.path) then return nil end
    local base = "graft:" .. state.creatureId .. ":" .. g.path
    return Grafts.DEFS[g.variant and (base .. ":" .. g.variant) or base], g.path, g.variant
end

-- What the graft counts toward its family's rank: one gem, two with its
-- variant (the owner's pick: a path counts as one card of its family).
function Grafts.gems(state)
    local d, _, v = Grafts.current(state)
    if not d then return nil, 0 end
    return d.family, v and 2 or 1
end

return Grafts
