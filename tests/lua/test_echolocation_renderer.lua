local LinePainter = require("TotalBlindness/LinePainter")
local EchoShapes = require("TotalBlindness/EchoShapes")
local EchoSolids = require("TotalBlindness/EchoSolids")
local EchoPainter = require("TotalBlindness/EchoPainter")
local EcholocationRenderer = require("TotalBlindness/EcholocationRenderer")

local tests = {}

local PROJ = { wx = 0, wy = 0, wz = 0, ox = 0, oy = 0, ax = 32, ay = 16, bx = -32, by = 16, cx = 0, cy = -96 }

local function start(budget)
    local draws = { n = 0 }
    getRenderer = function()
        return {
            renderlinef = function() draws.n = draws.n + 1 end,
            renderPoly = function() draws.n = draws.n + 1 end,
        }
    end
    LinePainter._reset()
    LinePainter.begin(budget or 100000)
    EchoPainter.begin(PROJ, 0.5, 0.5)
    return draws
end

-- A pulse from (0.5, 0.5): a block 2 tiles away, a zombie 3 away, a block 6 away, and a wall run along y = -1 from
-- x = -3 to x = 7, one slab per tile (the tile straight across 1.5 away, its neighbours about 1.6, then 2.1, 2.9 ...).
local function snapshot()
    local shapes = {}
    for x = -3, 6 do
        shapes[#shapes + 1] = { kind = "wall", x1 = x, y1 = -1, x2 = x + 1, y2 = -1, z = 0, dist = 1.5 }
    end
    shapes[#shapes + 1] = { kind = "object", x = 2, y = 1, z = 0, dist = 2 }
    shapes[#shapes + 1] = { kind = "object", x = 6, y = 1, z = 0, dist = 6 }
    local snap = { time = 0, x = 0.5, y = 0.5, z = 0, radius = 10, shapes = shapes, vehicles = {},
        entities = { { kind = "zombie", x = 3.5, y = 0.5, z = 0, dist = 3, fx = -1, fy = 0, pose = "walk" } } }
    snap.drawables = EchoShapes.build(snap)
    snap.solids = EchoSolids.build(snap.drawables, snap.x, snap.y)
    return snap
end

function tests.only_what_the_front_has_reached_is_drawn()
    start()
    T.eq(EcholocationRenderer._drawSnapshot(snapshot(), 2.5, 1, nil, 0), 6,
        "five wall slabs and the near block; not the zombie at 3 or the block at 6")
    start()
    T.eq(EcholocationRenderer._drawSnapshot(snapshot(), 20, 1, nil, 0), 13, "everything once the front is past it")
end

function tests.a_wall_appears_tile_by_tile_as_the_front_comes()
    start()
    T.eq(EcholocationRenderer._drawSnapshot(snapshot(), 1.6, 1, nil, 0), 3,
        "the slab straight across and its two neighbours")
end

function tests.a_sweeping_pulse_leaves_only_what_lies_beyond_its_front()
    start()
    local swept = { originX = 0.5, originY = 0.5, currentFront = 4 }
    T.eq(EcholocationRenderer._drawSnapshot(snapshot(), 20, 1, swept, 0), 4,
        "the far block and the three wall slabs beyond the new front; not the near block or the zombie")
end

function tests.the_frames_budget_stops_the_drawing()
    local draws = start(3)
    EcholocationRenderer._drawSnapshot(snapshot(), 20, 1, nil, 0)
    T.truthy(draws.n <= 3, "no more lines and quads than the frame allows")
end

function tests.the_budget_keeps_the_nearest_solids_of_a_pulse()
    local snap = snapshot()
    local reach = EchoSolids.reach(snap.solids, 60)
    T.truthy(reach < 6, "the far block does not fit a small budget")
    T.truthy(reach >= 1.5, "the nearest wall slab does")
end

return tests
