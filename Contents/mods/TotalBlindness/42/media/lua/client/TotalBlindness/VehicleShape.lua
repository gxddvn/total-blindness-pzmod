---A vehicle's footprint (spec v3): its real outline and heading, taken when a pulse reaches it or its sound is
---recognized; EchoPainter draws it as a wireframe.
local VehicleShape = {}

local CORNERS = { { -1, -1 }, { 1, -1 }, { 1, 1 }, { -1, 1 } }
local corner -- Vector3f reused for corners (Vector3f.new, vanilla ISRestAction.lua:218)

---The vehicle's footprint in world coordinates, taken now: its script extents (x = width, z = length) turned
---into the world by its own transform (BaseVehicle.getWorldPos, docs/game-api.md §5). Corners 1-2 are one end,
---4-3 the other.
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

return VehicleShape
