---The player's own look drawn from its layers (design D11): the body by part, clothes by class, hair, beards and the
---weapon in hand (D14), each rendered from the game's own models in every pose and facing the player's figure takes
---(tools/gen_looks.py: textures in media/ui/TotalBlindness/Look, a layer's own or as few as hold it, the body's parts
---sharing theirs; each frame's place in LookFrames). A look is drawn in three passes so that the whole figure gets one
---outline: every layer's halo in white, every layer a pixel out each way in black (the dark gap inside the outline),
---then every layer in its tone, back to front. Layers rendered in five facings give a stride's other three as mirror
---images, half a stride on; poses held still and swings have all eight. A layer's textures are loaded (uncompressed,
---FigureSprites.loaded) the first time it is asked for; a look is drawn only once all of its textures have loaded
---(ready). Frames are twice as fine as zoom 1 and smoothed (design D12).
local Log = require("TotalBlindness/Log")
local LinePainter = require("TotalBlindness/LinePainter")
local Projection = require("TotalBlindness/Projection")
local FigureSprites = require("TotalBlindness/FigureSprites")
local LookFrames = require("TotalBlindness/LookFrames")

local LookSprites = {}

local RENDERED_SLOT = { [1] = 1, [2] = 2, [4] = 3, [5] = 4, [6] = 5 } -- a five-facing layer's facings, in its order
local MIRROR = { [3] = 1, [7] = 5, [8] = 4 }                          -- the facings it shows as its twin's mirror image
local FIELDS = 14 -- a frame: its fill, then its halo, each: which of the layer's textures (0: none), x, y, w, h, feet
local HALO = 7    -- x, y; the halo's size at half, its feet at full size
local GAP_PX = LookFrames.levelPx / 192 -- the dark gap: each layer a screen pixel out each way at zoom 1
local GAP = { { GAP_PX, 0 }, { -GAP_PX, 0 }, { 0, GAP_PX }, { 0, -GAP_PX } }

-- pose -> { first frame of the pose in a five-facing layer, in an eight-facing one, phases, whether it is a stride }.
-- Only a stride is mirrored, half a cycle on (the other foot forward); a pose held still or a swing has all eight
-- facings in every layer, as its mirror image would put the other knee down or the weapon in the other hand.
local poses = {}
do
    local five, eight = 0, 0
    for _, entry in ipairs(LookFrames.poses) do
        local name, phases, cyclic = entry[1], entry[2], entry[3]
        if cyclic == nil then
            cyclic = phases > 1
        end
        poses[name] = { five, eight, phases, cyclic }
        five, eight = five + (cyclic and 5 or 8) * phases, eight + 8 * phases
    end
end

local layers = {}   -- id -> { textures = { texture records }, dirs, frames, ready } once asked for
local records = {}  -- texture name -> its record (FigureSprites.loaded), shared by the layers in it
local unknown = {}  -- ids LookFrames does not have, logged once

