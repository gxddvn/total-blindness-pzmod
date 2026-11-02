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

function tests.pruning_keeps_the_most_familiar_with_headroom()
    local data = {}
    local map = MemoryMap.new(data)
    for i = 1, 100 do map:observeSquare(MemoryMap.ROUTES, i * 10, 0, 0, i / 200) end -- one square per chunk
    T.eq(map:prune(100), 0, "not over the limit: nothing forgotten")
    map:observeSquare(MemoryMap.ROUTES, 5000, 0, 0, 0.001)
    T.eq(map:prune(100), 101 - 85, "over the limit: down to 85 %, so the next pulses do not prune again")
    T.eq(map:count(), 85, "count follows")
    T.eq(map:square(MemoryMap.ROUTES, 5000, 0, 0), 0, "the faintest went")
    T.near(map:square(MemoryMap.ROUTES, 1000, 0, 0), 0.5, 1e-9, "the strongest stayed")
    local chunks = 0
    for _ in pairs(data.chunks) do chunks = chunks + 1 end
    T.eq(chunks, 85, "emptied chunks are dropped from the saved table")
end

function tests.forgetting_the_last_entry_drops_empty_tables()
    local data = {}
    local map = MemoryMap.new(data)
    map:observeEdge(1, 1, 0, false, "wall", 0.05)
    map:contradictEdge(1, 1, 0, false, 0.1)
    for _ in pairs(data.chunks) do
        error("an empty chunk is left to save")
    end
end

function tests.paths_never_cross_a_remembered_wall()
    local map = MemoryMap.new({})
    map:observeSquare(MemoryMap.ROUTES, 3, 3, 0, 0.5)
    map:observeSquare(MemoryMap.ROUTES, 4, 3, 0, 0.5)
    map:observeSquare(MemoryMap.ROUTES, 3, 4, 0, 0.5)
    T.truthy(map:linked(MemoryMap.ROUTES, 3, 3, 1, 0, 0, 0.18), "east neighbours join")
    map:observeEdge(4, 3, 0, true, "wall", 0.5) -- the wall between (3, 3) and (4, 3)
    T.eq(map:linked(MemoryMap.ROUTES, 3, 3, 1, 0, 0, 0.18), false, "not through the wall")
    map:observeEdge(3, 4, 0, false, "door", 0.5) -- a door between (3, 3) and (3, 4)
    T.truthy(map:linked(MemoryMap.ROUTES, 3, 3, 0, 1, 0, 0.18), "through a door")
end

function tests.diagonals_only_where_no_corner_path_is_known()
    local map = MemoryMap.new({})
    map:observeSquare(MemoryMap.ROUTES, 3, 3, 0, 0.5)
    map:observeSquare(MemoryMap.ROUTES, 4, 4, 0, 0.5)
    T.truthy(map:linked(MemoryMap.ROUTES, 3, 3, 1, 1, 0, 0.18), "a diagonal step")
    map:observeSquare(MemoryMap.ROUTES, 4, 3, 0, 0.5)
    T.eq(map:linked(MemoryMap.ROUTES, 3, 3, 1, 1, 0, 0.18), false, "the corner path is drawn instead")
    local other = MemoryMap.new({})
    other:observeSquare(MemoryMap.ROUTES, 3, 3, 0, 0.5)
    other:observeSquare(MemoryMap.ROUTES, 4, 4, 0, 0.5)
    other:observeEdge(4, 4, 0, true, "wall", 0.5) -- a wall at the corner
    T.eq(other:linked(MemoryMap.ROUTES, 3, 3, 1, 1, 0, 0.18), false, "not past a wall corner")
end

