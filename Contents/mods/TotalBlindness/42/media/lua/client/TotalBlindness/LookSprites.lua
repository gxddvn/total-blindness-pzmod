---The player's own look drawn from its layers (design D11): the body by part, clothes by class, hair and beards, each
---rendered from the game's own models in every pose and facing the player's figure takes (tools/gen_looks.py, one
---texture per layer in media/ui/TotalBlindness/Look, their frames in LookFrames). A look is drawn in three passes so
---that the whole figure gets one outline: every layer's halo in white, every layer a pixel out each way in black
---(the dark gap inside the outline), then every layer in its tone, back to front. Layers rendered in five facings
---give the other three as mirror images, half a stride on. A layer's texture is loaded the first time it is asked
---for; a look is drawn only once all of its textures have loaded (ready).
local Log = require("TotalBlindness/Log")
local LinePainter = require("TotalBlindness/LinePainter")
local Projection = require("TotalBlindness/Projection")
local FigureSprites = require("TotalBlindness/FigureSprites")
local LookFrames = require("TotalBlindness/LookFrames")

local LookSprites = {}

local RENDERED_SLOT = { [1] = 1, [2] = 2, [4] = 3, [5] = 4, [6] = 5 } -- a five-facing layer's facings, in its order
local MIRROR = { [3] = 1, [7] = 5, [8] = 4 }                          -- the facings it shows as its twin's mirror image
local FIELDS = 12 -- a frame: fill x, y, w, h, feet x, y; halo x, y, w, h (half size), feet x, y (full size)
local GAP = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } -- the dark gap: each layer one pixel out each way

-- pose -> { first frame of the pose in a five-facing layer, in an eight-facing one, phases }
local poses = {}
do
    local five, eight = 0, 0
    for _, entry in ipairs(LookFrames.poses) do
        local name, phases = entry[1], entry[2]
        poses[name] = { five, eight, phases }
        five, eight = five + 5 * phases, eight + 8 * phases
    end
end

local layers = {}   -- id -> { texture, ready, tried, frames, dirs, u0, v0, uScale, vScale } once asked for
local unknown = {}  -- ids LookFrames does not have, logged once

---@return integer how many frames a pose has (a stride's for walking ones), 0 when there is no such pose
function LookSprites.phases(pose)
    local p = poses[pose]
    return p and p[3] or 0
end

---Pure: where a pose's frame for a facing (1..8) and frame number (any integer) is in a layer rendered in `dirs`
---(5 or 8) facings: the frame's index (1-based) and whether it is shown mirrored.
---@return integer|nil index, boolean flip
function LookSprites.frameIndex(dirs, pose, direction, k)
    local p = poses[pose]
    if p == nil then
        return nil, false
    end
    local phases = p[3]
    k = FigureSprites.wrap(math.floor(k or 1) - 1, phases)
    if dirs == 8 then
        return p[2] + (direction - 1) * phases + k + 1, false
    end
    local flip = false
    if MIRROR[direction] ~= nil then
        direction = MIRROR[direction]
        flip = true
        if phases > 1 then
            k = FigureSprites.wrap(k + math.floor(phases / 2), phases) -- the mirror image's other foot is forward
        end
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

local measuring
local function height()
    return measuring:getHeight()
end

local function extents()
    return measuring:getXStart(), measuring:getYStart(), measuring:getXEnd(), measuring:getYEnd()
end

-- Loads a layer's frames and asks for its texture; true once the texture has loaded.
local function prepare(layer)
    if layer.ready then
        return true
    end
    if not layer.tried then
        layer.tried = true
        layer.texture = getTexture(layer.path)
        if layer.texture == nil then
            Log.warn("look layer texture not found (" .. tostring(layer.path) .. "); the default figure is drawn")
            return false
        end
    end
    if layer.texture == nil then
        return false
    end
    -- A texture still loading has no height: wait for it. Its UV getters have no vanilla Lua caller (FigureSprites):
    -- read in pcall, and if they fail, the texture is taken as a power of two (UVs 0..1).
    measuring = layer.texture
    local hasHeight, h = pcall(height)
    local ok, xs, ys, xe, ye = pcall(extents)
    measuring = nil
    if not hasHeight or h == nil or h <= 0 then
        return false
    end
    if not ok then
        xs, ys, xe, ye = 0, 0, 1, 1
    end
    layer.u0, layer.v0 = xs, ys
    layer.uScale, layer.vScale = (xe - xs) / layer.width, (ye - ys) / layer.height
    layer.ready = true
    return true
end

local function layerFor(id)
    local layer = layers[id]
    if layer == nil then
        local entry = LookFrames.layers[id]
        if entry == nil then
            if not unknown[id] then
                unknown[id] = true
                Log.warn("look layer " .. tostring(id) .. " is not in LookFrames; it is left out")
            end
            return nil
        end
        layer = { path = entry[1], width = entry[2], height = entry[3], dirs = entry[4], frames = parse(entry[5]) }
        layers[id] = layer
    end
    return layer
end

---Whether every layer of a look ({ { id, tone }, ... }) can be drawn now; asks for the textures not yet loaded.
function LookSprites.ready(look)
    local all = true
    for i = 1, #look do
        local layer = layerFor(look[i][1])
        if layer ~= nil and not prepare(layer) then
            all = false
        end
    end
    return all
end

-- Draws a frame's fill (part 0) or halo (part 6) with the feet at (footX, footY); returns its screen box.
local function piece(layer, at, part, footX, footY, scale, flip, size, dx, dy)
    local f = layer.frames
    local x, y, w, h, ax, ay = f[at + part], f[at + part + 1], f[at + part + 2], f[at + part + 3],
        f[at + part + 4], f[at + part + 5]
    if w == nil or w <= 0 or h <= 0 then
        return nil
    end
    local width, height = w * size * scale, h * size * scale
    local left = flip and (footX - (w * size - ax) * scale) or (footX - ax * scale)
    local top = footY - ay * scale
    left, top = left + dx * scale, top + dy * scale
    local u0, u1 = layer.u0 + x * layer.uScale, layer.u0 + (x + w) * layer.uScale
    if flip then
        u0, u1 = u1, u0
    end
    LinePainter.image(layer.texture, left, top, width, height, u0, layer.v0 + y * layer.vScale, u1,
        layer.v0 + (y + h) * layer.vScale)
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
            local l, t, r, b = piece(layers[look[i][1]], at[i], 6, footX, footY, scale, flips[i], 2, 0, 0)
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

---Tests only: forget every layer.
function LookSprites._reset()
    layers, unknown = {}, {}
end

return LookSprites
