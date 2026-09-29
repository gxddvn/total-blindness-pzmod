local SpatialMemory = require("TotalBlindness/SpatialMemory")
local MemoryMap = require("TotalBlindness/MemoryMap")
local GeometryScanner = require("TotalBlindness/GeometryScanner")

local tests = {}

local function fakePlayer(index, modData)
    return {
        getPlayerNum = function() return index end,
        getModData = function() return modData end,
    }
end

local function fakeSquare(road)
    return {
        getFloor = function()
            return { getSprite = function()
                return { getName = function() return road and "blends_street_01_16" or "floors_interior_tilesandwood_01_40" end }
            end }
        end,
        getZone = function() return nil end,
    }
end

local function pulse(shapes, reached)
    return { x = 10.5, y = 10.5, z = 0, radius = 8, shapes = shapes }, reached
end

function tests.a_pulse_teaches_structure_and_roads_but_not_cars()
    local modData = {}
    local player = fakePlayer(0, modData)
    SpatialMemory.load(0, player)
    local snapshot, reached = pulse({
        { kind = GeometryScanner.WALL, dist = 1, x1 = 12, y1 = 9, x2 = 13, y2 = 9, z = 0 },
        { kind = GeometryScanner.DOOR, dist = 2, x1 = 14, y1 = 9, x2 = 14, y2 = 10, z = 0 },
        { kind = GeometryScanner.TREE, dist = 3, x = 7, y = 10, z = 0 },
        { kind = GeometryScanner.VEHICLE, dist = 3, x = 9, y = 12, z = 0 },
    }, {
        { x = 10, y = 10, z = 0, dist = 0.7, square = fakeSquare(true) },
        { x = 11, y = 10, z = 0, dist = 1.2, square = fakeSquare(false) },
    })
    SpatialMemory.learnFromPulse(player, snapshot, reached, false)
    local map = SpatialMemory.map(0)
    T.eq(map:edge(12, 9, 0, false), "wall", "wall on the north side of (12, 9)")
    T.eq(map:edge(14, 9, 0, true), "door", "door on the west side of (14, 9)")
    T.eq(map:object(7, 10, 0), "tree", "tree")
    T.eq(map:object(9, 12, 0), nil, "cars move: never remembered")
    T.truthy(map:square(MemoryMap.ROADS, 10, 10, 0) > 0, "road nearby learned")
    T.eq(map:square(MemoryMap.ROADS, 11, 10, 0), 0, "not a road")
    T.truthy(modData.TotalBlindnessMemory ~= nil, "kept in modData, so it is saved with the character")
end

function tests.automatic_and_far_observations_teach_less()
    local player = fakePlayer(1, {})
    SpatialMemory.load(1, player)
    local wallNear = { kind = GeometryScanner.WALL, dist = 0, x1 = 3, y1 = 3, x2 = 4, y2 = 3, z = 0 }
    local wallFar = { kind = GeometryScanner.WALL, dist = 8, x1 = 3, y1 = 30, x2 = 4, y2 = 30, z = 0 }
    SpatialMemory.learnFromPulse(player, pulse({ wallNear, wallFar }, {}))
    local map = SpatialMemory.map(1)
    local _, near = map:edge(3, 3, 0, false)
    local _, far = map:edge(3, 30, 0, false)
    T.truthy(far < near, "far things are learned less")
    local wallAuto = { kind = GeometryScanner.WALL, dist = 0, x1 = 3, y1 = 50, x2 = 4, y2 = 50, z = 0 }
    SpatialMemory.learnFromPulse(player, pulse({ wallAuto }, {}), {}, true)
    local _, auto = map:edge(3, 50, 0, false)
    T.truthy(auto < near, "automatic pulses teach less")
end

function tests.a_wall_the_wave_passed_through_fades_from_memory()
    local player = fakePlayer(2, {})
    SpatialMemory.load(2, player)
    local map = SpatialMemory.map(2)
    map:observeEdge(11, 10, 0, true, "wall", 0.9) -- remembered between (10, 10) and (11, 10)
    map:observeObject(11, 10, 0, "object", 0.9)   -- remembered furniture on (11, 10)
    local reached = {
        { x = 10, y = 10, z = 0, dist = 0.7, square = fakeSquare(false) },
        { x = 11, y = 10, z = 0, dist = 1.2, square = fakeSquare(false) },
    }
    SpatialMemory.learnFromPulse(player, pulse({}, reached))
    local _, wall = map:edge(11, 10, 0, true)
    local _, object = map:object(11, 10, 0)
    T.truthy(wall < 0.9, "the wave went through: weaker")
    T.truthy(object < 0.9, "no furniture where the wave passed")
end

function tests.an_unknown_saved_format_starts_empty()
    local modData = { TotalBlindnessMemory = { version = 99, chunks = { x = {} }, count = 5 } }
    local map = SpatialMemory.load(3, fakePlayer(3, modData))
    T.eq(map:count(), 0, "empty")
    T.eq(modData.TotalBlindnessMemory.version, MemoryMap.VERSION, "rewritten in the current format")
end

return tests