function tests.empty_chunks_share_one_drawing()
    local map = MemoryMap.new({})
    local a = map:drawing(50, 50, 0, 0.18)
    local b = map:drawing(51, 50, 0, 0.18)
    T.eq(a, b, "one shared empty drawing")
    T.eq(#a.edges, 0, "empty")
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

function tests.a_wall_across_a_chunk_border_knows_it_goes_on()
    local map = MemoryMap.new({})
    for x = 6, 13 do -- chunk 0 holds x 0..9, chunk 1 holds x 10..19
        map:observeEdge(x, 3, 0, false, "wall", 0.9)
    end
    map:observeEdge(15, 3, 0, false, "wall", 0.9) -- a lone wall further on
    local left = map:drawing(0, 0, 0, 0.18).edges
    T.eq(#left, 1, "one run in the first chunk")
    T.eq(left[1][8], false, "nothing before it")
    T.eq(left[1][9], true, "it goes on into the next chunk")
    local right = map:drawing(1, 0, 0, 0.18).edges
    table.sort(right, function(a, b) return a[1] < b[1] end)
    T.eq(right[1][8], true, "the next chunk's part goes on from the first")
    T.eq(right[1][9], false, "and ends at x 14")
    T.eq(right[2][8], false, "the lone wall has nothing before it")
    T.eq(right[2][9], false, "nor after it")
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

function tests.forgetting_fades_everything_and_drops_what_is_left_faint()
    local data = {}
    local map = MemoryMap.new(data)
    map:observeEdge(10, 10, 0, false, "wall", 0.8)
    map:observeSquare(MemoryMap.ROUTES, 50, 50, 0, 0.03)
    T.eq(map:decay(0.5), 1, "the faint route is forgotten")
    local _, wall = map:edge(10, 10, 0, false)
    T.near(wall, 0.4, 1e-9, "the wall keeps half")
    T.eq(map:count(), 1, "count follows")
    T.eq(data.chunks["5,5,0"], nil, "the emptied chunk is dropped")
end

function tests.furniture_is_remembered_by_kind_and_old_codes_keep_their_meaning()
    -- Saved memories hold these codes: every one is pinned, so a kind can only ever be added at the end.
    local codes = { "object", "tree", "stairs", "table", "seat", "couch", "bed", "counter", "tall", "shelf",
        "appliance", "fixture", "crate", "seat:N", "seat:S", "seat:E", "seat:W", "couch:N", "couch:S", "couch:E",
        "couch:W", "stairs:north:0", "stairs:north:1", "stairs:north:2", "stairs:west:0", "stairs:west:1",
        "stairs:west:2" }
    for code, kind in ipairs(codes) do
        T.eq(MemoryMap.OBJECT_KINDS[code], kind, "object code " .. code)
    end
    local edges = { "wall", "door", "window", "fence" }
    for code, kind in ipairs(edges) do
        T.eq(MemoryMap.EDGE_KINDS[code], kind, "edge code " .. code)
    end
    T.eq(MemoryMap.objectKindFor("object", "table", nil), "table", "a table")
    T.eq(MemoryMap.objectKindFor("object", "seat", "S"), "seat:S", "a seat and which way it faces")
    T.eq(MemoryMap.objectKindFor("object", "table", "S"), "table", "a table's facing does not matter")
    T.eq(MemoryMap.objectKindFor("object", nil, nil), "object", "an unknown object")
    T.eq(MemoryMap.objectKindFor("stairs", nil, nil, "west", 2), "stairs:west:2", "stairs and their part")
    T.eq(MemoryMap.objectKindFor("tree"), "tree", "a tree")
    local parts = MemoryMap.objectParts("couch:W")
    T.eq(parts.base, "box", "a couch is drawn as a box")
    T.eq(parts.facing, "W", "facing west")
    T.eq(MemoryMap.objectParts("stairs:north:1").piece, 1, "the middle of a flight")
    T.eq(MemoryMap.objectParts("stairs").base, "stairs", "old stairs still draw")
    T.eq(MemoryMap.objectParts("stairs").stairs, nil, "without a direction")
    T.eq(MemoryMap.objectParts("stairs:west:0").stairs, "west", "a west flight")
    T.eq(MemoryMap.objectParts("object").category, nil, "a plain block")
    T.eq(MemoryMap.objectParts("seat").facing, nil, "a seat whose facing was unknown")
    T.eq(MemoryMap.objectParts("appliance").category, "appliance", "an appliance")
    local map = MemoryMap.new({})
    map:observeObject(2, 2, 0, "object", 0.5)
    map:observeObject(2, 2, 0, "table", 0.2)
    local kind, familiarity = map:object(2, 2, 0)
    T.eq(kind, "table", "a closer look tells what it is")
    T.truthy(familiarity > 0.5, "without losing what was known")
end

return tests
