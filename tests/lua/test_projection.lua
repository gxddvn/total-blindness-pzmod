local Projection = require("TotalBlindness/Projection")

local tests = {}

-- A projection shaped like the game's: 2:1 isometric, z lifts, plus a camera offset.
local function installFakeIso()
    isoToScreenX = function(_, x, y, _) return (x - y) * 32 + 700 end
    isoToScreenY = function(_, x, y, z) return (x + y) * 16 - z * 96 + 300 end
end

function tests.matches_direct_projection_anywhere()
    installFakeIso()
    local p = Projection.update({}, 0, 100.3, 200.7, 0)
    for _, point in ipairs({ { 100, 200, 0 }, { 105.5, 190.25, 0 }, { 96, 204, 1 }, { 120, 220, 0.4 } }) do
        local sx, sy = Projection.toScreen(p, point[1], point[2], point[3])
        T.near(sx, isoToScreenX(0, point[1], point[2], point[3]), 1e-9, "x")
        T.near(sy, isoToScreenY(0, point[1], point[2], point[3]), 1e-9, "y")
    end
end

function tests.level_height_is_the_z_step()
    installFakeIso()
    local p = Projection.update({}, 0, 0, 0, 0)
    T.near(Projection.levelHeight(p), 96, 1e-9, "one level")
end

function tests.the_floor_of_a_height()
    T.eq(Projection.floorOf(0), 0, "the ground floor")
    T.eq(Projection.floorOf(0.6), 0, "half way up the stairs: still the floor below")
    T.eq(Projection.floorOf(1), 1, "the first floor")
    T.eq(Projection.floorOf(0.9995), 1, "at the top of the stairs")
    T.eq(Projection.floorOf(-1), -1, "a basement")
    T.eq(Projection.floorOf(-0.5), -1, "half way down to it")
    T.eq(Projection.floorOf(nil), 0, "unknown: the ground floor")
end

return tests
