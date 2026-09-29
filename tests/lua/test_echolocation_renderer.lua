local LinePainter = require("TotalBlindness/LinePainter")
local EchoShapes = require("TotalBlindness/EchoShapes")
local EchoPainter = require("TotalBlindness/EchoPainter")
local EcholocationRenderer = require("TotalBlindness/EcholocationRenderer")

local tests = {}

local PROJ = { wx = 0, wy = 0, wz = 0, ox = 0, oy = 0, ax = 32, ay = 16, bx = -32, by = 16, cx = 0, cy = -96 }

local function start(budget)
    local lines = {}
    getRenderer = function()
        return { renderlinef = function(_, _, x1, y1, x2, y2) lines[#lines + 1] = { x1, y1, x2, y2 } end }
    end
    LinePainter.begin(budget or 100000)
    EchoPainter.begin(PROJ)
    EchoPainter.color({ 1, 1, 1 })
    return lines
end

-- A pulse from (0.5, 0.5): a box 2 tiles away, a zombie about 3 away, a box 6 away, and a wall run along y = -1
-- from x = -3 to x = 7 (its nearest point 1.5 away).
local function snapshot()
    local shapes = {}
    for x = -3, 6 do
        shapes[#shapes + 1] = { kind = "wall", x1 = x, y1 = -1, x2 = x + 1, y2 = -1, z = 0, dist = 1.5 }
    end
    shapes[#shapes + 1] = { kind = "object", x = 2, y = 1, z = 0, dist = 2 }
    shapes[#shapes + 1] = { kind = "object", x = 6, y = 1, z = 0, dist = 6 }
    local snap = { x = 0.5, y = 0.5, z = 0, radius = 10, shapes = shapes, vehicles = {},
        entities = { { kind = "zombie", x = 3.5, y = 0.5, z = 0, dist = 3, fx = -1, fy = 0, pose = "walk" } } }
    snap.drawables = EchoShapes.build(snap)
    return snap
end

local function maxWorldX(lines)
    -- Screen x of a floor point is 32 * (x - y); the wall's points have y = -1 and heights only move them up.
    local most = -math.huge
    for _, l in ipairs(lines) do
        most = math.max(most, l[1], l[3])
    end
    return most
end

function tests.only_what_the_front_has_reached_is_drawn()
    start()
    local drawn = EcholocationRenderer._drawSnapshot(snapshot(), 2.5, 1, nil)
    T.eq(drawn, 2, "the wall and the near box; not the zombie at 3 or the box at 6")
    start()
    T.eq(EcholocationRenderer._drawSnapshot(snapshot(), 20, 1, nil), 4, "everything once the front is past it")
end

function tests.a_wall_appears_only_as_far_as_the_front_has_come()
    local lines = start()
    EcholocationRenderer._drawSnapshot(snapshot(), 2.5, 1, nil)
    local reached = 0.5 + math.sqrt(2.5 * 2.5 - 1.5 * 1.5) -- where the front crosses y = -1
    T.truthy(maxWorldX(lines) <= 32 * (reached + 1) + 1e-6, "nothing of the wall beyond the front")
    T.truthy(maxWorldX(lines) >= 32 * (reached + 1) - 1e-6, "but all of it up to there")
end

function tests.a_sweeping_pulse_leaves_only_what_lies_beyond_its_front()
    start()
    local swept = { originX = 0.5, originY = 0.5, currentFront = 4 }
    T.eq(EcholocationRenderer._drawSnapshot(snapshot(), 20, 1, swept), 2,
        "the far box and the part of the wall beyond the new front; not the near box or the zombie")
end

function tests.the_frames_lines_stop_the_drawing()
    local lines = start(3)
    EcholocationRenderer._drawSnapshot(snapshot(), 20, 1, nil)
    T.eq(#lines, 3, "no more lines than the frame allows")
end

return tests
