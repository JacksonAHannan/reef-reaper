-- A small Lua tokeniser for the string extractor: strings (decoded), names,
-- numbers and symbols, comments skipped. Pure Lua.

local Lexer = {}

local ESCAPE = { n = "\n", t = "\t", r = "\r", a = "\a", b = "\b", f = "\f", v = "\v",
    ["\\"] = "\\", ['"'] = '"', ["'"] = "'", ["\n"] = "\n" }

-- A quoted string starting at src[i]: its value and the index after it.
local function quoted(src, i)
    local quote = src:sub(i, i)
    local out, k, n = {}, i + 1, #src
    while k <= n do
        local c = src:sub(k, k)
        if c == quote then return table.concat(out), k + 1 end
        if c == "\\" then
            local d = src:sub(k + 1, k + 1)
            local digits = src:match("^%d%d?%d?", k + 1)
            if digits then
                out[#out + 1] = string.char(tonumber(digits) % 256)
                k = k + 1 + #digits
            elseif d == "x" then
                out[#out + 1] = string.char(tonumber(src:sub(k + 2, k + 3), 16) or 63)
                k = k + 4
            else
                out[#out + 1] = ESCAPE[d] or d
                k = k + 2
            end
        else
            out[#out + 1] = c
            k = k + 1
        end
    end
    return table.concat(out), n + 1
end

local SYMBOLS = { "...", "..", "==", "~=", "<=", ">=", "::" }

-- src's tokens: { kind = "str"|"name"|"num"|"sym", value, line }.
function Lexer.tokens(src)
    local out, i, n, line = {}, 1, #src, 1
    local function push(kind, value) out[#out + 1] = { kind = kind, value = value, line = line } end
    local function lines(a, b)
        local _, c = src:sub(a, b):gsub("\n", "")
        line = line + c
    end
    -- A long bracket at k: its text and the index after it, or nil.
    local function long(k)
        local level = src:match("^%[(=*)%[", k)
        if not level then return nil end
        local from = k + 2 + #level
        local a, b = src:find("]" .. level .. "]", from, true)
        local body = src:sub(from, (a or n + 1) - 1)
        return (body:gsub("^\r?\n", "")), (b or n) + 1
    end
    while i <= n do
        local c = src:sub(i, i)
        if c == "\n" then
            line, i = line + 1, i + 1
        elseif c:match("%s") then
            i = i + 1
        elseif src:sub(i, i + 1) == "--" then
            local _, after = long(i + 2)
            if after then
                lines(i, after - 1)
                i = after
            else
                i = src:find("\n", i, true) or n + 1
            end
        elseif c == '"' or c == "'" then
            local value, after = quoted(src, i)
            push("str", value)
            lines(i, after - 1)
            i = after
        elseif c == "[" and src:match("^%[=*%[", i) then
            local value, after = long(i)
            push("str", value)
            lines(i, after - 1)
            i = after
        elseif c:match("[%a_]") then
            local word = src:match("^[%w_]+", i)
            push("name", word)
            i = i + #word
        elseif c:match("%d") or (c == "." and src:match("^%.%d", i)) then
            local num = src:match("^[%w%.]+", i)
            push("num", num)
            i = i + #num
        else
            local sym = c
            for _, s in ipairs(SYMBOLS) do
                if src:sub(i, i + #s - 1) == s then sym = s; break end
            end
            push("sym", sym)
            i = i + #sym
        end
    end
    return out
end

return Lexer
