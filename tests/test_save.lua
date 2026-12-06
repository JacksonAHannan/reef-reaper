-- The profile (save.lua): parsing, payout, records and the backup.
local Save = require("save")

-- An in-memory stand-in for love.filesystem.
local function memfs(files)
    files = files or {}
    return {
        files = files,
        getInfo = function(name) return files[name] and { type = "file" } or nil end,
        read = function(name) return files[name] end,
        write = function(name, text) files[name] = text; return true end,
    }
end

local function run(t)
    t = t or {}
    return { wavesCleared = t.waves or 0, bosses = t.bosses or 0, kills = t.kills or 0,
        bestChain = t.chain or 0, time = t.time or 100, result = t.result or "dead" }
end

return {
    -- Discovery (the systems review 4.9, the owner's picks, 2026-12-02): the
    -- Collection shows a card once a run has offered it.
    ["the cards seen: a run's offers and picks, kept through a write and a load"] = function(t)
        local p = Save.defaults()
        t.ok(not Save.hasSeen(p, "spread"), "a new profile has seen nothing")
        local r = run({ waves = 3 })
        r.seen = { spread = true, skewer = true }
        r.picks = { "venom_flare" }
        Save.record(p, r, 100, "spitfin")
        for _, id in ipairs({ "spread", "skewer", "venom_flare" }) do t.ok(Save.hasSeen(p, id), id .. " seen") end
        local fs = memfs()
        Save.write(fs, p)
        local q = Save.load(fs)
        t.ok(Save.hasSeen(q, "skewer") and Save.hasSeen(q, "venom_flare"), "kept")
        t.ok(not Save.hasSeen(q, "carrion_lice"), "and nothing else")
    end,

    -- The card expansion (the owner's pick, 2026-12-02): a profile from
    -- before it keeps every family open; a new one starts with none.
    ["profiles from before the expansion's unlocks keep it all open"] = function(t)
        local Families = require("families")
        local old = Save.parse([[
version = 3
cores = 10
]])
        for _, fam in ipairs(Families.ORDER) do t.ok(old.expansion[fam], fam .. " open") end
        t.ok(next(Save.defaults().expansion) == nil, "a new profile: none open")
        local again = Save.parse(Save.serialize(Save.defaults()))
        t.ok(next(again.expansion) == nil, "and a new profile saved and loaded stays so")
    end,

    ["a card badged or found in a variant counts as seen"] = function(t)
        local q = Save.parse([[
version = 3
badge.spread = 2
variant.skewer = 2
]])
        t.ok(Save.hasSeen(q, "spread"), "badged")
        t.ok(Save.hasSeen(q, "skewer"), "found foil")
    end,

    ["a profile survives a write and a load"] = function(t)
        local p = Save.defaults()
        Save.record(p, run({ waves = 5, bosses = 1, kills = 120, chain = 22 }), 4321, "moray")
        local fs = memfs()
        t.ok(Save.write(fs, p))
        local q, from = Save.load(fs)
        t.eq(from, Save.FILE)
        t.eq(Save.serialize(q), Save.serialize(p), "identical")
        t.eq(q.creature.moray.bestWave, 5)
        t.eq(q.best.score, 4321)
    end,

    ["the payout counts waves, bosses, every 13 fish and a win"] = function(t)
        t.eq(Save.KILLS_PER_CORE, 13)
        t.eq(Save.payout(run()), 0)
        t.eq(Save.payout(run({ waves = 3, kills = 129 })), 3 * Save.CORES_PER_WAVE + 9)
        t.eq(Save.payout(run({ waves = 12, bosses = 3, kills = 650, result = "won" })),
            12 * Save.CORES_PER_WAVE + 3 * Save.CORES_PER_BOSS + 50 + Save.CORES_FOR_WIN)
    end,

    -- The endless Workshop (the owner, 2026-12-06): every Pearl x5, so a
    -- first short run buys a level or two.
    ["every Pearl the game pays is five of the old"] = function(t)
        t.eq(Save.CORES_PER_WAVE, 5 * 2); t.eq(Save.CORES_PER_BOSS, 5 * 8); t.eq(Save.CORES_FOR_WIN, 5 * 20)
        t.eq(Save.KILLS_PER_CORE * 5, 65); t.eq(Save.ENDLESS_PEARLS, 5 * 15)
        t.eq(Save.payout(run({ waves = 2, kills = 300 })), 2 * 10 + 23, "two waves of a first run: 43 Pearls")
    end,

    -- The pace table brought a winning run's waves from about 2,800 fish to
    -- about 7,200 (the lab, 2026-12-05); a Threat 0 win pays about what it did
    -- at 25 fish a Pearl (x5 since 2026-12-06).
    ["a Threat 0 win pays about what it did before the longer waves, x5"] = function(t)
        local was = 5 * (12 * 2 + 3 * 8 + math.floor(2795 / 25) + 20)            -- 5 x 179
        local now = Save.payout(run({ waves = 12, bosses = 3, kills = 7203, result = "won" }))
        t.ok(math.abs(now - was) <= 0.05 * was, "was " .. was .. ", now " .. now)
    end,

    ["a run banks its cores and counts, and reports the records it beat"] = function(t)
        local p = Save.defaults()
        local earned, beat = Save.record(p, run({ waves = 4, kills = 60, chain = 10 }), 1000, "spitfin")
        t.eq(earned, Save.payout(run({ waves = 4, kills = 60 })))
        t.eq(p.cores, earned); t.eq(p.coresEarned, earned); t.eq(p.runs, 1); t.eq(p.wins, 0)
        t.ok(beat.wave and beat.score and beat.chain and beat.kills, "all new")
        local _, beat2 = Save.record(p, run({ waves = 2, kills = 80, chain = 3 }), 500, "spitfin")
        t.ok(not beat2.wave and not beat2.score and not beat2.chain, "worse runs beat nothing")
        t.ok(beat2.kills, "but more fish is a record")
        t.eq(p.best.wave, 4); t.eq(p.runs, 2)
        t.eq(p.creature.spitfin.runs, 2); t.eq(p.creature.spitfin.bestWave, 4)
    end,

    -- Difficulty badges (the user's playtest notes, 2026-11-29): a win marks
    -- every item taken that run with its Threat, keeping the highest; a
    -- creature's badge is its creature[id].threat.
    ["a win badges every item taken with its Threat, keeping the highest"] = function(t)
        local p = Save.defaults()
        local function played(result, threat, picks)
            local r = run({ waves = 12, result = result })
            r.threat, r.picks = threat, picks
            Save.record(p, r, 0, "spitfin")
        end
        played("dead", 4, { "bitter_bile" })
        t.eq(p.badge.bitter_bile, nil, "a loss badges nothing")
        played("won", 2, { "bitter_bile", "molt_husk" })
        t.eq(p.badge.bitter_bile, 2); t.eq(p.badge.molt_husk, 2)
        played("won", 1, { "bitter_bile" })
        t.eq(p.badge.bitter_bile, 2, "a lower win keeps the higher badge")
        played("won", 3, { "molt_husk" })
        t.eq(p.badge.molt_husk, 3, "a higher one replaces it")
        played("won", 0, { "tapeworm" })
        t.eq(p.badge.tapeworm, 0, "the Sunlight Zone is a badge too")
        t.eq(p.creature.spitfin.threat, 3, "the creature's badge")
        local q = Save.parse(Save.serialize(p))
        t.eq(q.badge.molt_husk, 3); t.eq(q.badge.tapeworm, 0)
    end,

    -- Card variants found (the user's playtest notes, 2026-11-29): tracked
    -- apart from the badges, found whether the run is won or not.
    ["the card variants taken are found, won or not, and saved"] = function(t)
        local p = Save.defaults()
        local r = run({ waves = 3 })
        r.variants = { { id = "bitter_bile", variant = "foil" }, { id = "bitter_bile", variant = "negative" },
                       { id = "tapeworm", variant = "shiny" } }
        Save.record(p, r, 0, "spitfin")
        t.ok(Save.hasVariant(p, "bitter_bile", "foil")); t.ok(Save.hasVariant(p, "bitter_bile", "negative"))
        t.ok(not Save.hasVariant(p, "bitter_bile", "shiny")); t.ok(Save.hasVariant(p, "tapeworm", "shiny"))
        t.eq(p.badge.bitter_bile, nil, "a loss badges nothing; finding is apart from badges")
        local r2 = run({ waves = 1 })
        r2.variants = { { id = "bitter_bile", variant = "foil" } }
        Save.record(p, r2, 0, "spitfin")
        t.eq(p.variant.bitter_bile, Save.VARIANT_BIT.foil + Save.VARIANT_BIT.negative, "found twice is found once")
        local q = Save.parse(Save.serialize(p))
        t.ok(Save.hasVariant(q, "bitter_bile", "negative") and Save.hasVariant(q, "tapeworm", "shiny"), "saved")
    end,

    ["the fastest win is kept"] = function(t)
        local p = Save.defaults()
        local _, a = Save.record(p, run({ waves = 12, result = "won", time = 1300 }), 0)
        t.ok(a.winTime); t.eq(p.best.winTime, 1300); t.eq(p.wins, 1)
        local _, b = Save.record(p, run({ waves = 12, result = "won", time = 1400 }), 0)
        t.ok(not b.winTime); t.eq(p.best.winTime, 1300)
        Save.record(p, run({ waves = 12, result = "won", time = 1200 }), 0)
        t.eq(p.best.winTime, 1200)
    end,

    -- The owner's pick (2026-12-02): the Collection starts fresh with the
    -- card set; Pearls, milestones and creature records stay.
    ["a profile from before the card set loses its badges and variants, once"] = function(t)
        local text = "version = 2\ncores = 120\nmilestone.first_win = 1\ncreature.moray.wins = 3\n"
            .. "badge.venom_glands = 2\nvariant.venom_glands = 3\n"
        local p, valid = Save.parse(text)
        t.ok(valid)
        t.eq(p.cores, 600, "x5 (save version 7)"); t.eq(p.milestone.first_win, 1); t.eq(p.creature.moray.wins, 3)
        t.eq(p.badge.venom_glands, nil, "badges cleared")
        t.eq(p.variant.venom_glands, nil, "variants cleared")
        t.eq(p.version, Save.VERSION)
        -- saved as version 3, they are kept from then on
        p.badge.venom_glands, p.variant.venom_glands = 1, 2
        local q = Save.parse(Save.serialize(p))
        t.eq(q.badge.venom_glands, 1); t.eq(q.variant.venom_glands, 2)
    end,

    ["a damaged or hostile file never breaks the profile"] = function(t)
        local p, valid = Save.parse("version = 1\ncores = 40\ncores = banana\nruns = -3\nwins = 1e999\n"
            .. "best.wave = 6\nbest.nope = 9\nos.exit = 1\ncreature.moray.wins = 2\ncreature.x.y.z = 1\n"
            .. "garbage line\n")
        t.ok(valid)
        t.eq(p.cores, 200, "x5 (save version 7)"); t.eq(p.runs, 0, "negative skipped"); t.eq(p.wins, 0, "infinite skipped")
        t.eq(p.best.wave, 6); t.eq(p.best.nope, nil); t.eq(p.os, nil)
        t.eq(p.creature.moray.wins, 2)
        local _, ok = Save.parse("not a profile")
        t.ok(not ok)
    end,

    ["a write keeps the last good file as the backup, and a load falls back to it"] = function(t)
        local fs = memfs()
        local p = Save.defaults()
        p.cores = 10
        Save.write(fs, p)
        p.cores = 25
        Save.write(fs, p)
        t.eq(Save.parse(fs.files[Save.BACKUP]).cores, 10, "the previous file")
        fs.files[Save.FILE] = "\0\0 torn write"
        local q, from = Save.load(fs)
        t.eq(from, Save.BACKUP)
        t.eq(q.cores, 10)
        local r, none = Save.load(memfs())
        t.eq(none, nil); t.eq(r.cores, 0, "a new profile")
    end,

    ["a torn main file is not copied over a good backup"] = function(t)
        local fs = memfs()
        local p = Save.defaults()
        p.cores = 7
        Save.write(fs, p)
        Save.write(fs, p)                 -- backup now holds cores 7
        fs.files[Save.FILE] = "torn"
        p.cores = 9
        Save.write(fs, p)
        t.eq(Save.parse(fs.files[Save.BACKUP]).cores, 7, "the good backup is kept")
        t.eq(Save.parse(fs.files[Save.FILE]).cores, 9)
    end,

    ["erasing progress starts afresh, the old profile kept aside under its own name"] = function(t)
        local fs = memfs()
        local p = Save.defaults()
        p.cores = 1234
        Save.write(fs, p)
        p.cores = 1300
        Save.write(fs, p)                                  -- (the backup holds 1234)
        local fresh, kept = Save.erase(fs, "20261205-1000")
        t.eq(fresh.cores, Save.defaults().cores, "a fresh profile")
        t.eq(kept, "profile-erased-20261205-1000.txt")
        t.eq(Save.parse(fs.files[kept]).cores, 1300, "the old one kept aside")
        local loaded = Save.load(fs)
        t.eq(loaded.cores, Save.defaults().cores, "loading gives the fresh one")
        t.eq(Save.parse(fs.files[Save.BACKUP]).cores, Save.defaults().cores, "and so does the backup")
        local _, none = Save.erase(memfs(), "x")
        t.eq(none, nil, "nothing to keep: nothing kept")
    end,

    -- (2026-12-05, the owner: every profile that has already played a run
    -- opens everything; a new one meets the systems in steps.)
    ["a profile that has played a run opens every system; an unplayed one does not"] = function(t)
        local Milestones = require("milestones")
        for _, text in ipairs({ "version = 5\nruns = 1\n", "version = 2\nruns = 4\n",
                "version = 5\nseen.razor_fins = 1\n", "version = 5\ntips.shop = 1\n" }) do
            local p = Save.parse(text)
            t.eq(Milestones.closed(p), nil, text)
            for _, id in ipairs(require("tips").OPENING) do t.eq(p.tips[id], 1, id .. " counted read") end
            t.eq(Milestones.closed(Save.parse(Save.serialize(p))), nil, "kept through a save")
        end
        for _, text in ipairs({ "", "version = 5\nruns = 0\ncores = 0\n" }) do
            local p = Save.parse(text)
            t.ok(Milestones.closed(p), "never played: " .. text)
            t.eq(p.tips.tray, nil)
        end
        local new = Save.parse(Save.serialize(Save.defaults()))
        t.ok(Milestones.closed(new).tray, "a new profile saved and loaded stays in steps")
        new.runs, new.seen.razor_fins = 3, 1
        t.ok(Milestones.closed(Save.parse(Save.serialize(new))).tray, "its own later runs do not open them")
    end,

    ["how far a run got is kept, banked or left part way"] = function(t)
        local p = Save.defaults()
        Save.see(p, { reached = 9, bosses = 2 })             -- (left from the pause menu)
        Save.see(p, { reached = 3, bosses = 0 })
        local q = Save.parse(Save.serialize(p))
        t.eq(q.best.reached, 9); t.eq(q.best.bosses, 2)
        t.eq(require("milestones").closed(q).tray, nil, "the boss counts")
        t.eq(require("milestones").closed(q).routes, nil, "and wave 9")
    end,
}
