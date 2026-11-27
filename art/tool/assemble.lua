-- Assembly of multi-part entities (bosses). A source lists its parts in
-- meta.layers = { { name, anims = {...}, flip = bool }, ... } (bottom first).
-- Every part animation is a full-size frame holding only that part, so the
-- engine can draw parts independently at one origin. For review and for
-- Pixelorama, each animation frame is shown in context: parts that own the
-- animation play it, the others hold their rest frame (first frame of their
-- first animation); flipped parts are mirrored around the centre column.

local Img = require("img")

local Assemble = {}

function Assemble.layers(ent)
    local spec = ent.src.meta and ent.src.meta.layers
    if not spec then return nil end
    local byName = {}
    for _, a in ipairs(ent.anims) do byName[a.name] = a end
    local layers = {}
    for _, l in ipairs(spec) do
        local owns = {}
        for _, n in ipairs(l.anims) do owns[n] = true end
        local rest = byName[l.anims[1]].frames[1]
        layers[#layers + 1] = { name = l.name, flip = l.flip, owns = owns,
            rest = l.flip and Img.flipGrid(rest) or rest }
    end
    return layers
end

-- For every animation frame: { anim, index, ms, cels = { per-layer rows } }
function Assemble.frames(ent)
    local layers = Assemble.layers(ent)
    if not layers then return nil end
    local out = {}
    for _, anim in ipairs(ent.anims) do
        for fi, rows in ipairs(anim.frames) do
            local cels = {}
            for li, l in ipairs(layers) do
                if l.owns[anim.name] then
                    cels[li] = l.flip and Img.flipGrid(rows) or rows
                else
                    cels[li] = l.rest
                end
            end
            out[#out + 1] = { anim = anim.name, index = fi,
                ms = anim.durations and anim.durations[fi] or nil, cels = cels }
        end
    end
    return out, layers
end

-- Flatten cels (bottom first) into one grid.
function Assemble.flatten(cels)
    local h, w = #cels[1], #cels[1][1]
    local out = {}
    for y = 1, h do
        local line = {}
        for x = 1, w do
            local ch = "."
            for li = 1, #cels do
                local c = cels[li][y]:sub(x, x)
                if c ~= "." then ch = c end
            end
            line[x] = ch
        end
        out[y] = table.concat(line)
    end
    return out
end

return Assemble
