local EchoFloor = require("TotalBlindness/EchoFloor")

local tests = {}

-- Squares of a pulse sent from (ox, oy), each with the distance to its centre, as GeometryScanner gives them.
local function square(x, y, ox, oy)
    local dx, dy = x + 0.5 - ox, y + 0.5 - oy
    return { x = x, y = y, z = 0, dist = math.sqrt(dx * dx + dy * dy) }
end

local function covered(runs)
    local n = 0
    for _, run in ipairs(runs) do
        n = n + run.x2 - run.x1
    end
    return n
end

function tests.squares_of_a_row_at_about_the_same_distance_are_one_quad()
    local squares = {}
    for x = 0, 5 do
        squares[#squares + 1] = square(x, 10, 2.5, 0.5) -- a row ten tiles off: distances 9.5 .. 10.0
    end
    local runs = EchoFloor.build(squares)
    T.eq(#runs, 1, "one quad")
    T.eq(runs[1].x1, 0, "from the first square")
    T.eq(runs[1].x2, 6, "to past the last")
    T.truthy(runs[1].near < runs[1].far, "with the nearest and farthest distances")
end

function tests.a_row_through_the_origin_splits_where_the_distance_changes_fast()
    local squares = {}
    for x = -4, 4 do
        squares[#squares + 1] = square(x, 0, 0.5, 0.5)
    end
    local runs = EchoFloor.build(squares)
    T.truthy(#runs > 3, "several quads")
    T.eq(covered(runs), 9, "covering every square once")
    for _, run in ipairs(runs) do
        T.truthy(run.far - run.near <= 1 + 1e-9, "each within a tile of distance")
    end
end

function tests.gaps_rows_levels_and_length_split_quads()
    local runs = EchoFloor.build({
        { x = 0, y = 0, z = 0, dist = 20 }, { x = 2, y = 0, z = 0, dist = 20 }, -- a gap
        { x = 0, y = 1, z = 0, dist = 20 },                                    -- another row
        { x = 1, y = 0, z = 1, dist = 20 },                                    -- another level
    })
    T.eq(#runs, 4, "none of these merge")
    local long = {}
    for x = 0, 19 do
        long[#long + 1] = { x = x, y = 0, z = 0, dist = 30 }
    end
    runs = EchoFloor.build(long)
    T.eq(#runs, 3, "at most eight squares a quad")
    T.eq(covered(runs), 20, "all of them covered")
end

function tests.a_very_long_range_keeps_only_the_nearest_floor()
    local squares = {}
    for x = -30, 30 do
        for y = -30, 30 do
            squares[#squares + 1] = square(x, y, 0.5, 0.5)
        end
    end
    local all = EchoFloor.build(squares)
    local kept = EchoFloor.build(squares, 100)
    T.truthy(#all > 100, "an open field of 61 by 61 squares takes more")
    T.eq(#kept, 100, "the limit")
    local farthestKept = 0
    for _, run in ipairs(kept) do
        farthestKept = math.max(farthestKept, run.far)
    end
    local nearerLeftOut = 0
    for _, run in ipairs(all) do
        if run.far < farthestKept - 1e-9 then
            nearerLeftOut = nearerLeftOut + 1
        end
    end
    T.truthy(nearerLeftOut <= 100, "none nearer than the farthest kept is left out")
end

function tests.quads_come_nearest_first_and_the_front_counts_those_it_passed()
    local squares = {}
    for x = -5, 5 do
        for y = -5, 5 do
            squares[#squares + 1] = square(x, y, 0.5, 0.5)
        end
    end
    local runs = EchoFloor.build(squares)
    for i = 2, #runs do
        T.truthy(runs[i - 1].far <= runs[i].far, "nearest first")
    end
    local within = EchoFloor.countWithin(runs, 3)
    T.truthy(within > 0 and within < #runs, "part of the floor is behind a front three tiles out")
    T.truthy(runs[within].far <= 3 and runs[within + 1].far > 3, "exactly those it passed")
    T.eq(EchoFloor.countWithin(runs, 100), #runs, "all once it has gone past")
    T.eq(EchoFloor.countWithin({}, 5), 0, "no floor")
end

function tests.the_floor_fades_out_before_the_edge_of_the_range()
    T.eq(EchoFloor.edgeFade(3, 10, 0.5, 0.98), 1, "full in the inner half")
    T.eq(EchoFloor.edgeFade(9.9, 10, 0.5, 0.98), 0, "gone at the edge")
    local middle = EchoFloor.edgeFade(7.4, 10, 0.5, 0.98)
    T.truthy(middle > 0.4 and middle < 0.6, "about half way between")
    T.truthy(EchoFloor.edgeFade(6, 10, 0.5, 0.98) > EchoFloor.edgeFade(8, 10, 0.5, 0.98), "smoothly down")
end

return tests
