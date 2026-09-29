local MemoryMap = require("TotalBlindness/MemoryMap")

local tests = {}

local function copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for k, v in pairs(value) do out[k] = copy(v) end
    return out
end

function tests.familiarity_grows_gradually_and_never_reaches_certainty()
    local map = MemoryMap.new({})
    local f = map:observeEdge(12, 7, 0, false, "wall", 0.12)
    T.near(f, 0.12, 1e-9, "one scan: a little")
    for _ = 2, 10 do f = map:observeEdge(12, 7, 0, false, "wall", 0.12) end
    T.truthy(f > 0.65 and f < 0.75, "ten scans: familiar (" .. f .. ")")
    for _ = 11, 200 do f = map:observeEdge(12, 7, 0, false, "wall", 0.12) end
    T.truthy(f < 1, "never certain")
    local kind, known = map:edge(12, 7, 0, false)
    T.eq(kind, "wall", "kind kept")
    T.near(known, f, 1e-9, "stored")
    T.eq(map:count(), 1, "one entry")
end

function tests.edges_objects_and_squares_are_separate_per_floor_and_side()
    local map = MemoryMap.new({})
    map:observeEdge(5, 5, 0, false, "door", 0.5)
    map:observeEdge(5, 5, 0, true, "window", 0.5)
    map:observeEdge(5, 5, 1, false, "wall", 0.5)
    map:observeObject(5, 5, 0, "stairs", 0.5)
    map:observeSquare(MemoryMap.ROUTES, 5, 5, 0, 0.5)
    T.eq(map:edge(5, 5, 0, false), "door", "north side")
    T.eq(map:edge(5, 5, 0, true), "window", "west side")
    T.eq(map:edge(5, 5, 1, false), "wall", "upper floor")
    T.eq(map:object(5, 5, 0), "stairs", "object")
    T.near(map:square(MemoryMap.ROUTES, 5, 5, 0), 0.5, 1e-9, "route")
    T.eq(map:square(MemoryMap.ROADS, 5, 5, 0), 0, "not a road")
    T.eq(map:count(), 5, "five entries")
end

function tests.contradictions_weaken_then_forget()
    local map = MemoryMap.new({})
    map:observeEdge(20, 20, 0, true, "wall", 0.9)
    T.truthy(map:contradictEdge(20, 20, 0, true, 0.6), "there was one")
    local _, f = map:edge(20, 20, 0, true)
    T.near(f, 0.54, 1e-9, "weakened")
    for _ = 1, 10 do map:contradictEdge(20, 20, 0, true, 0.6) end
    T.eq(map:edge(20, 20, 0, true), nil, "forgotten")
    T.eq(map:count(), 0, "count follows")
    T.eq(map:contradictEdge(20, 20, 0, true, 0.6), false, "nothing left to contradict")
end

function tests.memory_survives_a_save_and_load_as_a_plain_table()
    local data = {}
    local map = MemoryMap.new(data)
    map:observeEdge(31, 44, 0, false, "fence", 0.3)
    map:observeSquare(MemoryMap.ROADS, 31, 44, 0, 0.2)
    local loaded = MemoryMap.new(copy(data))
    T.eq(loaded:edge(31, 44, 0, false), "fence", "edge back")
    T.near(loaded:square(MemoryMap.ROADS, 31, 44, 0), 0.2, 1e-9, "road back")
    T.eq(loaded:count(), 2, "count back")
    T.eq(data.version, MemoryMap.VERSION, "versioned")
end

function tests.pruning_keeps_the_most_familiar()
    local map = MemoryMap.new({})
    for i = 1, 10 do map:observeSquare(MemoryMap.ROUTES, i, 0, 0, i / 20) end
    T.eq(map:prune(4), 6, "six forgotten")
    T.eq(map:count(), 4, "four kept")
    T.eq(map:square(MemoryMap.ROUTES, 1, 0, 0), 0, "the faintest went")
    T.near(map:square(MemoryMap.ROUTES, 10, 0, 0), 0.5, 1e-9, "the strongest stayed")
end

function tests.a_straight_wall_becomes_one_line_and_kinds_split_it()
    local map = MemoryMap.new({})
    for x = 21, 25 do map:observeEdge(x, 23, 0, false, "wall", 0.8) end
    map:observeEdge(26, 23, 0, false, "door", 0.8)
    map:observeEdge(27, 23, 0, false, "wall", 0.1) -- too faint to draw
    local drawing = map:drawing(2, 2, 0, 0.18)
    T.eq(#drawing.edges, 2, "one wall line and one door")
    local wall = drawing.edges[1][6] == "wall" and drawing.edges[1] or drawing.edges[2]
    T.eq(wall[1], 21, "starts at x 21")
    T.eq(wall[3], 26, "ends at x 26")
    T.eq(wall[2], 23, "on y 23")
end

function tests.drawing_is_cached_until_the_chunk_changes()
    local map = MemoryMap.new({})
    map:observeEdge(3, 3, 0, true, "wall", 0.5)
    local first = map:drawing(0, 0, 0, 0.18)
    T.eq(map:drawing(0, 0, 0, 0.18), first, "cached")
    map:observeEdge(3, 4, 0, true, "wall", 0.5)
    local second = map:drawing(0, 0, 0, 0.18)
    T.truthy(second ~= first, "rebuilt after a change")
    T.eq(#second.edges, 1, "the two edges merged")
end

function tests.walked_squares_become_paths_across_chunks()
    local map = MemoryMap.new({})
    for x = 8, 11 do map:observeSquare(MemoryMap.ROUTES, x, 5, 0, 0.5) end -- crosses the chunk border at 10
    map:observeSquare(MemoryMap.ROUTES, 12, 6, 0, 0.5)                    -- a diagonal step
    map:observeSquare(MemoryMap.ROUTES, 40, 40, 0, 0.5)                   -- a lone square
    local left = map:drawing(0, 0, 0, 0.18).routes
    local right = map:drawing(1, 0, 0, 0.18).routes
    T.eq(#left, 2, "8-9 and 9-10 (links leave from the western square)")
    T.eq(#right, 2, "10-11 and the diagonal 11-12")
    local lone = map:drawing(4, 4, 0, 0.18).routes
    T.eq(#lone, 1, "a lone square still shows")
end

return tests
