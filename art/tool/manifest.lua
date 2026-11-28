-- Deterministic Lua serializer for assets/sprites/manifest.lua.

local M = {}

local PRIORITY = {
    "image", "frameW", "frameH", "pivot", "hitbox", "anims",
    "row", "frames", "durations", "loop", "headings", "names",
    "x", "y", "w", "h",
}
local RANK = {}
for i, k in ipairs(PRIORITY) do RANK[k] = i end

local function isArray(t)
    local n = #t
    for k in pairs(t) do
        if type(k) ~= "number" or k < 1 or k > n or k ~= math.floor(k) then return false end
    end
    return true
end

-- Lua keywords (5.1 plus LuaJIT's goto) cannot be bare table keys, so an
-- animation named "break" must be written as ["break"].
local RESERVED = {}
for w in ([[and break do else elseif end false for function goto if in local
    nil not or repeat return then true until while]]):gmatch("%a+") do
    RESERVED[w] = true
end

local function keyStr(k)
    if type(k) == "string" and k:match("^[%a_][%w_]*$") and not RESERVED[k] then return k end
    if type(k) == "number" then return "[" .. k .. "]" end
    return "[" .. string.format("%q", k) .. "]"
end

local function sortedKeys(t)
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b)
        local ra, rb = RANK[a] or 1000, RANK[b] or 1000
        if ra ~= rb then return ra < rb end
        return tostring(a) < tostring(b)
    end)
    return keys
end

local function scalar(v)
    local t = type(v)
    if t == "string" then return string.format("%q", v) end
    if t == "number" or t == "boolean" then return tostring(v) end
    return nil
end

local function ser(v, indent, order)
    local s = scalar(v)
    if s then return s end
    if type(v) ~= "table" then error("cannot serialize " .. type(v)) end
    local pad = string.rep("    ", indent)
    local inner = string.rep("    ", indent + 1)
    local parts, allScalar = {}, true
    if isArray(v) then
        for _, x in ipairs(v) do
            local xs = scalar(x)
            if not xs then allScalar = false end
            parts[#parts + 1] = xs or ser(x, indent + 1)
        end
    else
        for _, k in ipairs(order or sortedKeys(v)) do
            local xs = scalar(v[k])
            if not xs then allScalar = false end
            parts[#parts + 1] = keyStr(k) .. " = " .. (xs or ser(v[k], indent + 1))
        end
    end
    local oneLine = "{ " .. table.concat(parts, ", ") .. " }"
    if #parts == 0 then return "{}" end
    if allScalar and #oneLine + #pad < 110 then return oneLine end
    return "{\n" .. inner .. table.concat(parts, ",\n" .. inner) .. ",\n" .. pad .. "}"
end

-- entries: array of { name = ..., data = table } in output order.
function M.render(entries, header)
    local out = { header, "return {" }
    for _, e in ipairs(entries) do
        out[#out + 1] = "    " .. keyStr(e.name) .. " = " .. ser(e.data, 1) .. ","
    end
    out[#out + 1] = "}"
    return table.concat(out, "\n") .. "\n"
end

-- The game loads the manifest as Lua, so prove the generated text loads and
-- returns a table before anything is written.
function M.validate(text)
    local chunk, err = loadstring(text, "=manifest.lua")
    if not chunk then return false, err end
    local ok, result = pcall(chunk)
    if not ok then return false, result end
    if type(result) ~= "table" then return false, "does not return a table" end
    return true
end

M.serialize = ser
return M
