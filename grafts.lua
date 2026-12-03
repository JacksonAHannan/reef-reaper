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

-- [creature] = { [path] = { name, family, text, variants = { a = {...}, b = {...} } } }
-- (a: no cost; b: with a cost.)
Grafts.BY = {
    spitfin = {
        tentacle = { name = "Tentacle Tongue", family = "ACID", art = "graft_spitfin_tentacle",
            text = "Each dash flicks a tentacle from your maw at the nearest fish: 3x your damage and 2 corrode stacks.",
            variants = {
                a = { name = "Oar Tongue", text = "The tongue sweeps a wide arc instead: 3x your damage and 2 corrode stacks to every fish within 120 px." },
                b = { name = "Lure Tongue", text = "The tongue reels its fish to your maw, and your next spit at it hits 2x. Cost: 10% slower spit." },
            } },
        lantern = { name = "Lantern Glands", family = "LIGHT", art = "graft_spitfin_lantern",
            text = "Three dash bites in 3 s overcharge your spit for 3 s: twice as fast, and every glob paralyses.",
            variants = {
                a = { name = "Gulping Glands", text = "While overcharged, your dash swallows the shots near it; each loads a shell." },
                b = { name = "Rift Glands", text = "The overcharge lasts while you keep dash-biting. Cost: it needs 4 bites to start." },
            } },
        bell = { name = "Ink Bell", family = "INK", art = "graft_spitfin_bell",
            text = "An ink bell takes the next hit, inking fish within 200 px, then refills after 4 dash bites. Cost: a chitin layer (not your last).",
            variants = {
                a = { name = "Plated Ink Bell", text = "The bell takes 2 hits before it breaks; each hit inks every fish in the water." },
                b = { name = "Snapping Ink Bell", text = "Breaking, it bursts: fish within 150 px take 5x your damage. Cost: it refills after 6 bites." },
            } },
    },
    harpoon_eel = {
        tentacle = { name = "Lashing Burst", family = "BLOOD", art = "graft_harpoon_eel_tentacle",
            text = "Each dash ends in a tentacle lash 120 px ahead: your damage, and the fish it hits bleed.",
            variants = {
                a = { name = "Oar Lash", text = "The lash sweeps all round you instead: 2x your damage to every fish within 120 px, and they bleed." },
                b = { name = "Lure Harpoon", text = "Harpooned fish glow; fish within 120 px swim toward them. Cost: your dash recharges 20% slower." },
            } },
        lantern = { name = "Burst Lantern", family = "LIGHT", art = "graft_harpoon_eel_lantern",
            text = "Three dash bites in 3 s overcharge you for 3 s: your bursts are twice as wide, and they paralyse.",
            variants = {
                a = { name = "Gulping Burst", text = "While overcharged, a dash's end swallows the shots near it and spits them back at fish." },
                b = { name = "Rift Burst", text = "The overcharge lasts while you keep dash-biting. Cost: it needs 4 bites to start." },
            } },
        bell = { name = "Murk Bell", family = "INK", art = "graft_harpoon_eel_bell",
            text = "A murk bell takes the next hit and inks fish within 200 px; every 10 kills in a chain refill it. Cost: a chitin layer (not your last).",
            variants = {
                a = { name = "Plated Murk Bell", text = "It takes 2 hits, and a hit on it doesn't end your chain." },
                b = { name = "Snapping Murk Bell", text = "Breaking, it bites fish within 150 px for 5x and wounds them. Cost: it refills every 15 kills." },
            } },
    },
    moray = {
        tentacle = { name = "Stinging Jaw", family = "BLOOD", art = "graft_moray_tentacle",
            text = "The Jaw's bite makes fish bleed; a dash bite on a bleeding fish regrows a Jaw charge, once a dash.",
            variants = {
                a = { name = "Oar Jaw", text = "After striking, the Jaw swings back: it strikes the same spot again 0.3 s later." },
                b = { name = "Lure Jaw", text = "A struck spot glows 2 s and draws fish in; the next strike there strikes twice. Cost: the Jaw regrows 20% slower." },
            } },
        lantern = { name = "Lantern Jaw", family = "LIGHT", art = "graft_moray_lantern",
            text = "Three dash bites in 3 s overcharge your Jaw for 3 s: each strike's charge comes back, and its bite paralyses.",
            variants = {
                a = { name = "Gulping Jaw", text = "Overcharged strikes swallow the shots in their bite, each loading a shell." },
                b = { name = "Rift Jaw", text = "The overcharge lasts while you keep dash-biting. Cost: it needs 4 bites to start." },
            } },
        bell = { name = "Barnacle Bell", family = "SHELL", art = "graft_moray_bell",
            text = "Each dash bite grows a barnacle, up to 3; each takes a hit for you. Cost: a chitin layer (not your last).",
            variants = {
                a = { name = "Plated Barnacles", text = "Up to 4 barnacles; each one that breaks fires a ring of 6 globs." },
                b = { name = "Snapping Barnacles", text = "With 3 barnacles, your next dash bite spends them: 5x your damage within 150 px. Cost: a barnacle every 2 bites." },
            } },
    },
    glass_medusa = {
        tentacle = { name = "Long Tentacle", family = "VENOM", art = "graft_glass_medusa_tentacle",
            text = "A stinging tentacle trails you; each dash lashes it through the fish along your path: 3 poison stacks.",
            variants = {
                a = { name = "Oar Tentacle", text = "The lash sweeps all round you instead, stinging every fish within 120 px 4 stacks." },
                b = { name = "Lure Tentacle", text = "Its tip glows behind you; fish within 150 px swim to it, stung 2 stacks a second. Cost: your dash recharges 20% slower." },
            } },
        lantern = { name = "Queen's Lantern", family = "LIGHT", art = "graft_glass_medusa_lantern",
            text = "Three dash bites in 3 s overcharge you for 3 s: your stings paralyse, and fish within 50 px take 3x your damage a second.",
            variants = {
                a = { name = "Gulping Lantern", text = "While overcharged, your dash swallows the shots near it and fires them back as poison darts, 2 stacks each." },
                b = { name = "Rift Lantern", text = "The overcharge lasts while you keep dash-biting. Cost: it needs 4 bites to start." },
            } },
        bell = { name = "Second Bell", family = "SHELL", art = "graft_glass_medusa_bell",
            text = "A second glass bell takes the next hit, then regrows after 4 dash bites. Cost: a chitin layer (not your last).",
            variants = {
                a = { name = "Plated Bell", text = "It takes 2 hits, and stings every fish within 150 px when hit, 3 stacks." },
                b = { name = "Snapping Bell", text = "Breaking, it snaps on fish within 150 px: 5x your damage and 6 poison stacks. Cost: it regrows after 6 bites." },
            } },
    },
    deepshell = {
        tentacle = { name = "Shell Tentacle", family = "ACID", art = "graft_deepshell_tentacle",
            text = "Each dash lashes a tentacle along its path: the fish it passes corrode 2 stacks, and the shots it touches are swallowed.",
            variants = {
                a = { name = "Oar Tentacle", text = "The lash sweeps all round you instead: 2x your damage and 3 corrode stacks within 120 px." },
                b = { name = "Lure Tentacle", text = "The shots it swallows load a shell each. Cost: your dash recharges 20% slower." },
            } },
        lantern = { name = "Pearl Lantern", family = "LIGHT", art = "graft_deepshell_lantern",
            text = "Three dash bites in 3 s overcharge you for 3 s: a free shell each second, paralysing what it pierces.",
            variants = {
                a = { name = "Gulping Lantern", text = "While overcharged, every shot you swallow fires straight back as a shell." },
                b = { name = "Rift Lantern", text = "The overcharge lasts while you keep dash-biting. Cost: it needs 4 bites to start." },
            } },
        bell = { name = "Nacre Bell", family = "SHELL", art = "graft_deepshell_bell",
            text = "A nacre bell takes the next hit, then rebuilds from 3 shells loaded. Cost: a chitin layer (not your last).",
            variants = {
                a = { name = "Plated Nacre Bell", text = "It takes 2 hits, and each hit on it loads a shell." },
                b = { name = "Snapping Nacre Bell", text = "Breaking, it fires every loaded shell in a ring at 2x. Cost: it rebuilds from 5 shells." },
            } },
    },
    anglerfish = {
        tentacle = { name = "Spore Tentacle", family = "SPORE", art = "graft_anglerfish_tentacle",
            text = "Each dash lashes a tentacle along its path: the fish it hits are seeded, bursting into 2 spores when they die.",
            variants = {
                a = { name = "Oar Tentacle", text = "The lash sweeps all round you instead, seeding every fish within 120 px; seeded fish take 2x from your glow." },
                b = { name = "Lure Tentacle", text = "Fish within 200 px drift toward you, into your glow. Cost: 10% less glow reach." },
            } },
        lantern = { name = "Twin Lantern", family = "LIGHT", art = "graft_anglerfish_lantern",
            text = "Three dash bites in 3 s overcharge your glow for 3 s: it pulses twice as fast, and its pulses paralyse.",
            variants = {
                a = { name = "Gulping Lantern", text = "While overcharged, your glow swallows the shots inside it." },
                b = { name = "Rift Lantern", text = "The overcharge lasts while you keep dash-biting. Cost: it needs 4 bites to start." },
            } },
        bell = { name = "Lantern Bell", family = "SHELL", art = "graft_anglerfish_bell",
            text = "A bell of light takes the next hit, then relights after 4 dash bites. Cost: a chitin layer (not your last).",
            variants = {
                a = { name = "Plated Lantern Bell", text = "It takes 2 hits, and your glow is 20% wider while it's lit." },
                b = { name = "Snapping Lantern Bell", text = "Breaking, it flashes: fish in your glow take 5x a pulse, paralysed 1 s. Cost: it relights after 6 bites." },
            } },
    },
}

-- The defs as cards (pool.lua's Pool.def falls back here, for the pick
-- screen and the tooltips): id "graft:<creature>:<path>[:<a|b>]".
Grafts.DEFS = {}
for c, paths in pairs(Grafts.BY) do
    for path, p in pairs(paths) do
        local id = "graft:" .. c .. ":" .. path
        Grafts.DEFS[id] = { name = p.name, family = p.family, part = "GRAFT", rarity = "graft", art = p.art,
            text = { p.text, p.text, p.text }, creature = c, path = path, graft = true }
        for v, d in pairs(p.variants) do
            Grafts.DEFS[id .. ":" .. v] = { name = d.name, family = p.family, part = "GRAFT", rarity = "graft", art = p.art,
                text = { d.text, d.text, d.text }, creature = c, path = path, variant = v, graft = true,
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
