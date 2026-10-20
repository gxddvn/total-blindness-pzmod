---Figures as the game's own models (design D10): people and zombies in black and white with an outline (white for
---people, red for zombies), frames rendered from the installed game's model, animations and clothes by
---tools/gen_figures.py into a texture per set (media/ui/TotalBlindness_Figures_person.png, _zombie.png) and
---FigureFrames, twice as fine as zoom 1 and smoothed (design D12). A frame is chosen by who it is, what they do
---(people stand, walk, run, sit, sit on the ground; zombies stand, walk, attack, crawl), which of eight ways they face
---and, walking or running, how far into the stride. It is drawn as one textured quad with its feet where the
---character stands, scaled with the zoom, in the colour set before (LinePainter.style), which darkens it as the echo
---weakens. When the textures cannot be had, callers draw their own figures instead (available).
---Textures are loaded without the game's texture compression (on by default), whose blocks smear small grey figures.
local Log = require("TotalBlindness/Log")
local LinePainter = require("TotalBlindness/LinePainter")
local Projection = require("TotalBlindness/Projection")
local FigureFrames = require("TotalBlindness/FigureFrames")

local FigureSprites = {}

FigureSprites.PERSON = "person"
FigureSprites.ZOMBIE = "zombie"

local EIGHTH = math.pi / 4

-- Each frame knows its set, so drawing it finds the set's texture.
for name, set in pairs(FigureFrames.sets) do
    for _, byDirection in pairs(set.poses) do
        for _, frames in ipairs(byDirection) do
            for _, frame in ipairs(frames) do
                frame.set = name
            end
        end
    end
end

local uncompressedFailed = false

local function sharedUncompressed(path)
    return Texture.getSharedTexture(path, 0) -- no flags: no compression, smooth filtering, no mipmaps [bytecode]
end

-- The texture at a path, uncompressed when the game lets Lua ask for that (Texture is exposed; vanilla Lua calls its
-- static getWhite, nothing calls getSharedTexture with flags), else as getTexture loads it.
local function fetch(path)
    if not uncompressedFailed and Texture ~= nil then
        local ok, texture = pcall(sharedUncompressed, path)
        if ok then
            return texture -- nil: no such file
        end
        uncompressedFailed = true
        Log.warn("loading textures uncompressed failed (" .. tostring(texture) .. "); using getTexture")
    end
    return getTexture(path)
end

local measuring
local function height()
    return measuring:getHeight()
end

local function extents()
    return measuring:getXStart(), measuring:getYStart(), measuring:getXEnd(), measuring:getYEnd()
end

---A texture to draw pieces of: { path, width, height (its pixels as generated) }; FigureSprites.loaded fills in the
---texture and how its pixels become UVs once it has loaded.
function FigureSprites.textureRecord(path, width, height)
    return { path = path, width = width, height = height }
end

---Whether a texture record can be drawn now; asks for it the first time, and logs once (`what`) when it is missing.
function FigureSprites.loaded(record, what)
    if record.ready then
        return true
    end
    if not record.tried then
        record.tried = true
        record.texture = fetch(record.path)
        if record.texture == nil then
            Log.warn(what .. " not found (" .. tostring(record.path) .. ")")
            return false
        end
    end
    if record.texture == nil then
        return false
    end
    -- A texture still loading has no height: wait for it. Its UV getters have no vanilla Lua caller: read in pcall,
    -- and if they fail, the texture is taken as a power of two (UVs 0..1).
    measuring = record.texture
    local hasHeight, h = pcall(height)
    local ok, xs, ys, xe, ye = pcall(extents)
    measuring = nil
    if not hasHeight or h == nil or h <= 0 then
        return false
    end
    if not ok then
        xs, ys, xe, ye = 0, 0, 1, 1
    end
    record.u0, record.v0 = xs, ys
    record.uScale, record.vScale = (xe - xs) / record.width, (ye - ys) / record.height
    record.ready = true
    return true
end

local records = {} -- set name -> texture record

---@return boolean whether figures can be drawn as frames now (every set's texture has loaded and quads are drawn)
function FigureSprites.available()
    local all = true
    for name, set in pairs(FigureFrames.sets) do
        records[name] = records[name] or FigureSprites.textureRecord(set.texture, set.width, set.height)
        if not FigureSprites.loaded(records[name], "figure frames (" .. name .. ")") then
            all = false
        end
    end
    return all and LinePainter.quadsEnabled()
end

---Pure: a wrapped into 0..n-1 for any integer a. Not a % n: the game's Lua (Kahlua) takes the remainder as Java
---does, a - (int)(a / b) * b, which is negative for a negative a (-1 % 8 is -1, not 7 as in Lua 5.1).
function FigureSprites.wrap(a, n)
    return a - math.floor(a / n) * n
end

---Pure: which of the eight frame directions faces (fx, fy): 1 east, 2 south-east, 3 south ... clockwise on the map
---(y points south).
function FigureSprites.direction(fx, fy)
    if fx == 0 and fy == 0 then
        return 3
    end
    return FigureSprites.wrap(math.floor(math.atan2(fy, fx) / EIGHTH + 0.5), 8) + 1
end

---Pure: the frame { x, y, w, h, ax, ay } for a set (PERSON or ZOMBIE), a pose, a direction (1..8) and a frame number
---(any integer: it wraps around the pose's frames), or nil when there is none.
function FigureSprites.frame(set, pose, direction, k)
    local poses = FigureFrames.sets[set] and FigureFrames.sets[set].poses
    local byDirection = poses and poses[pose]
    local frames = byDirection and byDirection[direction]
    if frames == nil or #frames == 0 then
        return nil
    end
    return frames[FigureSprites.wrap(math.floor(k or 1) - 1, #frames) + 1]
end

---@return integer how many frames a pose has (a stride's frames for walk and run), 0 when none
function FigureSprites.frameCount(set, pose)
    local poses = FigureFrames.sets[set] and FigureFrames.sets[set].poses
    local byDirection = poses and poses[pose]
    return byDirection and #byDirection[1] or 0
end

---Draws a frame with its feet at world (x, y, z), in the current colour (call available first).
---@return number left, number top, number right, number bottom where it went on screen
function FigureSprites.draw(proj, frame, x, y, z)
    local record = records[frame.set]
    local footX, footY = Projection.toScreen(proj, x, y, z)
    local scale = Projection.levelHeight(proj) / FigureFrames.levelPx
    local left, top = footX - frame[5] * scale, footY - frame[6] * scale
    local w, h = frame[3] * scale, frame[4] * scale
    if record == nil or not record.ready then
        return left, top, left + w, top + h
    end
    local u0, v0, uScale, vScale = record.u0, record.v0, record.uScale, record.vScale
    LinePainter.image(record.texture, left, top, w, h, u0 + frame[1] * uScale, v0 + frame[2] * vScale,
        u0 + (frame[1] + frame[3]) * uScale, v0 + (frame[2] + frame[4]) * vScale)
    return left, top, left + w, top + h
end

---Tests only: forget the textures.
function FigureSprites._reset()
    records, uncompressedFailed = {}, false
end

return FigureSprites
