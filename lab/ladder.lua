-- Reef Reaper -- the scaling lab's assumptions (edit these; the report
-- shows them). Everything else the lab reads from the game's own tables.

local L = {}

-- The seeds each measurement is averaged over (the synergies use the first).
L.SEEDS = { 7, 19 }

-- The waves measured (12 is the last defined; endless repeats past it).
L.WAVES = { 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12 }

-- The share of a wave's meat a run eats (fish drop meat; some is missed).
-- With the game's level curve (game.lua levelNeed) this sets the levels a run
-- has reached by each wave, and so its stat buffs. An estimate.
L.MEAT_EATEN = 0.8

-- The stat buff a level's pick takes, in turn (statbuffs.lua kinds; a
-- creature that cannot take one skips to the next). Damage first: this is
-- the damage-scaling floor.
L.BUFF_ORDER = { "sharper", "quicker", "sharper", "swifter", "sharper", "quicker" }

-- The wave each card's gain is measured at (its base: the creature with the
-- stat buffs it has by then).
L.CARD_WAVE = 6

-- The tier the two- and three-card synergies are measured at.
L.SYNERGY_TIER = 2

-- The reference build ladder: the cards a run holds by each wave, the
-- best-measured first. By wave w a run holds CARDS[w] cards, at TIER[w]
-- (an estimate of shop buys and upgrades: about one card a wave early,
-- upgrades later). PICK: "best" takes the creature's best cards by their
-- measured gain at L.CARD_WAVE (each new one the best that fits a free
-- place); or list ids per creature to chart a build of your own.
L.CARDS = { 1, 2, 3, 4, 4, 5, 6, 7, 7, 8, 9, 10 }
L.TIER  = { 1, 1, 1, 1, 2, 2, 2, 2, 2, 3, 3, 3 }
L.PICK = "best"
-- L.PICK = { spitfin = { "venom_glands", "barbed_fins", ... }, ... }

-- The pace step (lovec lab pace fit): the mid build's median wave is fitted
-- to PACE_TARGET seconds and every wave to land in PACE_BAND (the owner,
-- 2026-12-05: waves of 60-75 s), in at most PACE_ROUNDS tries, the table's
-- entries kept in PACE_MIN..PACE_MAX.
L.PACE_TARGET = 67.5
L.PACE_BAND = { 60, 75 }
L.PACE_ROUNDS = 4
L.PACE_MIN, L.PACE_MAX = 0.5, 10

-- Workshop trees for the pace step (lovec lab pace mid 6 0 run10: Threat 0): the trees the
-- incremental Workshop's model buys by runs 1, 5, 10 and 20
-- (research/workshop-incremental-model.py, 2026-12-06). sig_a and sig_b are
-- the creature's first two signature items (workshop.lua Workshop.SIGNATURE).
L.PACE_TREES = {
    run1 = { teeth = 1, chitin = 1, gut = 1 },
    run5 = { teeth = 2, chitin = 1, glands = 3, sig_a = 2, gut = 4, fins = 3 },
    run10 = { teeth = 4, chitin = 2, glands = 5, sig_a = 4, sig_b = 2, gut = 6, fins = 5, instinct = 1 },
    run20 = { teeth = 8, chitin = 2, glands = 9, sig_a = 7, sig_b = 6, gut = 10, fins = 10, nacre = 2,
        instinct = 4, molt = 1 },
}

return L
