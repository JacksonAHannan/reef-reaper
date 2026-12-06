-- The balance bot (bot/main.lua) plays through Game's own calls. It is not
-- loaded by the tests, so a method taken out of game.lua (the unreachable
-- draftUpgrade, 2026-12-05) broke every bot run, and the QA sweep of
-- 2026-12-06 found it. This holds the bot to what Game has: every Game
-- method it calls on a game ("g:name(") and every Game field it names
-- ("Game.name") must exist.
local Game = require("game")
local S = love.filesystem.load("source.lua")()

return {
    ["the bot calls only methods and fields Game has"] = function(t)
        local text = S.read("bot/main.lua")
        local seen, missing = {}, {}
        for name in text:gmatch("[^%w_]g:([%a_][%w_]*)%(") do
            if not seen["g:" .. name] then
                seen["g:" .. name] = true
                if Game[name] == nil then missing[#missing + 1] = "g:" .. name end
            end
        end
        for name in text:gmatch("[^%w_]Game%.([%a_][%w_]*)") do
            if not seen["Game." .. name] then
                seen["Game." .. name] = true
                if Game[name] == nil then missing[#missing + 1] = "Game." .. name end
            end
        end
        table.sort(missing)
        t.eq(table.concat(missing, ", "), "", "the bot uses what game.lua no longer has")
        t.ok(next(seen) ~= nil, "the bot's calls were found")
    end,
}
