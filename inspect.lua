-- Reef Reaper -- inspecting (the UI overhaul, phase A; the owner,
-- 2026-11-30: "What we have so far also doesn't actually tell you what buffs
-- do. What we need is the ability to hover over things or select them with
-- a controller button to inspect them and read what they do.").
--
-- What a thing does, as a tooltip: a card (its part, family, rarity, text
-- at its tier and at III, variant, what it ranks up), a stat buff (its
-- stacks and their total), a family's rank (its rules, reached or not).
-- Each info is { title, color, sub, lines = { { text, color } } }; main.lua
-- draws it (ui.drawTooltip) for whatever the mouse is over, or what a pad's
-- inspect has in focus. Pure Lua: no LOVE calls.

local Lang = require("lang")
local Pool = require("pool")
local Body = require("body")
local Families = require("families")
local StatBuffs = require("statbuffs")
local Cards = require("cards")

local Inspect = {}

local ROMAN = { "I", "II", "III" }

-- Colours as plain tables (main.lua passes its own palette in).
local C = {}
function Inspect.colors(c) for k, v in pairs(c) do C[k] = v end end

local function famColor(f) return (C.family and C.family[f]) or C.ivory end

-- A family's name as the panes show it, in capitals; and one or two of
-- them ("inspect.families": a card with a bridge, a fusion's pair).
local function famWord(f) return Lang.upper(Families.name(f)) end
local function famWords(list)
    if #list == 0 then return nil end
    if #list == 1 then return famWord(list[1]) end
    return Lang.t("inspect.families", { a = famWord(list[1]), b = famWord(list[2]) })
end

-- items (each already in words) joined by key ("{head}...{tail}").
local function joined(items, key)
    local out
    for _, s in ipairs(items) do out = out and Lang.t(key, { head = out, tail = s }) or s end
    return out
end

-- What growing card id (with variant) does to the family ranks, the card
-- out leaving its part (or nil) taking its gems with it (the owner,
-- 2026-12-05: a swap named ranks it would not reach). gains: the rules
-- reached that are not reached now; lost: those that go. Each { fam, from
-- (the count now), step, rule }.
function Inspect.rankChanges(state, id, variant, out)
    local counts = require("traits").familyCounts(state)
    local add = Families.counts({ id }, { [id] = variant })
    local gone = out and Families.counts({ out }, state.variants) or {}
    local gains, lost = {}, {}
    local function look(fam)
        local n = counts[fam] or 0
        local after = n - (gone[fam] or 0) + (add[fam] or 0)
        for _, step in ipairs(Families.RANK_STEPS) do
            local r = Families.RANKS[fam] and Families.RANKS[fam][step]
            if r and n < step and after >= step then gains[#gains + 1] = { fam = fam, from = n, step = step, rule = r }
            elseif r and n >= step and after < step then lost[#lost + 1] = { fam = fam, from = n, step = step, rule = r } end
        end
    end
    for _, fam in ipairs(Families.list(id)) do look(fam) end
    for _, fam in ipairs(Families.ORDER) do
        if gone[fam] and not add[fam] then look(fam) end
    end
    return gains, lost
end

-- A card: id at tier (taken or offered), with its variant; state for the
-- run's counts (nil outside a run).
function Inspect.card(state, id, tier, variant)
    local def = Pool.def(id)
    if not def then return nil end
    tier = math.max(1, tier or 1)
    local creature = state and state.creatureId
    local slot = Body.slot(id)
    local fams = Families.list(id)
    local famText = famWords(fams) or Lang.t("inspect.no_family")   -- (Twin Maws; "Gut" left the interface)
    local sub = Lang.t("inspect.card_sub", { part = slot and Lang.upper(Body.name(slot)) or Lang.t("inspect.passive"),
        families = famText, rarity = Lang.t("rarity." .. (def.rarity or "common")) })
    local lines = { { text = Pool.text(id, creature, tier), color = C.ivory } }
    -- Dormant under the grown shot type, or a shot type that would leave grown
    -- cards so (shots.lua): said first, under its own text.
    local Shots = state and require("shots")
    local by = Shots and Shots.dormant(state, id, tier, variant)
    if by then
        lines[#lines + 1] = { text = Lang.t("inspect.dormant_under", { name = Pool.name(by):upper() }),
            color = C.coral, dormant = true }
    end
    local sleepers = Shots and Shots.wouldSilence(state, id, variant) or {}
    if #sleepers > 0 then
        local names
        for _, c in ipairs(sleepers) do
            names = names and Lang.t("list.comma", { head = names, tail = Pool.name(c):upper() }) or Pool.name(c):upper()
        end
        lines[#lines + 1] = { text = Lang.t("inspect.replaces_spit", { names = names, count = #sleepers }),
            color = C.coral, dormant = true }
    end
    -- The card that growing this one would take off its part, or nil.
    local out = state and slot and Body.isOpen(state, slot) and Body.replaces(state, id, variant) or nil
    -- What each tier to come does, the next first (the owner, 2026-12-04: "a
    -- player needs to be able to see what an upgrade is going to do for a
    -- card before committing to the upgrade"; at I it showed only III).
    for k = tier + 1, Pool.MAX_TIER do
        lines[#lines + 1] = { text = Lang.t("inspect.at_tier", { tier = ROMAN[k], text = Pool.text(id, creature, k) }),
            color = C.dim, atTier = k }
    end
    if variant and Cards.VARIANTS[variant] then
        -- (Abyssal's own colour is near-black, on a dark panel: ivory, as the
        -- pick screen writes it. W75, the owner 2026-12-08.)
        local color = (variant == "negative") and C.ivory or (C.variant and C.variant[variant]) or C.amber
        lines[#lines + 1] = { text = Lang.t("inspect.variant", { name = Cards.variantName(variant), job = Cards.variantJob(variant) }),
            color = color }
    end
    local rule = state and not Pool.held(state, id) and Inspect.partRule(state, slot, variant, out)
    if rule then lines[#lines + 1] = { text = rule, color = C.mint or C.ivory } end
    -- A card for a part that gives health says how much (W70; health.lua PART_HP).
    local hp = require("health").PART_HP[slot or ""]
    if hp and Cards.DEFS[id] then
        lines[#lines + 1] = { text = Lang.t("inspect.part_health", { n = hp }), color = C.mint or C.ivory }
    end
    -- Its family's bonus for each such card grown (families.lua EACH: a
    -- common Venom card's chance to poison and poison damage).
    local E = Families.EACH[def.family or ""]
    if E and (def.rarity or "common") == E.rarity and Cards.DEFS[id] then
        local stings = state and StatBuffs.stinger(state)
        lines[#lines + 1] = { text = Families.each(def.family, stings and "stinger" or "text"), color = famColor(def.family) }
    end
    -- What it ranks up, for a card not yet grown, and any rank that goes
    -- with the card it takes the place of.
    if state and not Pool.held(state, id) then
        local gains, lost = Inspect.rankChanges(state, id, variant, out)
        for _, g in ipairs(gains) do
            lines[#lines + 1] = { text = Lang.t("inspect.rank_gain", { family = famWord(g.fam), from = g.from, step = g.step,
                rank = Lang.upper(Families.rankName(g.rule)), text = Families.rankText(g.rule, state.creatureId) }), color = C.amber }
        end
        if #lost > 0 then
            local names = {}
            for _, l in ipairs(lost) do
                names[#names + 1] = Lang.t("inspect.rank_lost.item", { family = famWord(l.fam), step = l.step,
                    rank = Lang.upper(Families.rankName(l.rule)) })
            end
            lines[#lines + 1] = { text = Lang.t("inspect.rank_lost", { card = Lang.upper(Pool.name(out)),
                ranks = joined(names, "inspect.rank_lost.join") }), color = C.coral }
        end
    end
    if slot and not (state and Body.isOpen(state, slot)) and state then
        lines[#lines + 1] = { text = Lang.t("inspect.part_shut", { part = Lang.upper(Body.name(slot)) }), color = C.coral,
            locked = true }
    end
    -- Its fusions (fuse.lua; the owner, 2026-12-04: "some kind of indication
    -- of which parts create fusions together"): fused, paired (and how far
    -- from III + III), or the grown card it would pair with; then, in the
    -- inspect alone (not the shop's pane), every duo its families make.
    local Fuse = require("fuse")
    if state then
        local fused = slot and state.fusions and state.fusions[slot]
        if fused and Pool.held(state, id) and (fused.a == id or fused.b == id) then
            local D = Fuse.DUOS[fused.duo]
            lines[#lines + 1] = { text = Lang.t("inspect.fused", { duo = Lang.upper(Fuse.name(fused.duo)), text = Fuse.text(fused.duo, state.creatureId) }),
                color = C.amber }
        elseif Pool.held(state, id) then
            for _, f in ipairs(Fuse.ready(state)) do
                if f.a == id or f.b == id then
                    local other = (f.a == id) and f.b or f.a
                    local ta, tb = Fuse.tiers(state, f)
                    lines[#lines + 1] = { text = Lang.t("inspect.paired", { card = Lang.upper(Pool.name(other)),
                        duo = Lang.upper(Fuse.name(f.duo)), a = ROMAN[math.min(3, ta)], b = ROMAN[math.min(3, tb)] }),
                        color = C.amber }
                end
            end
        else
            -- (One line for all of them: each its own, three partners said
            -- "once both are at III" three times over.)
            -- (A partner that this card would take the place of goes to the
            -- tray or is sold: the two fuse only if another card makes room.)
            local with, instead = {}, nil
            for _, p in ipairs(Fuse.partnersFor(state, id, variant)) do
                local name, duo = Lang.upper(Pool.name(p.partner)), Lang.upper(Fuse.name(p.duo))
                if p.out then
                    instead = Lang.t("inspect.fuse_free_first", { card = name, duo = duo })
                else with[#with + 1] = Lang.t("inspect.fuses_with.item", { card = name, duo = duo }) end
            end
            if #with > 0 then
                lines[#lines + 1] = { text = Lang.t("inspect.fuses_with", { list = joined(with, "inspect.fuses_with.join") }),
                    color = C.amber }
            end
            if instead then lines[#lines + 1] = { text = instead, color = C.amber } end
        end
    end
    -- (In a run, none for a part that can make no fusion more.)
    local makes = {}
    for _, f in ipairs((not state or Fuse.possible(state, id)) and fams or {}) do
        for _, d in ipairs(Fuse.duosOf(f)) do
            makes[#makes + 1] = Lang.t("inspect.makes.item", { family = famWord(d.with), duo = Lang.upper(Fuse.name(d.duo)) })
        end
    end
    if #makes > 0 then
        lines[#lines + 1] = { text = Lang.t("inspect.makes", { list = joined(makes, "inspect.makes.join") }), color = C.dim,
            inspectOnly = true }
    end
    return { title = (tier > 1) and Lang.t("inspect.title_tier", { name = Lang.upper(Pool.name(id)), tier = ROMAN[tier] })
            or Lang.upper(Pool.name(id)),
        color = famColor(fams[1] or "GUT"), sub = sub, lines = lines }
end

-- What growing a card in the Fins or the Maw adds by the part's own rule
-- (body.lua Body.job; the coherence audit, 2026-12-05: it showed only in the
-- part's tooltip): a dash for each Fins card; for each Maw card past the
-- first a glob, a Jaw, a bite or glow, by the creature. out: the card it
-- takes the place of, or nil. Nil for other parts.
function Inspect.partRule(state, slot, variant, out)
    if slot == "FINS" then
        return Lang.t(out and "inspect.fins_rule.swap" or "inspect.fins_rule")
    end
    if slot ~= "MAW" then return nil end
    local c = require("creatures").get(state.creatureId)
    local more = Lang.t(c.aura and "inspect.maw_more.glow" or c.jawWeapon and "inspect.maw_more.jaw"
        or c.dashBurst and "inspect.maw_more.bite" or "inspect.maw_more.glob")
    if out then return Lang.t("inspect.maw_rule.swap", { more = more }) end
    local counted = Body.grown(state, "MAW")             -- (a fused pair: both, as Body.maws)
    return Lang.t((counted >= 1) and "inspect.maw_rule.counted" or "inspect.maw_rule", { more = more })
end

-- The shop's outcome line for an offer at price, and its colour. What it
-- says is taken off the card's own lines (info): a locked part was said
-- twice.
function Inspect.outcome(state, info, id, variant, price)
    local Shop = require("shop")
    local part = Body.slot(id)
    local name = Lang.upper(Body.name(part or "MAW") or Lang.t("outcome.body"))
    local purse = state.purse or 0
    local tray, full = Shop.traySize(state) > 0, not Shop.trayFree(state)
    if purse < price then return Lang.t("outcome.need_meat", { n = price - purse }), C.coral end
    if not Body.isOpen(state, part) then
        for k = #info.lines, 1, -1 do
            if info.lines[k].locked then table.remove(info.lines, k) end
        end
        return Lang.t((not tray) and "outcome.part_shut" or full and "outcome.part_shut.full" or "outcome.part_shut.tray",
            { part = name }), C.coral
    end
    local old = Body.replaces(state, id, variant)
    if old then
        local card = Lang.upper(Pool.name(old))
        return full and Lang.t("outcome.sold", { part = name, card = card, value = Shop.sellValue(state, old) })
            or Lang.t("outcome.to_tray", { part = name, card = card }), C.amber
    end
    return Lang.t("outcome.grows", { part = name }), C.mint
end

-- A fused pair, one combined card (fuse.lua; the owner, 2026-12-04): its
-- duo's rule, then each card's own at its tier, and how it acts as one.
function Inspect.fusion(state, f)
    local Fuse = require("fuse")
    local D = Fuse.DUOS[f.duo]
    local slot = Body.slot(f.a)
    local creature = state and state.creatureId
    local lines = { { text = Fuse.text(f.duo, creature), color = C.amber } }
    for _, id in ipairs({ f.a, f.b }) do
        local t = Cards.tier(state and state.items or {}, id)
        lines[#lines + 1] = { text = Lang.t("inspect.fusion_card", { card = Lang.upper(Pool.name(id)), tier = ROMAN[t] or "",
            text = Pool.text(id, creature, math.max(1, t)) }), color = C.ivory }
        local by = state and require("shots").dormant(state, id)
        if by then
            lines[#lines + 1] = { text = Lang.t("inspect.dormant_in_fusion", { card = Pool.name(id):upper(), by = Pool.name(by):upper() }),
                color = C.coral, dormant = true }
        end
    end
    lines[#lines + 1] = { text = Lang.t("inspect.fusion_whole"), color = C.dim }
    return { title = Lang.upper(Fuse.name(f.duo)), color = famColor(D.fams[1]),
        sub = Lang.t("inspect.fusion_sub", { part = slot and Lang.upper(Body.name(slot)) or Lang.t("inspect.fusion"),
            families = famWords(D.fams) }),
        lines = lines }
end

-- A stat buff: its kind and how many the run has (n), and what it would
-- add as one more (offered).
function Inspect.stat(kind, n, offered, state)
    local S = StatBuffs.def(kind, state)
    if not S then return nil end
    n = n or 0
    local lines = { { text = Lang.t("inspect.stat_text", { text = StatBuffs.text(S) }), color = C.ivory } }
    if n > 0 then lines[#lines + 1] = { text = Lang.t("inspect.stat_have", { n = n }), color = C.mint } end
    if offered then lines[#lines + 1] = { text = Lang.t("inspect.stat_take"), color = C.dim } end
    local name = Lang.upper(StatBuffs.name(S))
    return { title = (n > 1) and Lang.t("inspect.stat_title", { name = name, n = n }) or name, color = C.mint,
        sub = Lang.t("inspect.stat_sub"), lines = lines }
end

-- A family's rank: n cards grown; its rules, reached or not.
function Inspect.rank(fam, n, inWater, creature)
    -- Its ladder: the rules reached lit, the next marked with how many more
    -- cards it needs, the rest dim (the owner, 2026-12-02: "there needs to be
    -- some way to see what the family set bonuses are").
    local lines, nextShown = {}, false
    for _, step in ipairs(Families.RANK_STEPS) do
        local r = Families.RANKS[fam] and Families.RANKS[fam][step]
        if r then
            local got = n >= step
            local words = { step = step, more = step - n, rank = Lang.upper(Families.rankName(r)), text = Families.rankText(r, creature) }
            local key, isNext = "inspect.rank.later", false
            if got then key = "inspect.rank.got"
            elseif not nextShown then key, isNext, nextShown = "inspect.rank.next", true, true end
            lines[#lines + 1] = { text = Lang.t(key, words),
                color = got and C.amber or (isNext and C.ivory or C.dim) }
        end
    end
    if #lines == 0 then lines[1] = { text = Lang.t("inspect.no_rules"), color = C.dim } end
    local E = Families.EACH[fam]                            -- (its bonus for each card grown: families.lua)
    if E then
        table.insert(lines, 1, { text = Lang.t("inspect.each", { text = Families.each(fam, "text"), note = Families.each(fam, "note") }),
            color = C.ivory })
    end
    if inWater ~= nil then                                  -- (the water: Currents; first, as the rules can fill the pane)
        -- (A family grown is never dealt rarely: pool.lua thins only the
        -- families neither in the water nor grown. The water is the run's
        -- start's: no tide brings a family in.)
        local text = Lang.t(inWater and "inspect.water.in" or (n > 0) and "inspect.water.grown" or "inspect.water.out")
        table.insert(lines, 1, { text = text, color = (inWater or n > 0) and C.mint or C.dim })
    end
    return { title = Lang.t("inspect.rank_title", { family = famWord(fam), n = n }), color = famColor(fam),
        sub = Lang.t("inspect.rank_sub"), lines = lines }
end

-- A body part: its cards, or locked.
function Inspect.part(state, slot)
    local lines = {}
    local open = Body.isOpen(state, slot)
    if not open then
        lines[1] = { text = Lang.t((slot == "HEART") and "inspect.part.after_second" or "inspect.part.after_first"),
            color = C.coral }
    else
        local occ = Body.occupants(state, slot)
        lines[1] = { text = (#occ == 0) and Lang.t("inspect.part.empty")
            or Lang.t("inspect.part.places", { n = #occ, of = Body.capacity(state, slot) }), color = C.ivory }
    end
    if Body.job(slot) then table.insert(lines, 1, { text = Body.job(slot), color = C.mint or C.ivory }) end   -- (its job)
    local Fuse = require("fuse")                                           -- (fusions)
    local f = state.fusions and state.fusions[slot]
    if f and Fuse.DUOS[f.duo] then
        lines[#lines + 1] = { text = Lang.t("inspect.part.fused", { duo = Fuse.name(f.duo), text = Fuse.text(f.duo, state.creatureId) }),
            color = C.amber or C.ivory }
    else
        local pairsHere = {}
        for _, r in ipairs(Fuse.ready(state)) do
            if r.slot == slot then pairsHere[#pairsHere + 1] = r end
        end
        if #pairsHere > 1 then                                   -- (the first at III + III fuses: fuse.lua)
            lines[#lines + 1] = { text = Lang.t("inspect.part.first_fuses"), color = C.amber or C.ivory, keep = true }
        end
        for _, r in ipairs(pairsHere) do
            local ta, tb = Fuse.tiers(state, r)                  -- (they fuse at III + III: fuse.lua)
            local words = { a = ROMAN[math.min(3, ta)], b = ROMAN[math.min(3, tb)], duo = Fuse.name(r.duo), text = Fuse.text(r.duo, state.creatureId) }
            local key = "inspect.part.fuses_once"
            if #pairsHere > 1 then
                key, words.card, words.other = "inspect.part.one_of", Pool.name(r.a), Pool.name(r.b)
            end
            lines[#lines + 1] = { text = Lang.t(key, words), color = C.amber or C.ivory }
        end
    end
    return { title = Lang.upper(Body.name(slot)), color = C.ivory, sub = Lang.t("inspect.part.sub"), lines = lines }
end

-- How the shop's panel lays an info out, so every line shows (the coherence
-- audit, 2026-12-05: at its fixed 250 px it dropped every line from the
-- first that did not fit, so most offers lost their next tier, their fusion
-- or the rank they reach). It keeps its usual height while all fits;
-- else it grows down, and the buttons then sit after what fits the usual
-- height (never lower: below it the panel lies over the tray and the
-- tides, which the mouse would take on its way down). Past its tallest the
-- lines close up, and last of all go on in a column under the offers. No
-- line is ever drawn smaller (the owner, 2026-12-05: some drew at two
-- thirds, too small to read).
--   P.lines    the info's lines, { text, color, keep } each (keep: a heading,
--              never parted from the line after it)
--   P.say      the outcome line { text, color }, or nil
--   P.head     the height of the title and sub above the lines
--   P.buttons  whether the panel has buttons
--   P.short    its usual height; P.max its tallest
--   P.side     the tallest a column beside it may be (the tray's card: the
--              panel cannot grow over the tray, so the rest goes beside), or
--              nil
--   P.below    the tallest a column under the offers may be, for what does
--              not fit the panel at its tallest, or nil; a column taller
--              than this at its usual width is measured wide
--   P.sideHead the height of either column's heading
--   P.fixed    keep the usual height (a card is carried to the tray under
--              it): what does not fit waits
--   P.measure  function(text, level, side): its height wrapped to the
--              panel (side: to the column; "wide": to the wide column under
--              the offers), with level { font = "body"|"small", gap }
-- Returns { level, h (its height), side (the column's, or nil), below
-- (true: that column is the one under the offers), wide (true: at its
-- wider width), items }: items { kind =
-- "line"|"say"|"buttons", n (the line's), y (from the top of its column),
-- side (true: in the column) }, in reading order.
Inspect.LEVELS = {
    { font = "body", gap = 4 },
    { font = "small", gap = 4 },
    { font = "small", gap = 2 },
}
Inspect.BUTTON_ROW, Inspect.FOOT, Inspect.SIDE_PAD = 40, 8, 10

local function measured(P, level)
    local H = { lines = {}, sum = 0 }
    for k, l in ipairs(P.lines) do
        H.lines[k] = P.measure(l.text, level) + level.gap
        H.sum = H.sum + H.lines[k]
    end
    H.say = P.say and (P.measure(P.say.text, level) + level.gap) or 0
    return H
end

-- The usual panel: the lines, the outcome, the buttons at its foot.
local function usual(P, level, H)
    local items, y = {}, P.head
    for k = 1, #P.lines do
        items[#items + 1] = { kind = "line", n = k, y = y }
        y = y + H.lines[k]
    end
    if P.say then items[#items + 1] = { kind = "say", y = y } end
    if P.buttons then items[#items + 1] = { kind = "buttons", y = P.short - Inspect.BUTTON_ROW } end
    return { level = level, h = P.short, items = items }
end

-- How many of the lines (the card's own always) fit the usual height with
-- the buttons' row, and whether the outcome fits there too.
local function above(P, H)
    local limit, row = P.short, P.buttons and Inspect.BUTTON_ROW or Inspect.FOOT
    local n = math.min(1, #P.lines)
    local y = P.head + (H.lines[1] or 0)
    while n < #P.lines and y + H.lines[n + 1] + H.say + row <= limit do
        n = n + 1
        y = y + H.lines[n]
    end
    while n > 1 and n < #P.lines and P.lines[n].keep do
        y = y - H.lines[n]
        n = n - 1
    end
    return n, y + H.say + row <= limit
end

-- Grown: one column, in reading order.
local function grown(P, level, H)
    local items, y = {}, P.head
    local n, sayUp = #P.lines, true
    if P.buttons then n, sayUp = above(P, H) end
    local function line(k)
        items[#items + 1] = { kind = "line", n = k, y = y }
        y = y + H.lines[k]
    end
    local function say()
        if P.say then items[#items + 1] = { kind = "say", y = y }; y = y + H.say end
    end
    for k = 1, n do line(k) end
    if sayUp then say() end
    if P.buttons then
        items[#items + 1] = { kind = "buttons", y = y }
        y = y + Inspect.BUTTON_ROW
    end
    if not sayUp then say() end
    for k = n + 1, #P.lines do line(k) end
    return { level = level, h = y + Inspect.FOOT, items = items }
end

-- The usual panel and the rest in a column beside it (under its sideHead;
-- measured at its own width).
local function beside(P, level, H)
    local n, sayUp = above(P, H)
    local items, y = {}, P.head
    local top = Inspect.SIDE_PAD + (P.sideHead or 0)
    local sy = top
    local function put(item, text)
        item.y, item.side = sy, true
        items[#items + 1] = item
        sy = sy + P.measure(text, level, true) + level.gap
    end
    for k = 1, n do
        items[#items + 1] = { kind = "line", n = k, y = y }
        y = y + H.lines[k]
    end
    if P.say then
        if sayUp then items[#items + 1] = { kind = "say", y = y }
        else put({ kind = "say" }, P.say.text) end
    end
    if P.buttons then items[#items + 1] = { kind = "buttons", y = P.short - Inspect.BUTTON_ROW } end
    for k = n + 1, #P.lines do put({ kind = "line", n = k }, P.lines[k].text) end
    return { level = level, h = P.short, items = items,
        side = (sy > top) and (sy - level.gap + Inspect.SIDE_PAD) or nil }
end

-- Grown to its tallest, the rest in a column under the offers: from the
-- first item that would pass the panel's foot (a heading with its text), all
-- that follow. The buttons sit within the usual height, so never go.
local function under(P, level, H, column)
    local out = grown(P, level, H)
    local bottom, cut, ends = P.max - Inspect.FOOT, nil, {}
    for i, it in ipairs(out.items) do
        local h = (it.kind == "line") and H.lines[it.n] - level.gap or (it.kind == "say") and H.say - level.gap
            or Inspect.BUTTON_ROW
        ends[i] = it.y + h
        if ends[i] > bottom then cut = i; break end
    end
    if not cut then return out end
    local function heading(it) return it and it.kind == "line" and P.lines[it.n].keep end
    while cut > 2 and heading(out.items[cut - 1]) do cut = cut - 1 end
    local top = Inspect.SIDE_PAD + (P.sideHead or 0)
    local sy, h = top, ends[cut - 1] or P.head
    for i = cut, #out.items do
        local it = out.items[i]
        it.y, it.side = sy, true
        sy = sy + P.measure((it.kind == "say") and P.say.text or P.lines[it.n].text, level, column) + level.gap
    end
    return { level = level, h = h + Inspect.FOOT, items = out.items, side = sy - level.gap + Inspect.SIDE_PAD, below = true }
end

-- Held to the usual height: the card's own text, then what fits, the outcome
-- kept.
local function held(P, level, H)
    local items, y = {}, P.head
    local bottom = P.short - (P.buttons and Inspect.BUTTON_ROW or Inspect.FOOT)
    for k = 1, #P.lines do
        local need = H.lines[k] + (P.lines[k].keep and H.lines[k + 1] or 0)
        if k > 1 and y + need - level.gap > bottom - H.say then break end
        items[#items + 1] = { kind = "line", n = k, y = y }
        y = y + H.lines[k]
    end
    if P.say and y + H.say - level.gap <= bottom + 6 then items[#items + 1] = { kind = "say", y = y } end
    if P.buttons then items[#items + 1] = { kind = "buttons", y = P.short - Inspect.BUTTON_ROW } end
    return { level = level, h = P.short, items = items }
end

function Inspect.layout(P)
    local row = P.buttons and Inspect.BUTTON_ROW or Inspect.FOOT
    for i = 1, 2 do
        local level = Inspect.LEVELS[i]
        local H = measured(P, level)
        if P.head + H.sum + H.say + row <= P.short then return usual(P, level, H) end
    end
    if P.fixed then
        local level = Inspect.LEVELS[2]
        return held(P, level, measured(P, level))
    end
    local out
    for _, level in ipairs(Inspect.LEVELS) do
        local H = measured(P, level)
        if P.side then
            out = beside(P, level, H)
            if (out.side or 0) <= P.side then return out end
        else
            out = grown(P, level, H)
            if out.h <= P.max then return out end
        end
    end
    if P.below and not P.side then
        for _, column in ipairs({ true, "wide" }) do           -- (the grid's width; if too tall, wider)
            for i = 2, #Inspect.LEVELS do                      -- (the lines apart, if the column allows)
                local level = Inspect.LEVELS[i]
                out = under(P, level, measured(P, level), column)
                out.wide = (column == "wide") or nil
                if (out.side or 0) <= P.below then return out end
            end
        end
    end
    return out
end

-- The plain text of an info (tests and the bot): its title, sub and lines.
function Inspect.text(info)
    if not info then return "" end
    local out = { info.title, info.sub }
    for _, l in ipairs(info.lines or {}) do out[#out + 1] = l.text end
    return table.concat(out, "\n")
end

-- The creature window's stat rows in the shop (the coherence audit's
-- declutter; the owner, 2026-12-05): those that matter to a creature,
-- whatever they read, and any other once it differs from the creature's
-- start. The rest are on the stats' inspect.
-- (By the rows' ids: ui_shop.lua SH.stats.)
Inspect.CORE_STATS = { damage = true, dash = true, chitin = true,             -- every creature's
    spit = true,                                                              -- a spitter's
    jaw_every = true, jaw_bite = true, jaw_charges = true,                    -- the Moray's
    bite = true, dash_length = true,                                          -- the Tiger's
    venom_time = true, numb = true,                                           -- the Medusa's
    shells = true, swallow = true,                                            -- the Deepshell's
    aura = true, glow_burn = true, pulse = true }                             -- the Anglerfish's

-- rows and bare (the creature's at its start): { label, value, id } each.
-- Returns the rows shown and the rest.
function Inspect.statRows(rows, bare)
    local was = {}
    for _, r in ipairs(bare or {}) do was[r[3]] = r[2] end
    local shown, rest = {}, {}
    for _, r in ipairs(rows) do
        local list = (Inspect.CORE_STATS[r[3]] or was[r[3]] ~= r[2]) and shown or rest
        list[#list + 1] = r
    end
    return shown, rest
end

-- rows cut to what the creature window holds: cells in all, one of them
-- saying how many are left out (rest, to which the cut are added). The lines
-- that matter least go first, from the end: those that are not CORE_STATS,
-- then those that are; keep (by id) stay.
function Inspect.capStats(rows, rest, cells, keep)
    if #rows + ((#rest > 0) and 1 or 0) <= cells then return rows, rest end
    local over, cut = #rows - (cells - 1), {}
    for _, core in ipairs({ false, true }) do
        for k = #rows, 1, -1 do
            local id = rows[k][3]
            if over > 0 and not cut[k] and not (keep and keep[id]) and (Inspect.CORE_STATS[id] or false) == core then
                cut[k], over = true, over - 1
            end
        end
    end
    local shown, left = {}, {}
    for k, r in ipairs(rows) do
        local list = cut[k] and left or shown
        list[#list + 1] = r
    end
    for _, r in ipairs(rest) do left[#left + 1] = r end
    return shown, left
end

-- Every stat row of creature name, for the stats' inspect.
function Inspect.allStats(rows, name)
    local lines = {}
    for _, r in ipairs(rows) do lines[#lines + 1] = { text = Lang.t("inspect.stat_row", { label = r[1], value = r[2] }), color = C.ivory } end
    return { title = Lang.t("inspect.all_stats"), color = C.mint, sub = Lang.t("inspect.all_stats.sub", { name = Lang.upper(name) }),
        lines = lines }
end

-- Card names on their faces, at full size (the owner, 2026-12-05: long ones
-- were squeezed to half their width on a seven-card shop and in the tray):
-- broken between words, and a word wider than the card in two, here.
-- (Every word of a card's or a fusion's name wider than a narrow card needs
-- its place: tests/test_layout.lua.)
-- Where a word may break is a language's own (hyphenation): English's here as
-- it always was, a language with none breaks nothing but at a space (and a
-- word wider than the card is then cut short by the card's squeeze) until its
-- translator supplies a table in BREAKS_BY_LANG, { WORD = { "FIRST-", "REST" } }
-- by the upper-case word as drawn (lang/README.md).
Inspect.BREAKS = {
    ANEMONE = { "ANEM-", "ONE" }, BARRACUDA = { "BARRA-", "CUDA" }, BLACKWATER = { "BLACK-", "WATER" },
    BLOODHOUND = { "BLOOD-", "HOUND" }, BLOODLUST = { "BLOOD-", "LUST" }, BURSTING = { "BURST-", "ING" },
    CALCIFIED = { "CALCI-", "FIED" }, CLAMSHELL = { "CLAM-", "SHELL" }, COOKIECUTTER = { "COOKIE-", "CUTTER" },
    CORDYCEPS = { "CORDY-", "CEPS" }, CORROSION = { "CORRO-", "SION" }, CORROSIVE = { "CORRO-", "SIVE" },
    CUCUMBER = { "CUCUM-", "BER" }, DIGESTIVE = { "DIGES-", "TIVE" }, DISSOLVING = { "DIS-", "SOLVING" },
    FRUITING = { "FRUIT-", "ING" }, GALVANIC = { "GAL-", "VANIC" }, GHOSTWATER = { "GHOST-", "WATER" },
    HATCHERY = { "HATCH-", "ERY" }, HYDROTHERMAL = { "HYDRO-", "THERMAL" }, JELLYFISH = { "JELLY-", "FISH" },
    LAMPREYS = { "LAM-", "PREYS" }, ["LEVIATHAN'S"] = { "LEVIA-", "THAN'S" }, LIGHTHOUSE = { "LIGHT-", "HOUSE" },
    LIGHTNING = { "LIGHT-", "NING" }, LIONFISH = { "LION-", "FISH" }, MAELSTROM = { "MAEL-", "STROM" },
    MELTDOWN = { "MELT-", "DOWN" }, MELTWATER = { "MELT-", "WATER" }, MINDSPORE = { "MIND-", "SPORE" },
    NAUTILUS = { "NAUTI-", "LUS" }, NECROTIC = { "NECRO-", "TIC" }, NEUROTOXIN = { "NEURO-", "TOXIN" },
    NUMBING = { "NUMB-", "ING" }, PESTILENCE = { "PESTI-", "LENCE" }, PHOTOPHORE = { "PHOTO-", "PHORE" },
    POUNDING = { "POUND-", "ING" }, PREDATOR = { "PREDA-", "TOR" }, ["PREDATOR'S"] = { "PREDA-", "TOR'S" },
    PUFFBALL = { "PUFF-", "BALL" }, PUFFERFISH = { "PUFFER-", "FISH" }, ["PUPPETEER'S"] = { "PUPPET-", "EER'S" },
    SERRATED = { "SER-", "RATED" }, SHRAPNEL = { "SHRAP-", "NEL" }, SLIPSTREAM = { "SLIP-", "STREAM" },
    SNUFFING = { "SNUFF-", "ING" }, SPAWNING = { "SPAWN-", "ING" }, STILLING = { "STILL-", "ING" },
    STINGING = { "STING-", "ING" }, STONEFISH = { "STONE-", "FISH" }, STREAMERS = { "STREAM-", "ERS" },
    TENDRILS = { "TEN-", "DRILS" }, THORNBACK = { "THORN-", "BACK" }, THRASHING = { "THRASH-", "ING" },
    -- (Two words in one: parted without a hyphen, which would not fit.)
    THUNDERCLAP = { "THUNDER", "CLAP" }, THUNDERHEART = { "THUNDER", "HEART" },
    UNDERTOW = { "UNDER-", "TOW" }, VENGEFUL = { "VENGE-", "FUL" },
}

local NO_BREAKS = {}
Inspect.BREAKS_BY_LANG = { en = Inspect.BREAKS }

-- The breaks of the language in play (or of code): its table, or none.
function Inspect.breaksFor(code)
    return Inspect.BREAKS_BY_LANG[code or Lang.current] or NO_BREAKS
end

-- name (upper case) in lines no wider than room; width(text) in its font.
function Inspect.nameLines(width, name, room)
    local breaks = Inspect.breaksFor()
    local lines, cur = {}, nil
    local function push()
        if cur then lines[#lines + 1] = cur; cur = nil end
    end
    local function put(piece)
        if cur and width(cur .. " " .. piece) > room then push() end
        cur = cur and (cur .. " " .. piece) or piece
    end
    for word in name:gmatch("%S+") do
        local at = (width(word) > room) and breaks[word]
        if at then
            put(at[1])
            push()
            put(at[2])
        else
            put(word)
        end
    end
    push()
    return lines
end

-- nameLines, remembered. The shop's cards ask for the same names at the same
-- room every frame, and each ask rebuilt a table of strings (4 KB of garbage a
-- frame on a full shop, QA sweep 2026-12-06). font: the key the widths come
-- from (weak: a font that goes takes its lines); tag: whatever else the widths
-- depend on, as a string kept by the caller (the language, its printing mode,
-- the text scale). The lines are read, never changed, by their callers.
local memo = setmetatable({}, { __mode = "k" })
function Inspect.nameLinesMemo(font, tag, width, name, room)
    local byTag = memo[font]
    if not byTag then byTag = {}; memo[font] = byTag end
    local byRoom = byTag[tag]
    if not byRoom then byRoom = {}; byTag[tag] = byRoom end
    local byName = byRoom[room]
    if not byName then byName = {}; byRoom[room] = byName end
    local lines = byName[name]
    if not lines then
        lines = Inspect.nameLines(width, name, room)
        byName[name] = lines
    end
    return lines
end

return Inspect
