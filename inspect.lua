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

-- The rank rule this family reaches next above count n, as a line.
local function nextRule(fam, n, w)
    for _, step in ipairs(Families.RANK_STEPS) do
        local r = Families.RANKS[fam] and Families.RANKS[fam][step]
        if r and n < step and n + (w or 1) >= step then
            return fam .. " " .. n .. " TO " .. step .. ": " .. r.name:upper() .. ". " .. r.text
        end
    end
    return nil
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
    local famText = (#fams > 0) and table.concat(fams, " + ") or "NO FAMILY"   -- (Twin Maws; "Gut" left the interface)
    local sub = (slot and Body.NAME[slot]:upper() or "PASSIVE") .. "  |  " .. famText .. "  |  "
        .. (def.rarity or "common"):upper()
    local lines = { { text = Pool.text(id, creature, tier), color = C.ivory } }
    if tier < Pool.MAX_TIER then
        lines[#lines + 1] = { text = "AT III: " .. Pool.text(id, creature, Pool.MAX_TIER), color = C.dim }
    end
    if variant and Cards.VARIANTS[variant] then
        local V = Cards.VARIANTS[variant]
        local job = (V.tierUp and "arrives a tier higher") or (V.doubleRank and "counts twice toward its family")
            or (V.noSlot and "grows an extra slot in its body part") or "a stronger glow"
        lines[#lines + 1] = { text = V.name .. ": +" .. math.floor((Cards.VARIANT_POWER - 1) * 100 + 0.5)
            .. "% to its effects, and it " .. job .. ".", color = C.variant and C.variant[variant] or C.amber }
    end
    -- What it ranks up, for a card not yet grown.
    if state and not Pool.held(state, id) then
        local counts = state.familyCounts or {}
        local w = (variant == "holo") and 2 or 1
        for _, f in ipairs(fams) do
            local r = nextRule(f, counts[f] or 0, w)
            if r then lines[#lines + 1] = { text = r, color = C.amber } end
        end
    end
    if slot and not (state and Body.isOpen(state, slot)) and state then
        lines[#lines + 1] = { text = "ITS PART, THE " .. Body.NAME[slot]:upper() .. ", IS NOT GROWN YET.", color = C.coral }
    end
    return { title = def.name:upper() .. ((tier > 1) and (" " .. ROMAN[tier]) or ""),
        color = famColor(fams[1] or "GUT"), sub = sub, lines = lines }
end

-- A stat buff: its kind and how many the run has (n), and what it would
-- add as one more (offered).
function Inspect.stat(kind, n, offered, state)
    local S = StatBuffs.def(kind, state)
    if not S then return nil end
    n = n or 0
    local lines = { { text = S.text .. ".", color = C.ivory } }
    if n > 0 then lines[#lines + 1] = { text = "YOU HAVE " .. n .. ": IT STACKS.", color = C.mint } end
    if offered then lines[#lines + 1] = { text = "TAKE IT TO STACK ONE MORE.", color = C.dim } end
    return { title = S.name:upper() .. ((n > 1) and (" x" .. n) or ""), color = C.mint,
        sub = "STAT BUFF  |  NO FAMILY", lines = lines }
end

-- A family's rank: n cards grown; its rules, reached or not.
function Inspect.rank(fam, n, inWater)
    -- Its ladder: the rules reached lit, the next marked with how many more
    -- cards it needs, the rest dim (the owner, 2026-12-02: "there needs to be
    -- some way to see what the family set bonuses are").
    local lines, nextShown = {}, false
    for _, step in ipairs(Families.RANK_STEPS) do
        local r = Families.RANKS[fam] and Families.RANKS[fam][step]
        if r then
            local got = n >= step
            local head
            if got then head = "* " .. step .. " "
            elseif not nextShown then head = step .. " (" .. (step - n) .. " MORE) "; nextShown = true
            else head = step .. " " end
            lines[#lines + 1] = { text = head .. r.name:upper() .. ": " .. r.text,
                color = got and C.amber or (head:find("MORE") and C.ivory or C.dim) }
        end
    end
    if #lines == 0 then lines[1] = { text = "No rules yet.", color = C.dim } end
    if inWater ~= nil then                                  -- (the water: Currents; first, as the rules can fill the pane)
        table.insert(lines, 1, { text = inWater and "IN THE WATER: the shop deals it."
            or "OUT OF THE WATER: dealt rarely, until a tide brings it.", color = inWater and C.mint or C.dim })
    end
    return { title = (Families.NAME[fam] or fam):upper() .. "  " .. n, color = famColor(fam),
        sub = "FAMILY: RULES AT 2, 4 AND 6 GEMS", lines = lines }
end

-- A body part: its cards, or locked.
function Inspect.part(state, slot)
    local lines = {}
    local open = Body.isOpen(state, slot)
    if not open then
        local when = (slot == "HEART") and "the second boss" or "the first boss"
        lines[1] = { text = "Grows after " .. when .. ".", color = C.coral }
    else
        local occ = Body.occupants(state, slot)
        lines[1] = { text = (#occ == 0) and "Empty: a card for it can grow here." or
            (#occ .. " of " .. Body.capacity(state, slot) .. " places grown."), color = C.ivory }
    end
    if Body.JOB[slot] then table.insert(lines, 1, { text = Body.JOB[slot], color = C.mint or C.ivory }) end   -- (its job)
    for fam, parts in pairs(require("traits").attuned(state)) do                -- (attuned: one gem more)
        for _, s in ipairs(parts) do
            if s == slot then
                lines[#lines + 1] = { text = "Attuned to " .. fam .. ": its cards share the family, one gem more toward its rank.", color = C.amber or C.ivory }
            end
        end
    end
    if open and #Body.occupants(state, slot) < 2 then
        lines[#lines + 1] = { text = "Two cards of one family here attune it: one gem more.", color = C.ivory }
    end
    local Fuse = require("fuse")                                           -- (fusions)
    local f = state.fusions and state.fusions[slot]
    if f and Fuse.DUOS[f.duo] then
        lines[#lines + 1] = { text = "Fused: " .. Fuse.DUOS[f.duo].name .. ". " .. Fuse.DUOS[f.duo].text, color = C.amber or C.ivory }
    else
        for _, r in ipairs(Fuse.ready(state)) do
            if r.slot == slot then
                lines[#lines + 1] = { text = "Fuses at the next molt: " .. Fuse.DUOS[r.duo].name .. ". "
                    .. Fuse.DUOS[r.duo].text, color = C.amber or C.ivory }
            end
        end
    end
    return { title = Body.NAME[slot]:upper(), color = C.ivory, sub = "BODY PART", lines = lines }
end

-- The plain text of an info (tests and the bot): its title, sub and lines.
function Inspect.text(info)
    if not info then return "" end
    local out = { info.title, info.sub }
    for _, l in ipairs(info.lines or {}) do out[#out + 1] = l.text end
    return table.concat(out, "\n")
end

return Inspect
