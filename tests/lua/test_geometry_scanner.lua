local GeometryScanner = require("TotalBlindness/GeometryScanner")

local tests = {}

-- Fake world: squares exist in [minX, maxX] x [minY, maxY]; blocking edges are listed by the two squares
-- they separate. edge() mimics the real adapter's contract: (kind, passes).
local function edgeId(ax, ay, bx, by)
    if ax > bx or (ax == bx and ay > by) then
        ax, ay, bx, by = bx, by, ax, ay
    end
    return ax .. "," .. ay .. "|" .. bx .. "," .. by
end

local function fakeWorld(minX, maxX, minY, maxY)
    local world = { edges = {}, objects = {}, characters = {} }
    local squares = {}
    function world.block(ax, ay, bx, by, kind, passes)
        world.edges[edgeId(ax, ay, bx, by)] = { kind, passes or false }
    end
    world.grid = {
        square = function(x, y, _)
            if x < minX or x > maxX or y < minY or y > maxY then return nil end
            local key = x .. "," .. y
            if squares[key] == nil then squares[key] = { x = x, y = y } end
            return squares[key]
        end,
        edge = function(square, neighbor, side)
            if neighbor == nil then return nil, false end
            local e = world.edges[edgeId(square.x, square.y, neighbor.x, neighbor.y)]
            if e == nil then return nil, true end
            return e[1], e[2]
        end,
        object = function(square) return world.objects[square.x .. "," .. square.y] end,
        characters = function(square, fn)
            local c = world.characters[square.x .. "," .. square.y]
            if c then fn(c[1], c[2], 0, c[3], c[4] or "zombie") end
        end,
    }
    return world
end

-- A 5x5 room (0..4) with walls all around; outside is open floor from -3 to 7.
local function room()
    local world = fakeWorld(-3, 7, -3, 7)
    for i = 0, 4 do
        world.block(i, 0, i, -1, "wall")  -- north wall
        world.block(i, 4, i, 5, "wall")   -- south wall
        world.block(0, i, -1, i, "wall")  -- west wall
        world.block(4, i, 5, i, "wall")   -- east wall
    end
    return world
end

local function kinds(shapes)
    local count = {}
    for _, s in ipairs(shapes) do count[s.kind] = (count[s.kind] or 0) + 1 end
    return count
end

