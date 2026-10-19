---Figures as the game's own models (design D10): people and zombies in black and white with an outline (white for
---people, red for zombies), frames rendered from the installed game's model, animations and clothes by
---tools/gen_figures.py into one texture (media/ui/TotalBlindness_Figures.png) and FigureFrames. A frame is chosen by
---who it is, what they do (people stand, walk, run, sit, sit on the ground; zombies stand, walk, attack, crawl), which
---of eight ways they face and, walking or running, how far into the stride. It is drawn as one textured quad with its
---feet where the character stands, scaled with the zoom, in the colour set before (LinePainter.style), which darkens
---it as the echo weakens. When the texture cannot be had, callers draw their own figures instead (available).
local Log = require("TotalBlindness/Log")
local LinePainter = require("TotalBlindness/LinePainter")
local Projection = require("TotalBlindness/Projection")
local FigureFrames = require("TotalBlindness/FigureFrames")

local FigureSprites = {}

FigureSprites.PERSON = "person"
FigureSprites.ZOMBIE = "zombie"

local EIGHTH = math.pi / 4

local texture = nil
local tried = false
local ready = false
-- How texture pixels become UVs: u = u0 + px * uScale (the texture's own extents, read once it has loaded).
local u0, v0, uScale, vScale = 0, 0, 1, 1

local measured
local function measure()
    return measured:getHeight(), measured:getXStart(), measured:getYStart(), measured:getXEnd(), measured:getYEnd()
end

local function prepare()
    if not tried then
        tried = true
        texture = getTexture(FigureFrames.texture)
        if texture == nil then
            Log.warn("figure frames not found (" .. tostring(FigureFrames.texture) .. "); figures are drawn by line")
            return
        end
    end
    if texture == nil then
        return
    end
    -- A texture still loading has no height: wait for it. Its UV getters have no vanilla Lua caller: read in pcall,
    -- and if they fail, the texture is taken as a power of two (UVs 0..1).
    measured = texture
    local ok, height, xs, ys, xe, ye = pcall(measure)
    measured = nil
    if ok and (height == nil or height <= 0) then
        return
    end
    if not ok then
        xs, ys, xe, ye = 0, 0, 1, 1
    end
    u0, v0 = xs, ys
    uScale, vScale = (xe - xs) / FigureFrames.width, (ye - ys) / FigureFrames.height
    ready = true
end

---@return boolean whether figures can be drawn as frames now (the texture has loaded and quads are drawn)
function FigureSprites.available()
    if not ready then
        prepare()
    end
    return ready and LinePainter.quadsEnabled()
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
    local poses = FigureFrames.sets[set]
    local byDirection = poses and poses[pose]
    local frames = byDirection and byDirection[direction]
    if frames == nil or #frames == 0 then
        return nil
    end
    return frames[FigureSprites.wrap(math.floor(k or 1) - 1, #frames) + 1]
end

---@return integer how many frames a pose has (a stride's frames for walk and run), 0 when none
function FigureSprites.frameCount(set, pose)
    local poses = FigureFrames.sets[set]
    local byDirection = poses and poses[pose]
    return byDirection and #byDirection[1] or 0
end

---Draws a frame with its feet at world (x, y, z), in the current colour.
---@return number left, number top, number right, number bottom where it went on screen
function FigureSprites.draw(proj, frame, x, y, z)
    local footX, footY = Projection.toScreen(proj, x, y, z)
    local scale = Projection.levelHeight(proj) / FigureFrames.levelPx
    local left, top = footX - frame[5] * scale, footY - frame[6] * scale
    local w, h = frame[3] * scale, frame[4] * scale
    LinePainter.image(texture, left, top, w, h, u0 + frame[1] * uScale, v0 + frame[2] * vScale,
        u0 + (frame[1] + frame[3]) * uScale, v0 + (frame[2] + frame[4]) * vScale)
    return left, top, left + w, top + h
end

---Tests only: forget the texture.
function FigureSprites._reset()
    texture, tried, ready = nil, false, false
    u0, v0, uScale, vScale = 0, 0, 1, 1
end

return FigureSprites
