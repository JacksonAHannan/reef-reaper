-- Reef Reaper -- the fish book: the Collection's FISH tab (2026-12-04,
-- overnight on the owner's standing approval; the gap to a 1.0 release:
-- the swarm had grown to 25 kinds, many with an answer of their own).
-- Pure Lua: no LOVE calls.
--
-- Each fish: what it does, and the answer. A fish shows once a run has met
-- it (the profile's seen list, as the cards: save.lua seen.fish_<type>,
-- marked as each spawns, swarm.lua newEnemy), and a champion once fought
-- (seen.champ_<id>). Names are the game's (game.lua Game.fishName).

local Lang = require("lang")

local Fishbook = {}

-- In the order they arrive in a run.
Fishbook.ORDER = {
    "drone", "diver", "plated", "sporepuff", "fry", "spineburr", "bombardier", "pulsejelly", "sniper",
    "mothership", "lanternfish", "hookfang", "pilferer", "latcher", "bellshell", "shadowfin", "torchfin",
    "brooder", "wrasse", "coiler", "chainjelly", "shieldback", "eray", "riftworm", "parasite",
}

-- Each fish's words: lang/en.lua "fish.<kind>.book".
function Fishbook.text(kind) return Lang.t("fish." .. kind .. ".book") end

-- The champions (champions.lua), after the fish.
Fishbook.CHAMPIONS = { "bellwether", "tyrant", "greatcoiler" }

-- The profile's seen key for a fish type or a champion id.
function Fishbook.key(kind) return "fish_" .. kind end
function Fishbook.champKey(id) return "champ_" .. id end

return Fishbook
