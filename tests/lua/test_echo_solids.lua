local EchoSolids = require("TotalBlindness/EchoSolids")
local ObjectKinds = require("TotalBlindness/ObjectKinds")

local tests = {}

local function count(solids, kind)
    local n = 0
    for _, s in ipairs(solids) do
        if s.kind == kind then
            n = n + 1
        end
    end
    return n
end

local function prisms(solids)
    local out = {}
    for _, s in ipairs(solids) do
        if s.kind == EchoSolids.PRISM then
            out[#out + 1] = s
        end
    end
    return out
end

function tests.a_wall_run_is_one_slab_per_tile_joined_without_inner_ends()
    local solids = EchoSolids.build({ { kind = "wall", x1 = 0, y1 = 0, x2 = 3, y2 = 0, z = 0, dist = 1 } }, 1.5, 2.5)
    T.eq(#solids, 3, "three tiles, three slabs")
    local byTile = {}
    for _, s in ipairs(solids) do
        byTile[math.floor(s.cx)] = s
    end
    -- Corners 1..4 are (x0, y0), (x1, y0), (x1, y1), (x0, y1): face 2 is the east end, face 4 the west end.
    T.truthy(byTile[0].skipFace[2] and not byTile[0].skipFace[4], "the first slab goes on to the east only")
    T.truthy(byTile[1].skipFace[2] and byTile[1].skipFace[4], "the middle one both ways")
    T.truthy(byTile[2].skipFace[4] and not byTile[2].skipFace[2], "the last one to the west only")
    T.near(byTile[1].dist, 2.5, 1e-9, "each tile has its own distance from the origin")
    T.truthy(byTile[0].dist > byTile[1].dist, "the tile straight across is the nearest")
    T.eq(byTile[1].cutTop, 0.3, "cut low on the camera's side")
    T.eq(byTile[1].cutLine, 0, "along the line y = 0")
    T.eq(byTile[1].cutV, false, "a horizontal line")
    T.truthy(byTile[1].thinTop, "a slab's top is only outlined")
end

function tests.memory_runs_that_go_on_into_the_next_chunk_have_no_end_there()
    local solids = EchoSolids.build({ { kind = "wall", x1 = 0, y1 = 0, x2 = 1, y2 = 0, z = 0, fam = 0.8,
        openStart = true, openEnd = true } }, nil, nil, { memory = true })
    T.truthy(solids[1].skipFace[2] and solids[1].skipFace[4], "no ends at chunk borders")
    T.eq(solids[1].fam, 0.8, "familiarity travels with the solid")
end

function tests.only_faces_turned_to_the_camera_are_seen()
    local solids = EchoSolids.build({ { kind = "box", x = 0, y = 0, z = 0, category = "crate", dist = 1 } })
    local body = solids[1]
    T.truthy(not body.seen[1] and body.seen[2] and body.seen[3] and not body.seen[4],
        "the east and south faces are seen, the north and west ones are not")
    T.truthy(body.decals ~= nil and #body.decals > 0, "a crate has ribs")
end

function tests.solids_come_back_to_front()
    local solids = EchoSolids.build({
        { kind = "box", x = 2, y = 2, z = 0, category = "crate", dist = 3 },
        { kind = "box", x = 0, y = 0, z = 0, category = "crate", dist = 1 },
        { kind = "wall", x1 = 0, y1 = 0, x2 = 1, y2 = 0, z = 0, dist = 1 },
    }, 0.5, 0.5)
    for i = 2, #solids do
        T.truthy(solids[i - 1].depth <= solids[i].depth, "depth never decreases")
    end
    T.eq(solids[1].cutLine, 0, "the wall behind both crates comes first")
    T.truthy(solids[#solids].cx > 2, "the crate nearest the camera comes last")
end

function tests.a_doorway_loses_its_upper_wall_when_cut_and_memory_keeps_no_leaf()
    local door = { kind = "door", x1 = 0, y1 = 2, x2 = 1, y2 = 2, z = 0, open = false, dist = 1 }
    local live = EchoSolids.build({ door }, 0.5, 0.5)
    T.eq(#live, 4, "the wall over it, two posts and the leaf")
    local lintel
    for _, s in ipairs(live) do
        if s.z0 > 0.5 then
            lintel = s
        end
    end
    T.truthy(lintel ~= nil and lintel.cutTop == nil, "the wall over the doorway has no cut height: it goes")
    T.truthy(EchoSolids.cutLow(lintel, 0.5, 0.5), "south of the player: on the camera's side")
    T.truthy(not EchoSolids.cutLow(lintel, 0.5, 3.5), "seen from the south it stands")
    local leaves = 0
    for _, s in ipairs(live) do
        if s.decals ~= nil then
            leaves = leaves + 1
        end
    end
    T.eq(leaves, 1, "the closed leaf carries panels and a handle")
    local remembered = EchoSolids.build({ door }, nil, nil, { memory = true })
    T.eq(#remembered, 3, "memory: the doorway without its leaf")
    for _, s in ipairs(remembered) do
        T.eq(s.decals, nil, "memory is plain")
    end
end

function tests.an_open_leaf_swings_into_its_square()
    local solids = EchoSolids.build({ { kind = "door", x1 = 3, y1 = 0, x2 = 3, y2 = 1, z = 0, open = true, dist = 1 } },
        5, 0.5)
    local leaf
    for _, s in ipairs(prisms(solids)) do
        if s.decals ~= nil then
            leaf = s
        end
    end
    T.truthy(leaf ~= nil, "an open door has its leaf")
    T.truthy(leaf.cx > 3.2, "a doorway along y swings east, into its own square")
end

function tests.a_window_is_wall_under_and_over_a_pane_that_goes_when_cut()
    local solids = EchoSolids.build({ { kind = "window", x1 = 0, y1 = 0, x2 = 1, y2 = 0, z = 0, dist = 1 } }, 0.5, 1.5)
    T.eq(#solids, 5, "sill, lintel, two frame posts and the pane")
    T.eq(count(solids, EchoSolids.GLASS), 1, "one pane")
    local sill
    for _, s in ipairs(prisms(solids)) do
        if s.z0 == 0 then
            sill = s
        end
    end
    T.truthy(sill.dashWhenCut and sill.cutTop == 0.3, "cut low, the sill stays with its top dashed")
end

function tests.furniture_turns_with_its_facing_and_never_gets_a_wrong_back()
    local function back(facing)
        local solids = EchoSolids.build({ { kind = "box", x = 0, y = 0, z = 0, category = "seat", facing = facing,
            dist = 1 } })
        local found
        for _, s in ipairs(solids) do
            if s.z0 > 0.26 then
                found = s
            end
        end
        return found, #solids
    end
    local south = back("S")
    T.truthy(south.cy < 0.5, "a seat facing south has its back to the north")
    local north = back("N")
    T.truthy(north.cy > 0.5, "one facing north has it to the south")
    local unknown, parts = back(nil)
    T.eq(unknown, nil, "which way it faces is unknown: no back rather than a wrong one")
    T.eq(parts, 5, "four legs and the seat")
end

function tests.only_a_stove_shows_burners()
    local stove = EchoSolids.build({ { kind = "box", x = 0, y = 0, z = 0, category = "appliance", detail = "stove",
        facing = "S", dist = 1 } })
    local washer = EchoSolids.build({ { kind = "box", x = 0, y = 0, z = 0, category = "appliance", facing = "S",
        dist = 1 } })
    local function burners(solids)
        for _, s in ipairs(solids) do
            if s.burners ~= nil then
                return #s.burners
            end
        end
        return 0
    end
    T.eq(burners(stove), 4, "four burners on a stove")
    T.eq(burners(washer), 0, "none on a washer")
end

function tests.trees_stairs_vehicles_and_characters()
    local tree = EchoSolids.build({ { kind = "tree", x = 0, y = 0, z = 0, dist = 2 } })
    T.eq(count(tree, EchoSolids.PRISM), 1, "a trunk")
    T.eq(count(tree, EchoSolids.CROWN), 1, "under a crown")
    T.truthy(tree[1].kind == EchoSolids.PRISM, "the trunk is drawn before its crown")
    local steps = EchoSolids.build({ { kind = "stairs", x = 0, y = 0, z = 0, stairs = "north", piece = 2, dist = 1 } })
    T.eq(#steps, 2, "two steps per square")
    T.near(steps[1].z1, 1, 1e-9, "the top piece's upper step reaches the floor above")
    T.truthy(steps[1].cy < steps[2].cy, "the higher step is further north and drawn first")
    local car = EchoSolids.build({ { kind = "vehicle", z = 0, dist = 3,
        corners = { { 0, 0 }, { 2, 0 }, { 2, 4.5 }, { 0, 4.5 } } } })
    T.eq(#car, 6, "a body and a cabin, three slices each")
    local wheeled, glass = 0, 0
    for _, s in ipairs(car) do
        if s.wheels ~= nil then wheeled = wheeled + 1 end
        if s.glass and s.tx ~= nil then glass = glass + 1 end
    end
    T.eq(wheeled, 2, "wheels on the front and back slices")
    T.eq(glass, 3, "a narrower glass cabin over the body")
    local zombie = { kind = "figure", character = "zombie", x = 1.5, y = 1.5, z = 0, dist = 2 }
    T.eq(count(EchoSolids.build({ zombie }), EchoSolids.FIGURE), 1, "a character's silhouette")
    T.eq(#EchoSolids.build({ zombie }, nil, nil, { memory = true }), 0, "characters are never remembered")
end

function tests.a_vehicle_is_sliced_so_each_part_sorts_against_its_neighbours()
    local car = EchoSolids.build({ { kind = "vehicle", z = 0, dist = 3,
        corners = { { 10, 10 }, { 10, 11.8 }, { 14.5, 11.8 }, { 14.5, 10 } } } })
    local bodies = {}
    for _, s in ipairs(car) do
        if not s.glass then
            bodies[#bodies + 1] = s
        end
    end
    T.eq(#bodies, 3, "three body slices")
    T.truthy(bodies[1].depth < bodies[3].depth, "the slice further from the camera comes first")
    T.truthy(bodies[3].depth - bodies[1].depth > 2, "slices sort by their own place, not the car's middle")
    T.truthy(bodies[2].skipFace[1] and bodies[2].skipFace[3], "inner ends between slices are not drawn")
    T.truthy(not bodies[1].skipFace[1] and not bodies[3].skipFace[3], "the car's own ends are")
    T.truthy(car[1].from == "vehicle", "each solid knows the shape it came from")
end

function tests.a_stove_is_found_by_either_name()
    T.eq(ObjectKinds.detailOf(nil, "Stove"), "stove", "only its group name says it")
    T.eq(ObjectKinds.detailOf("Oven", nil), "stove", "an oven")
    T.eq(ObjectKinds.detailOf("Microwave Oven", nil), nil, "not a microwave")
    T.eq(ObjectKinds.detailOf("Washing Machine", "Washer"), nil, "not a washer")
end

function tests.the_budget_keeps_the_nearest()
    local shapes = {}
    for k = 1, 10 do
        shapes[#shapes + 1] = { kind = "box", x = k, y = 0, z = 0, category = "crate", dist = k }
    end
    local solids = EchoSolids.build(shapes)
    local each = 0
    for _, s in ipairs(solids) do
        if s.dist == 1 then
            each = each + s.cost
        end
    end
    local reach = EchoSolids.reach(solids, each * 3 + 1)
    T.eq(reach, 3, "three crates fit")
    T.eq(EchoSolids.reach(solids, 1e9), math.huge, "everything fits")
end

function tests.a_frame_plans_how_far_a_pulse_goes_from_its_costs()
    local solids = {
        { dist = 1, cost = 10 }, { dist = 2, cost = 10 }, { dist = 2, cost = 10 }, { dist = 4, cost = 10 },
    }
    local costs = EchoSolids.costTable(solids)
    T.eq(#costs.dists, 3, "solids at one distance count together")
    local reach, spent = EchoSolids.reachIn(costs, 25, math.huge)
    T.eq(reach, 1, "both solids at 2 tiles do not fit 25: only the nearest is drawn")
    T.eq(spent, 10, "and costs 10")
    reach, spent = EchoSolids.reachIn(costs, 1000, 3)
    T.eq(reach, 3, "all within the front fit: up to the front")
    T.eq(spent, 30, "costing what is within it")
    reach, spent = EchoSolids.reachIn(costs, 5, 3)
    T.eq(reach, -1, "nothing fits: nothing is drawn")
    T.eq(spent, 0, "for nothing")
    reach = EchoSolids.reachIn(costs, 1000, 0.5)
    T.eq(reach, 0.5, "a front short of every solid draws none, at no cost")
end

return tests