---@return integer how many frames a pose has (a stride's for walking ones), 0 when there is no such pose
function LookSprites.phases(pose)
    local p = poses[pose]
    return p and p[3] or 0
end

---Pure: where a pose's frame for a facing (1..8) and frame number (any integer) is in a layer rendered in `dirs`
---(5 or 8) facings: the frame's index (1-based) and whether it is shown mirrored (a stride, in a five-facing layer).
---@return integer|nil index, boolean flip
function LookSprites.frameIndex(dirs, pose, direction, k)
    local p = poses[pose]
    if p == nil then
        return nil, false
    end
    local phases = p[3]
    k = FigureSprites.wrap(math.floor(k or 1) - 1, phases)
    if dirs == 8 or not p[4] then
        return (dirs == 8 and p[2] or p[1]) + (direction - 1) * phases + k + 1, false
    end
    local flip = false
    if MIRROR[direction] ~= nil then
        direction = MIRROR[direction]
        flip = true
        k = FigureSprites.wrap(k + math.floor(phases / 2), phases) -- the mirror image's other foot is forward
    end
    return p[1] + (RENDERED_SLOT[direction] - 1) * phases + k + 1, flip
end

local function parse(text)
    local out = {}
    for number in string.gmatch(text, "%-?%d+") do
        out[#out + 1] = tonumber(number)
    end
    return out
end

local function leftOut(id, why)
    if not unknown[id] then
        unknown[id] = true
        Log.warn("look layer " .. tostring(id) .. " " .. why .. "; it is left out")
    end
end

local function layerFor(id)
    local layer = layers[id]
    if layer == nil then
        local entry = LookFrames.layers[id]
        if entry == nil then
            leftOut(id, "is not in LookFrames")
            return nil
        end
        local textures = {}
        for i, name in ipairs(entry[1]) do
            local t = LookFrames.textures[name]
            if t == nil then
                leftOut(id, "names a texture LookFrames does not have (" .. tostring(name) .. ")")
                return nil
            end
            records[name] = records[name] or FigureSprites.textureRecord(t[1], t[2], t[3])
            textures[i] = records[name]
        end
        layer = { textures = textures, dirs = entry[2], frames = parse(entry[3]) }
        layers[id] = layer
    end
    return layer
end

---Whether every layer of a look ({ { id, tone }, ... }) can be drawn now; asks for the textures not yet loaded.
function LookSprites.ready(look)
    local all = true
    for i = 1, #look do
        local layer = layerFor(look[i][1])
        if layer ~= nil and not layer.ready then
            local loaded = true
            for t = 1, #layer.textures do
                if not FigureSprites.loaded(layer.textures[t], "look layer texture") then
                    loaded = false
                end
            end
            layer.ready = loaded
            all = all and loaded
        end
    end
    return all
end

-- Draws a frame's fill (part 0) or halo (part HALO) with the feet at (footX, footY); returns its screen box.
local function piece(layer, at, part, footX, footY, scale, flip, size, dx, dy)
    local f = layer.frames
    local texture = layer.textures[f[at + part]]
    local x, y, w, h, ax, ay = f[at + part + 1], f[at + part + 2], f[at + part + 3], f[at + part + 4],
        f[at + part + 5], f[at + part + 6]
    if texture == nil or w == nil or w <= 0 or h <= 0 then
        return nil
    end
    local width, height = w * size * scale, h * size * scale
    local left = flip and (footX - (w * size - ax) * scale) or (footX - ax * scale)
    local top = footY - ay * scale
    left, top = left + dx * scale, top + dy * scale
    local u0, u1 = texture.u0 + x * texture.uScale, texture.u0 + (x + w) * texture.uScale
    if flip then
        u0, u1 = u1, u0
    end
    LinePainter.image(texture.texture, left, top, width, height, u0, texture.v0 + y * texture.vScale, u1,
        texture.v0 + (y + h) * texture.vScale)
    return left, top, left + width, top + height
end

---Draws a look: `look` lists { id, tone } back to front; with its feet at world (x, y, z), in `pose`, facing
---`direction` (1..8), at frame `k`. Call ready first.
---@return number|nil left, number top, number right, number bottom where the figure went on screen
function LookSprites.draw(proj, look, pose, direction, k, x, y, z)
    local footX, footY = Projection.toScreen(proj, x, y, z)
    local scale = Projection.levelHeight(proj) / LookFrames.levelPx
    local at, flips = {}, {}
    local left, top, right, bottom
    for i = 1, #look do
        local layer = layers[look[i][1]]
        if layer ~= nil and layer.ready then
            local index, flip = LookSprites.frameIndex(layer.dirs, pose, direction, k)
            if index ~= nil then
                at[i], flips[i] = (index - 1) * FIELDS + 1, flip
            end
        end
    end
    LinePainter.style(1, 1, 1, 1)
    for i = 1, #look do
        if at[i] ~= nil then
            local l, t, r, b = piece(layers[look[i][1]], at[i], HALO, footX, footY, scale, flips[i], 2, 0, 0)
            if l ~= nil then
                left, top = math.min(left or l, l), math.min(top or t, t)
                right, bottom = math.max(right or r, r), math.max(bottom or b, b)
            end
        end
    end
    LinePainter.style(0, 0, 0, 1)
    for i = 1, #look do
        if at[i] ~= nil then
            for g = 1, #GAP do
                piece(layers[look[i][1]], at[i], 0, footX, footY, scale, flips[i], 1, GAP[g][1], GAP[g][2])
            end
        end
    end
    for i = 1, #look do
        if at[i] ~= nil then
            local tone = look[i][2]
            LinePainter.style(tone, tone, tone, 1)
            piece(layers[look[i][1]], at[i], 0, footX, footY, scale, flips[i], 1, 0, 0)
        end
    end
    return left, top, right, bottom
end

---Tests only: forget every layer and texture.
function LookSprites._reset()
    layers, records, unknown = {}, {}, {}
end

return LookSprites
