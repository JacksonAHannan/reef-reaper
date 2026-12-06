-- Reef Reaper -- the scaling lab's report: one self-contained page (no
-- libraries, no network) built from lab/out/*.json, at lab/out/report.html.
local R = {}

local function shardFiles(read, step)
    local n = tonumber(read(step .. ".shards") or "")
    if not n then return "[]" end
    local parts = {}
    for i = 1, n do
        local s = read(string.format("%s_%d_of_%d.json", step, i, n))
        if s then
            s = s:match("^%s*%[(.*)%]%s*$")
            if s and s:find("%S") then parts[#parts + 1] = s end
        end
    end
    return "[" .. table.concat(parts, ",") .. "]"
end

function R.write(out, read, L, order, Cards)
    local J = require("json")
    local Creatures = require("creatures")
    local names = {}
    for _, c in ipairs(order) do names[#names + 1] = { id = c, name = Creatures.name(c) } end
    local cardNames = {}
    for id in pairs(Cards.DEFS) do cardNames[id] = require("pool").name(id) end
    local settings = { seeds = L.SEEDS, waves = L.WAVES, meatEaten = L.MEAT_EATEN, buffOrder = L.BUFF_ORDER,
        cardWave = L.CARD_WAVE, synergyTier = L.SYNERGY_TIER, cards = L.CARDS, tier = L.TIER,
        pick = (type(L.PICK) == "string") and L.PICK or "listed" }
    local M = require("measure")
    settings.measure = { warmup = M.WARMUP, t = M.T, dashEvery = M.DASH_EVERY, hitEvery = M.HIT_EVERY,
        respawn = M.RESPAWN, hold = M.HOLD, holdAura = M.HOLD_AURA }
    local data = "const DATA = {"
        .. "generated:" .. J.encode(os.date("%Y-%m-%d %H:%M")) .. ","
        .. "creatures:" .. J.encode(names) .. ","
        .. "cardNames:" .. J.encode(cardNames) .. ","
        .. "settings:" .. J.encode(settings) .. ","
        .. "enemy:" .. (read("enemy.json") or "null") .. ","
        .. "buffs:" .. (read("buffs.json") or "null") .. ","
        .. "cards:" .. (read("cards.json") or "null") .. ","
        .. "ladder:" .. (read("ladder.json") or "null") .. ","
        .. "pairs:" .. shardFiles(read, "pairs") .. ","
        .. "triples:" .. shardFiles(read, "triples")
        .. "};"
    local tpl = assert(io.open(love.filesystem.getSource() .. "/report.html", "rb")):read("*a")
    local html = tpl:gsub("/%*DATA%*/", function() return data end)
    local f = assert(io.open(out .. "/report.html", "wb"))
    f:write(html)
    f:close()
    print("report: " .. out .. "/report.html")
end

return R
