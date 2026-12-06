-- The CJK line wrapper (cjkwrap.lua). Every sample here is TEST INPUT, written
-- by a machine for its line breaks: never to ship, never a translation.
local Wrap = require("cjkwrap")

local UTF8 = "[%z\1-\127\194-\244][\128-\191]*"

-- A fixed-pitch font: a Latin character 1 wide, a CJK one 2.
local function width(s)
    local w = 0
    for ch in s:gmatch(UTF8) do
        w = w + ((Wrap.isCJK(ch) or (#ch == 3 and ch >= "\234\176\128" and ch <= "\237\158\163")) and 2 or 1)
    end
    return w
end
local font = { getWidth = function(_, s) return width(s) end }

local SAMPLES = {
    zh = "按 SPACE 键冲刺。你的攻击会使鱼中毒：每层持续6秒，最多叠加8层（造成25%额外伤害）！“深渊”在等你……",
    ja = "攻撃が当たると魚は毒を受ける。ダッシュで「リップタイド」を抜けよう！ショップは、ウェーブのあとにすぐ開きます——ずっと。",
    mixed = "Venom 毒腺：+10% 伤害（BOSS 戦では2.5倍）、半径60 px。",
}

local function chars(s)
    local out = {}
    for ch in s:gmatch(UTF8) do out[#out + 1] = ch end
    return out
end

local function squeeze(s) return (s:gsub("[ \n]", "")) end

return {
    ["no line starts or ends where it may not, at any width"] = function(t)
        for name, s in pairs(SAMPLES) do
            for limit = 14, 80 do
                local widest, lines = Wrap.getWrap(font, s, limit)
                t.eq(squeeze(table.concat(lines)), squeeze(s), name .. " " .. limit .. ": every character kept, in order")
                local most = 0
                for i, line in ipairs(lines) do
                    local c = chars(line)
                    t.ok(width(line) <= limit, name .. " " .. limit .. ": " .. line)
                    t.ok(i == 1 or not Wrap.NO_START[c[1]], name .. " " .. limit .. " starts: " .. line)
                    t.ok(i == #lines or not Wrap.NO_END[c[#c]], name .. " " .. limit .. " ends: " .. line)
                    t.ok(c[#c] ~= " ", "no trailing space")
                    most = math.max(most, width(line))
                end
                t.eq(widest, most)
            end
        end
    end,

    ["Latin words, numbers and doubled marks stay whole"] = function(t)
        for limit = 14, 60 do
            local _, lines = Wrap.getWrap(font, SAMPLES.zh, limit)
            local all = table.concat(lines, "\n")
            for _, whole in ipairs({ "SPACE", "25%", "……" }) do
                t.ok(all:find(whole, 1, true), whole .. " parted at " .. limit)
            end
            _, lines = Wrap.getWrap(font, SAMPLES.mixed, limit)
            all = table.concat(lines, "\n")
            for _, whole in ipairs({ "Venom", "+10%", "BOSS", "2.5", "60", "px" }) do
                t.ok(all:find(whole, 1, true), whole .. " parted at " .. limit)
            end
        end
    end,

    ["a full stop takes the character before it down with it"] = function(t)
        local _, lines = Wrap.getWrap(font, "毒を受ける。", 10)
        t.eq(table.concat(lines, "|"), "毒を受け|る。")
        _, lines = Wrap.getWrap(font, "あ「い」", 6)
        t.eq(table.concat(lines, "|"), "あ|「い」", "nothing ends a line with an opening bracket")
        _, lines = Wrap.getWrap(font, "あい「うえ", 6)
        t.eq(table.concat(lines, "|"), "あい|「うえ", "an opening bracket goes with what follows")
        _, lines = Wrap.getWrap(font, "リップ", 4)
        t.eq(table.concat(lines, "|"), "リッ|プ", "a small kana stays with the one before")
    end,

    ["a single space does not strand a line"] = function(t)
        local _, lines = Wrap.getWrap(font, "按 SPACE 键冲刺", 12)
        t.eq(table.concat(lines, "|"), "按 SPACE 键|冲刺")
    end,

    ["Korean breaks at its spaces"] = function(t)
        local s = "공격에 맞은 물고기는 중독됩니다."
        for limit = 12, 30 do
            local _, lines = Wrap.getWrap(font, s, limit)
            t.eq(table.concat(lines, " "), s, "at " .. limit)
        end
    end,

    ["a piece wider than the line is cut, and newlines are kept"] = function(t)
        local _, lines = Wrap.getWrap(font, "abcdefghij kl", 4)
        t.eq(table.concat(lines, "|"), "abcd|efgh|ij|kl")
        _, lines = Wrap.getWrap(font, "一二\n\n三四五", 4)
        t.eq(table.concat(lines, "|"), "一二||三四|五")
        _, lines = Wrap.getWrap(font, "毒。。。", 2)
        t.eq(squeeze(table.concat(lines)), "毒。。。", "where no cut keeps the rules, it still ends")
        local w
        w, lines = Wrap.getWrap(font, "", 10)
        t.eq(w, 0)
        t.eq(#lines, 1)
        _, lines = Wrap.getWrap(font, "毒", 0)
        t.eq(table.concat(lines, "|"), "毒")
    end,

    ["a width function serves as well as a font"] = function(t)
        local a = { Wrap.getWrap(font, SAMPLES.ja, 22) }
        local b = { Wrap.getWrap(width, SAMPLES.ja, 22) }
        t.eq(a[1], b[1])
        t.eq(table.concat(a[2], "|"), table.concat(b[2], "|"))
    end,
}
