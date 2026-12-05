-- Reef Reaper -- the fish book: the Collection's FISH tab (2026-12-04,
-- overnight on the owner's standing approval; the gap to a 1.0 release:
-- the swarm had grown to 25 kinds, many with an answer of their own).
-- Pure Lua: no LOVE calls.
--
-- Each fish: what it does, and the answer. A fish shows once a run has met
-- it (the profile's seen list, as the cards: save.lua seen.fish_<type>,
-- marked as each spawns, swarm.lua newEnemy), and a champion once fought
-- (seen.champ_<id>). Names are the game's (game.lua FISH_NAMES).

local Fishbook = {}

-- In the order they arrive in a run.
Fishbook.ORDER = {
    "drone", "diver", "plated", "sporepuff", "fry", "spineburr", "bombardier", "pulsejelly", "sniper",
    "mothership", "lanternfish", "hookfang", "pilferer", "latcher", "bellshell", "shadowfin", "torchfin",
    "brooder", "wrasse", "coiler", "chainjelly", "shieldback", "eray", "riftworm", "parasite",
}

Fishbook.TEXT = {
    drone = "Holds its place in the formation, shoots now and then, and dives at you in schools.",
    diver = "Dives often and fast, homing on you, shooting as it comes.",
    plated = "An armoured fish that never leaves its place and shoots the most. Its helm cracks as you hit it; an elder dies in a ring of bone shards.",
    sporepuff = "Bursts into three fry when it dies.",
    fry = "Swims to an empty place in the formation, or crawls at you when there is none.",
    spineburr = "A mine that drifts down and bursts into a ring of spines. Mind the ring.",
    bombardier = "Lobs a spore sac where you are; a ring marks where it lands and bursts. Step out of the ring.",
    pulsejelly = "Swells, then fires a slow ring of spokes; every other ring leaves a gap toward you.",
    sniper = "Charges a bolt at you from its place, its light growing as it aims. Adults fire two; elders a fan.",
    mothership = "Crosses the top of the water. Eat it for a big haul of meat, and sometimes a chitin shard.",
    lanternfish = "Schools behind a leader and brightens before it dives. Eat the leader and the school scatters.",
    hookfang = "Hangs over the water, locks a lane, then rushes down it. Step out of the lane.",
    pilferer = "Steals the meat lying in the water and swims off with it. Catch it and the meat comes back doubled.",
    latcher = "Dives at you and clings, slowing you, and bites a layer if left on. A dash shakes it off, bitten. Adults cling tighter; elders bite sooner.",
    bellshell = "Wards the fish around it: they take half the damage while it lives. Eat it first.",
    shadowfin = "Sinks from sight; its shadow finds you, then it strikes there. Move off the shadow.",
    torchfin = "Charges a beam that follows you, then sweeps it across where you were. Dash through it.",
    brooder = "Swells and lays fry, again and again.",
    wrasse = "Leaves its place to mend the most wounded fish near it. Eat it first.",
    coiler = "Rings you and closes in; swimming never gets out. Dash out as the ring tightens, or bite its head. Adults close faster; an elder rings you again once broken.",
    chainjelly = "Pairs drift down with a current pulsing between them. Slip through while it is dim, dash through it, or eat one end. Adults stay live longer; elders chain three, with two currents.",
    shieldback = "Turns a shell to you that spit glances off, screening the fish behind. Bite through it, or keep spitting till it cracks. Adults take longer to crack; an elder's shell turns your spit back at you.",
    eray = "Sends a line of current down the whole water. There is no gap: dash through it as it reaches you. Adults' lines run faster; elders send a second line behind the first.",
    riftworm = "Strikes up from a crack in the seabed. Move off the crack.",
    parasite = "Crawls out of a parasitic elite and homes in on you. One hit kills it.",
}

-- The champions (champions.lua), after the fish.
Fishbook.CHAMPIONS = { "bellwether", "tyrant", "greatcoiler" }

-- The profile's seen key for a fish type or a champion id.
function Fishbook.key(kind) return "fish_" .. kind end
function Fishbook.champKey(id) return "champ_" .. id end

return Fishbook
