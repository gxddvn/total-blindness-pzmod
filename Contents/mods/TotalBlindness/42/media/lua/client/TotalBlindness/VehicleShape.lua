---A vehicle in the scan language (spec v2 §27, §61): its real footprint and heading, dark, with white scan lines
---across its length. Used for recognized vehicle sounds (SoundRenderer) and for vehicles in tile snapshots,
---which show only sprites while vehicles are 3D models (EcholocationRenderer).
local Log = require("TotalBlindness/Log")
local Projection = require("TotalBlindness/Projection")
local LinePainter = require("TotalBlindness/LinePainter")

local VehicleShape = {}

local CORNERS = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }
local SCAN_SPACING = 4 -- screen pixels between scan lines
local corner          -- Vector3f reused for corners (Vector3f.new, vanilla ISRestAction.lua:218)
local fillFailed = false

---The vehicle's footprint in world coordinates, taken now: its script extents (x = width, z = length) turned
---into the world by its own transform (BaseVehicle.getWorldPos, docs/game-api.md §5).
---@return table { corners = { {x, y} x4 }, z }
function VehicleShape.footprint(vehicle)
    local extents = vehicle:getScript():getExtents()
    local halfWidth, halfLength = extents:x() / 2, extents:z() / 2
    corner = corner or Vector3f.new()
    local corners = {}
    for i = 1, 4 do
        vehicle:getWorldPos(CORNERS[i][1] * halfWidth, 0, CORNERS[i][2] * halfLength, corner)
        corners[i] = { corner:x(), corner:y() }
    end
    return { corners = corners, z = vehicle:getZ() }
end

local renderer

-- The game call that may fail on its own, wrapped so pcall gets a Lua function (no closure per frame).
local function darkQuad(x1, y1, x2, y2, x3, y3, x4, y4, a)
    renderer:renderPoly(x1, y1, x2, y2, x3, y3, x4, y4, 0, 0, 0, a)
end

local function lerp(a, b, t)
    return a + (b - a) * t
end

---Draws a footprint: dark body, then scan lines and outline through LinePainter, whose frame the caller
---has begun (LinePainter.begin). The line colour is the painter's current one.
---@param proj table Projection for the player's view
---@param strength number 0..1
function VehicleShape.draw(proj, shape, strength)
    local c, z = shape.corners, shape.z
    local x1, y1 = Projection.toScreen(proj, c[1][1], c[1][2], z)
    local x2, y2 = Projection.toScreen(proj, c[2][1], c[2][2], z)
    local x3, y3 = Projection.toScreen(proj, c[3][1], c[3][2], z)
    local x4, y4 = Projection.toScreen(proj, c[4][1], c[4][2], z)
    if not fillFailed then
        renderer = getRenderer()
        local ok, err = pcall(darkQuad, x1, y1, x2, y2, x3, y3, x4, y4, 0.85 * strength)
        if not ok then
            fillFailed = true
            Log.warn("dark vehicle bodies failed and are switched off (" .. tostring(err) .. "); outlines stay")
        end
    end
    -- Corners 1-2 and 4-3 are the two ends; lines run between the sides, spaced along the length.
    local lengthPx = math.sqrt(((x4 + x3) - (x1 + x2)) ^ 2 + ((y4 + y3) - (y1 + y2)) ^ 2) / 2
    local lines = math.max(2, math.min(60, math.floor(lengthPx / SCAN_SPACING)))
    LinePainter.alpha(strength * 0.75)
    for i = 1, lines - 1 do
        local t = i / lines
        LinePainter.line(lerp(x1, x4, t), lerp(y1, y4, t), lerp(x2, x3, t), lerp(y2, y3, t))
    end
    LinePainter.alpha(strength)
    LinePainter.line(x1, y1, x2, y2)
    LinePainter.line(x2, y2, x3, y3)
    LinePainter.line(x3, y3, x4, y4)
    LinePainter.line(x4, y4, x1, y1)
end

return VehicleShape