function tests.walls_of_a_closed_room_are_found_once_and_nothing_outside()
    local world = room()
    world.block(4, 2, 5, 2, "door", false) -- closed door in the east wall
    world.block(2, 0, 2, -1, "window")     -- window in the north wall
    world.characters["6,2"] = { 6.5, 2.5 } -- a zombie behind the closed door
    local shapes, farthest = GeometryScanner.scan(world.grid, 2.5, 2.5, 0, 10, { characters = true })
    local count = kinds(shapes)
    T.eq(#shapes, 20, "20 edges around a 5x5 room")
    T.eq(count.door, 1, "door")
    T.eq(count.window, 1, "window")
    T.eq(count.wall, 18, "walls")
    T.eq(count.zombie, nil, "no X-ray: the zombie behind the door is not revealed")
    T.near(farthest, math.sqrt(2 * 2 + 2.5 * 2.5), 1e-9, "farthest edge: corner side midpoint (0.5, 0)")
end

function tests.an_open_door_lets_the_wave_out()
    local world = room()
    world.block(4, 2, 5, 2, "door", true)
    world.characters["6,2"] = { 6.5, 2.5 }
    local shapes = GeometryScanner.scan(world.grid, 2.5, 2.5, 0, 10, { characters = true })
    T.eq(kinds(shapes).zombie, 1, "zombie outside is reached through the open door")
end

function tests.radius_limits_the_flood()
    local world = fakeWorld(-50, 50, -50, 50)
    world.block(20, 0, 21, 0, "wall")
    local near = GeometryScanner.scan(world.grid, 0.5, 0.5, 0, 30)
    local far = GeometryScanner.scan(world.grid, 0.5, 0.5, 0, 10)
    T.eq(#near, 1, "wall within 30 tiles")
    T.eq(#far, 0, "wall beyond 10 tiles")
end

function tests.shapes_are_sorted_by_distance_and_objects_skip_the_start_square()
    local world = room()
    world.objects["2,2"] = "object" -- under the player
    world.objects["1,1"] = "object"
    local shapes = GeometryScanner.scan(world.grid, 2.5, 2.5, 0, 10, { objects = true })
    T.eq(kinds(shapes).object, 1, "only the object that is not under the player")
    for i = 2, #shapes do
        T.truthy(shapes[i - 1].dist <= shapes[i].dist, "sorted")
    end
    T.eq(shapes[1].kind, "object", "the nearby object comes first")
end

function tests.reached_squares_come_in_wave_order_with_distance()
    local world = room()
    local _, _, squares = GeometryScanner.scan(world.grid, 2.5, 2.5, 0, 10, { squares = true })
    T.eq(#squares, 25, "all squares of the closed 5x5 room, none outside")
    T.eq(squares[1].x .. "," .. squares[1].y, "2,2", "the player's square first")
    for i = 2, #squares do
        T.truthy(squares[i - 1].dist <= squares[i].dist + 1.0, "roughly nearest first (flood order)")
    end
    local _, _, none = GeometryScanner.scan(world.grid, 2.5, 2.5, 0, 10)
    T.eq(none, nil, "not collected unless asked")
end

function tests.character_shapes_carry_their_kind_and_object()
    local world = room()
    world.characters["1,1"] = { 1.5, 1.5, "zombie-object" }
    world.characters["3,3"] = { 3.5, 3.5, "cow-object", "animal" }
    world.characters["1,3"] = { 1.5, 3.5, "player-object", "person" }
    local shapes = GeometryScanner.scan(world.grid, 2.5, 2.5, 0, 10, { characters = true })
    local found = {}
    for _, shape in ipairs(shapes) do found[shape.kind] = shape end
    T.eq(found.zombie.object, "zombie-object", "zombie object passed through")
    T.eq(found.animal.object, "cow-object", "animal")
    T.eq(found.person.object, "player-object", "another player")
    T.eq(#GeometryScanner.scan(world.grid, 2.5, 2.5, 0, 10), 20, "characters only when asked")
end

function tests.character_kind_checks_animals_before_players()
    local classes = {
        zombie = { IsoZombie = true },
        animal = { IsoAnimal = true, IsoPlayer = true }, -- IsoAnimal extends IsoPlayer
        person = { IsoPlayer = true },
        car = { BaseVehicle = true },
    }
    local saved = instanceof
    instanceof = function(object, class) return classes[object][class] == true end
    T.eq(GeometryScanner.characterKind("zombie"), GeometryScanner.ZOMBIE, "zombie")
    T.eq(GeometryScanner.characterKind("animal"), GeometryScanner.ANIMAL, "animal, not person")
    T.eq(GeometryScanner.characterKind("person"), GeometryScanner.PERSON, "person")
    T.eq(GeometryScanner.characterKind("car"), nil, "not a character")
    instanceof = saved
end

function tests.missing_start_square_gives_nothing()
    local world = fakeWorld(0, 1, 0, 1)
    local shapes, farthest = GeometryScanner.scan(world.grid, 10.5, 10.5, 0, 10)
    T.eq(#shapes, 0, "no shapes")
    T.eq(farthest, 0, "no distance")
end

-- Edge classification against square methods, as in the game (owner square holds N/W flags).
local function square(flags, relations)
    return {
        flags = flags or {},
        rel = relations or {},
        has = function(self, flag) return self.flags[flag] == true end,
        isBlockedTo = function(self, other) return self.rel[other] == "blocked" or self.rel[other] == "wall" end,
        isWallTo = function(self, other)
            return self.rel[other] == "wall" or self.rel[other] == "hop" or self.rel[other] == "gate"
        end,
        isDoorTo = function(self, other) return self.rel[other] == "gate" end,
        isWindowTo = function(self, other) return self.rel[other] == "window" end,
        isHoppableTo = function(self, other) return self.rel[other] == "hop" end,
        isSolid = function() return false end,
        isSolidTrans = function() return false end,
    }
end

function tests.door_flag_is_read_from_the_owner_square()
    local classify = GeometryScanner._classifyEdge
    -- a at (0,0), b at (1,0); b owns its west side, where the door is.
    local a, b = square(), square({ DoorWallW = true })
    a.rel[b], b.rel[a] = "blocked", "blocked"
    local kind, passes = classify(a, b, 4) -- a looking east
    T.eq(kind, "door", "east of a")
    T.eq(passes, false, "closed")
    kind, passes = classify(b, a, 3)       -- b looking west
    T.eq(kind, "door", "west of b")
    a.rel[b], b.rel[a] = nil, nil
    kind, passes = classify(a, b, 4)
    T.eq(passes, true, "open door passes")
end

function tests.walls_windows_fences_and_open_floor()
    local classify = GeometryScanner._classifyEdge
    local a, b = square(), square()
    T.eq((classify(a, b, 1)), nil, "open floor")
    T.eq(select(2, classify(a, b, 1)), true, "open floor passes")
    a.rel[b] = "wall"
    T.eq((classify(a, b, 1)), "wall", "wall")
    a.rel[b] = "window"
    T.eq((classify(a, b, 1)), "window", "window")
    a.rel[b] = "hop" -- the game's isWallTo is true for low fences too
    local kind, passes = classify(a, b, 1)
    T.eq(kind, "fence", "low fence, not a wall")
    T.eq(passes, true, "sound goes over a low fence")
    a.rel[b] = "gate" -- a door without a DoorWall flag, found by isDoorTo
    T.eq((classify(a, b, 1)), "door", "gate")
    T.eq((classify(a, nil, 1)), nil, "missing neighbour")
end

-- A tile as Lua reads it (design D16): get(name) and has(name) for named properties, has(flag) for IsoFlagType flags,
-- its sprite's name and grid, on square (5, 7).
local function tileObject(values, flags, spriteName, grid)
    local props = {}
    function props:get(name) return values[name] end
    function props:has(what)
        if type(what) == "table" then
            return flags[what.name] == true
        end
        return values[what] ~= nil
    end
    local sprite = {}
    function sprite:getProperties() return props end
    function sprite:getName() return spriteName end
    function sprite:getSpriteGrid() return grid end
    local square = { getX = function() return 5 end, getY = function() return 7 end }
    local object = {}
    function object:getSprite() return sprite end
    function object:getSquare() return square end
    return object
end

function tests.what_stands_outside_is_told_by_its_names_and_flags()
    local realFlags = IsoFlagType
    IsoFlagType = setmetatable({}, { __index = function(t, name)
        local flag = { name = name }
        rawset(t, name, flag)
        return flag
    end })
    local ok, err = pcall(function()
        local function kind(values, flags, spriteName, grid)
            return GeometryScanner.furnitureOfObject(tileObject(values, flags or {}, spriteName, grid))
        end
        T.eq(kind({}, { vegitation = true }), nil, "grass is nothing")
        local category, _, detail = kind({}, { vegitation = true, canBeCut = true })
        T.eq(category, "bush", "a wild bush, by the flag vanilla clears bushes by")
        T.eq(detail, "low", "low")
        category, _, detail = kind({ PhysicsShape = "Tree", StopCar = "" })
        T.eq(category, "pole", "a street lamp")
        T.eq(detail, "tall", "tall")
        category, _, detail = kind({ CustomName = "Sign", GroupName = "Stop", StopCar = "", CanAttachAnimal = "" })
        T.eq(detail, "sign", "a stop sign")
        T.eq(kind({ StopCar = "" }, { HoppableN = true, WallNTrans = true }), nil, "a damaged fence stops cars too")
        T.eq(kind({ CustomName = "Trash", MoveType = "FloorRug" }), "litter", "trash on the ground")
        T.eq(kind({ CustomName = "Pole", GroupName = "Barber", MoveType = "WallObject" }), nil,
            "a barber's pole hangs on a wall")
        T.eq(kind({ CustomName = "Pole", GroupName = "Barber", IsHigh = "" }), nil, "high on it")
        T.eq(kind({ CustomName = "CustomName", StopCar = "" }, {}, "damaged_objects_01_0"), "litter",
            "a stop sign a car knocked down lies there")
        T.eq(kind({ CustomName = "Bin", GroupName = "Wheelie", IsTrashCan = "" }), "crate", "a bin")
        local grid = { getWidth = function() return 2 end, getHeight = function() return 2 end,
            getSpriteGridPosX = function() return 1 end, getSpriteGridPosY = function() return 1 end }
        local extent
        category, _, detail, extent = kind({ CustomName = "Boulder", GroupName = "Large[1]", Facing = "N" },
            { solidtrans = true }, "boulders_17", grid)
        T.eq(category, "rock", "a boulder")
        T.eq(detail, "large", "a large one")
        T.eq(extent.x0, 4, "its squares start west of this one")
        T.eq(extent.y0, 6, "and north")
        T.eq(extent.w * extent.h, 4, "two by two")
        category, _, detail = kind({ IsLow = "" }, { solidtrans = true }, "boulders_3")
        T.eq(detail, "flat", "a flat rock")
        T.eq(kind({}, {}, "boulders_44"), nil, "the boulders' ground is nothing")
    end)
    IsoFlagType = realFlags
    if not ok then
        error(err, 0)
    end
end

return tests
