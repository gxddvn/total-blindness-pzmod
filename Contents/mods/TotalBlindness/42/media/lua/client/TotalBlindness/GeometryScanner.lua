---What an echolocation click's wave reaches (design D1, Q4). A flood fill over the floor grid from the
---player's square, limited to a radius, that does not pass walls, closed doors or windows: only surfaces
---the wave actually reaches are revealed, never what is behind them. Every blocking edge it touches
---becomes a shape. With options, furniture, trees, stairs, vehicles and characters (zombies, animals, other
---people) on reached squares do too.
---The game is reached through a grid adapter (GeometryScanner.gameGrid), so tests can pass a fake one.
local Log = require("TotalBlindness/Log")
local ObjectKinds = require("TotalBlindness/ObjectKinds")

local GeometryScanner = {}

GeometryScanner.WALL = "wall"
GeometryScanner.DOOR = "door"
GeometryScanner.WINDOW = "window"
GeometryScanner.FENCE = "fence"
GeometryScanner.OBJECT = "object"
GeometryScanner.TREE = "tree"
GeometryScanner.VEHICLE = "vehicle"
GeometryScanner.STAIRS = "stairs"
GeometryScanner.ZOMBIE = "zombie"
GeometryScanner.ANIMAL = "animal"
GeometryScanner.PERSON = "person" -- another player

local NORTH, SOUTH, WEST, EAST = 1, 2, 3, 4
local STEPS = { { 0, -1 }, { 0, 1 }, { -1, 0 }, { 1, 0 } }

---Numeric key for a square; map coordinates stay far below 2^17.
local function squareKey(x, y)
    return x * 131072 + y
end

---World endpoints of the side of square (x, y) facing `side`. The shared side of two neighbours gets the
---same endpoints from either square, which makes them usable as a key.
local function sideEndpoints(x, y, side)
    if side == NORTH then
        return x, y, x + 1, y
    elseif side == SOUTH then
        return x, y + 1, x + 1, y + 1
    elseif side == WEST then
        return x, y, x, y + 1
    end
    return x + 1, y, x + 1, y + 1
end

local function edgeKey(x1, y1, x2, y2)
    return squareKey(x1, y1) * 2 + ((y1 == y2) and 0 or 1)
end

local function distance(ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    return math.sqrt(dx * dx + dy * dy)
end

---Scans from (ox, oy, oz) and returns shapes sorted by distance, the farthest distance reached, and (with
---options.squares) the reached squares in the order the wave reached them.
---Edge shapes: { kind, dist, x1, y1, x2, y2, z, open }; `open` is true for a door the wave passed through.
---Square shapes (objects): { kind, dist, x, y, z, category, facing, detail, extent, stairs, piece } (from the grid's
---object info: a furniture category from ObjectKinds, the tile's facing N, S, E or W, its finer kind and a boulder's
---squares; stairs "north" or "west" and piece 0 bottom .. 2 top).
---Character shapes (ZOMBIE, ANIMAL, PERSON): { kind, dist, x, y, z, object } at the character's exact position.
---Reached squares: { x, y, z, square, dist }.
---@param grid table adapter: square(x, y, z), edge(square, neighbor, side), object(square) returning a kind and
---  an optional info table, characters(square, fn), where fn(x, y, z, object, kind)
---@param options table|nil { objects = bool, characters = bool, squares = bool }
---@return table shapes, number farthest, table|nil squares
function GeometryScanner.scan(grid, ox, oy, oz, radius, options)
    local shapes = {}
    local z = math.floor(oz)
    local sx, sy = math.floor(ox), math.floor(oy)
    -- Each square is asked for by up to four neighbours; remember the answers for this scan.
    local squares = {}
    local function squareAt(x, y)
        local key = squareKey(x, y)
        local square = squares[key]
        if square == nil then
            square = grid.square(x, y, z) or false
            squares[key] = square
        end
        return square or nil
    end
    local start = squareAt(sx, sy)
    if start == nil then
        return shapes, 0
    end
    local wantObjects = options ~= nil and options.objects
    local wantCharacters = options ~= nil and options.characters
    local reached = (options ~= nil and options.squares) and {} or nil
    local radiusSq = radius * radius
    local farthest = 0
    local seenEdges = {}
    local visited = { [squareKey(sx, sy)] = true }
    local queueX, queueY, queueSquare = { sx }, { sy }, { start }
    local head, tail = 1, 1

    local function addCharacter(cx, cy, cz, object, kind)
        local dist = distance(ox, oy, cx, cy)
        shapes[#shapes + 1] = { kind = kind, dist = dist, x = cx, y = cy, z = cz, object = object }
        if dist > farthest then farthest = dist end
    end

    while head <= tail do
        local x, y, square = queueX[head], queueY[head], queueSquare[head]
        head = head + 1
        if reached ~= nil then
            reached[#reached + 1] = { x = x, y = y, z = z, square = square, dist = distance(ox, oy, x + 0.5, y + 0.5) }
        end
        for side = 1, 4 do
            local nx, ny = x + STEPS[side][1], y + STEPS[side][2]
            local neighbor = squareAt(nx, ny)
            local kind, passes = grid.edge(square, neighbor, side)
            if kind ~= nil then
                local x1, y1, x2, y2 = sideEndpoints(x, y, side)
                local key = edgeKey(x1, y1, x2, y2)
                if not seenEdges[key] then
                    seenEdges[key] = true
                    local dist = distance(ox, oy, (x1 + x2) / 2, (y1 + y2) / 2)
                    shapes[#shapes + 1] = { kind = kind, dist = dist, x1 = x1, y1 = y1, x2 = x2, y2 = y2, z = z,
                        open = kind == GeometryScanner.DOOR and passes or nil }
                    if dist > farthest then farthest = dist end
                end
            end
            if passes and neighbor ~= nil then
                local key = squareKey(nx, ny)
                if not visited[key] then
                    local cx, cy = nx + 0.5 - ox, ny + 0.5 - oy
                    if cx * cx + cy * cy <= radiusSq then
                        visited[key] = true
                        tail = tail + 1
                        queueX[tail], queueY[tail], queueSquare[tail] = nx, ny, neighbor
                    end
                end
            end
        end
        if wantObjects and (x ~= sx or y ~= sy) then
            local objectKind, info = grid.object(square)
            if objectKind ~= nil then
                local dist = distance(ox, oy, x + 0.5, y + 0.5)
                shapes[#shapes + 1] = { kind = objectKind, dist = dist, x = x, y = y, z = z,
                    category = info and info.category, facing = info and info.facing, detail = info and info.detail,
                    extent = info and info.extent, stairs = info and info.stairs, piece = info and info.piece }
                if dist > farthest then farthest = dist end
            end
        end
        if wantCharacters then
            grid.characters(square, addCharacter)
        end
    end

    table.sort(shapes, function(a, b) return a.dist < b.dist end)
    return shapes, farthest, reached
end

-- Game adapter ------------------------------------------------------------------------------------

---Walls, doors and windows sit on the north or west side of the square that owns them: the north side
---of (x, y) belongs to (x, y), its south side to (x, y + 1); likewise west and east. The flags are the
---ones vanilla checks (e.g. shared/Util/AdjacentFreeTileFinder.lua: has("DoorWallW")).
---@return string|nil kind, boolean passes whether the wave continues to the neighbour
local function classifyEdge(square, neighbor, side)
    if neighbor == nil then
        return nil, false -- unloaded or void: stop quietly
    end
    local owner, suffix
    if side == NORTH then
        owner, suffix = square, "N"
    elseif side == SOUTH then
        owner, suffix = neighbor, "N"
    elseif side == WEST then
        owner, suffix = square, "W"
    else
        owner, suffix = neighbor, "W"
    end
    -- Order matters: isWallTo is also true for low fences (vanilla checks "isWallTo and not isHoppableTo",
    -- client/ISUI/ISButtonPrompt.lua:1080) and may be for doors, so the specific kinds come first.
    local blocked = square:isBlockedTo(neighbor)
    if owner:has("DoorWall" .. suffix) or square:isDoorTo(neighbor) then
        return GeometryScanner.DOOR, not blocked -- an open door lets the wave through
    end
    if owner:has("Window" .. suffix) or square:isWindowTo(neighbor) then
        return GeometryScanner.WINDOW, false
    end
    if square:isHoppableTo(neighbor) then
        return GeometryScanner.FENCE, true -- sound goes over low fences
    end
    if square:isWallTo(neighbor) then
        return GeometryScanner.WALL, false
    end
    if blocked then
        if neighbor:isSolid() or neighbor:isSolidTrans() then
            return nil, true -- furniture: sound flows around it; the object pass outlines it
        end
        return GeometryScanner.WALL, false
    end
    return nil, true
end

local function isSolid(props)
    return props:has(IsoFlagType.solid) or props:has(IsoFlagType.solidtrans)
end

-- Flags of what stands on a square's edge, a fence or a wall (IsoFlagType [bytecode]): damaged fences stop cars too,
-- and are no poles.
local EDGE_FLAGS = { "collideN", "collideW", "HoppableN", "HoppableW", "WallN", "WallW", "WallNW", "WallSE",
    "WallNTrans", "WallWTrans" }

local function onEdge(props)
    for i = 1, #EDGE_FLAGS do
        local flag = IsoFlagType[EDGE_FLAGS[i]]
        if flag ~= nil and props:has(flag) then
            return true
        end
    end
    return false
end

-- What an object its names said nothing of is by its tile's flags (design D16), read only as far as needed: most such
-- objects are grass. Flags (IsoFlagType) are read as vanilla reads canBeCut (ISRemoveBush); named properties by name, as
-- vanilla reads IsTrashCan (ISInventoryPage).
local function flagged(props, sprite, name)
    if props:has(IsoFlagType.vegitation) then
        if props:has(IsoFlagType.canBeCut) or props:has("Bush") then
            return ObjectKinds.BUSH, "low" -- a wild bush (f_bushes_1)
        end
        return nil
    end
    local physics, stopCar = props:get("PhysicsShape"), props:has("StopCar")
    local attach = name ~= nil and props:has("CanAttachAnimal") -- only a sign needs it
    local pole = ObjectKinds.pole(name, physics, stopCar, attach, (stopCar or attach) and isSolid(props))
    if pole ~= nil and not onEdge(props) then
        return ObjectKinds.POLE, pole
    end
    if name == nil and ObjectKinds.flatRock(sprite:getName(), props:has("IsLow"), isSolid(props)) then
        return ObjectKinds.ROCK, "flat"
    end
    return nil
end

-- The rectangle of squares a boulder takes, from its sprite grid (as vanilla reads one, ISMoveableSpriteProps), or nil
-- for a single tile: { x0, y0, w, h }.
local function extentOf(object, sprite)
    local grid = sprite:getSpriteGrid()
    local square = object:getSquare()
    if grid == nil or square == nil then
        return nil
    end
    return { x0 = square:getX() - grid:getSpriteGridPosX(sprite), y0 = square:getY() - grid:getSpriteGridPosY(sprite),
        w = grid:getWidth(), h = grid:getHeight() }
end

---One object's furniture category from its tile (ObjectKinds.named, then the tile's flags: poles, bushes, flat
---rocks), which way it faces (N, S, E, W or nil), its finer kind for drawing (a stove; a tall or short pole, a sign; a
---tall or low bush; a large, medium or flat rock) and, for a boulder, the squares it takes (extentOf), or nil. Used for
---heard objects too (Hearing).
---@return string|nil category, string|nil facing, string|nil detail, table|nil extent
function GeometryScanner.furnitureOfObject(object)
    local sprite = object:getSprite()
    local props = sprite and sprite:getProperties()
    if props == nil then
        return nil
    end
    local name, group = props:get("CustomName"), props:get("GroupName")
    local category, detail
    if name == nil and group == nil and props:has(IsoFlagType.vegitation) then
        -- Grass, the commonest object on a square, or a wild bush: nothing more to read.
        if not (props:has(IsoFlagType.canBeCut) or props:has("Bush")) then
            return nil
        end
        category, detail = ObjectKinds.BUSH, "low"
    else
        category, detail = ObjectKinds.named(name, group, props:get("container"), props:has("IsTrashCan"))
        if category == nil then
            category, detail = flagged(props, sprite, name)
            if category == nil then
                return nil
            end
        end
    end
    if category == ObjectKinds.POLE then
        -- A barber's pole hangs on a wall (as vanilla reads MoveType and IsHigh, ISMoveableSpriteProps); a stop sign a car
        -- knocked down lies on the ground.
        if props:get("MoveType") == "WallObject" or props:has("IsHigh") then
            return nil
        elseif ObjectKinds.debris(sprite:getName()) then
            category, detail = ObjectKinds.LITTER, nil
        end
    end
    local extent = nil
    if category == ObjectKinds.ROCK and detail ~= "flat" then
        extent = extentOf(object, sprite)
    end
    return category, props:get("Facing"), detail, extent
end

---The furniture category of anything on a square, from its tile properties (ObjectKinds), and which way it faces
---(N, S, E, W or nil), or nil. Items lying on the floor (IsoWorldInventoryObject) are small and never count
---(spec v3). CustomName names most furniture, so the other properties are read only when it tells nothing. 42.21's
---PropertyContainer reads a property with get(name), nil when the tile lacks it; it has no Val (docs/game-api.md §8).
local function furnitureOf(square)
    local objects = square:getObjects()
    local floor = square:getFloor()
    for i = 0, objects:size() - 1 do
        local object = objects:get(i)
        if object ~= floor and not instanceof(object, "IsoWorldInventoryObject") then
            local category, facing, detail, extent = GeometryScanner.furnitureOfObject(object)
            if category ~= nil then
                return category, facing, detail, extent
            end
        end
    end
    return nil
end

---Which part of a flight a stair square is: 0 bottom, 1 middle, 2 top. Stairs climb towards north or west (the
---top is the last square that way), so the part is how many squares of the same flight lie beyond it, counted down
---from 2. A flight running the other way next to it does not count.
local function stairPiece(square, north)
    local cell = getCell()
    local x, y, z = square:getX(), square:getY(), square:getZ()
    local beyond = 0
    for step = 1, 2 do
        local further = cell:getGridSquare(north and x or x - step, north and y - step or y, z)
        if further == nil or not (north and further:HasStairsNorth() or not north and further:HasStairsWest()) then
            break
        end
        beyond = beyond + 1
    end
    return 2 - beyond
end

local kindsFailed = false -- furniture kinds are a detail: when their properties fail, a pulse still shows blocks

---@return string|nil kind, table|nil info { category, facing } for furniture, { stairs, piece } for stairs
local function classifyObject(square)
    if square:getVehicleContainer() ~= nil then
        return GeometryScanner.VEHICLE
    end
    if square:HasTree() then
        return GeometryScanner.TREE
    end
    if square:HasStairs() then
        local north = square:HasStairsNorth()
        return GeometryScanner.STAIRS, { stairs = north and "north" or "west", piece = stairPiece(square, north) }
    end
    -- Furniture is read on every square, not only blocking ones: many chairs, benches, toilets, sinks, bins and
    -- shelves do not block (their tiles lack solidtrans, media/newtiledefinitions.tiles.txt).
    if not kindsFailed then
        local ok, category, facing, detail, extent = pcall(furnitureOf, square)
        if not ok then
            kindsFailed = true
            Log.warn("reading furniture kinds failed; objects are plain blocks from now on: " .. tostring(category))
        elseif category ~= nil then
            return GeometryScanner.OBJECT, { category = category, facing = facing, detail = detail, extent = extent }
        end
    end
    if square:isSolid() or square:isSolidTrans() then
        return GeometryScanner.OBJECT
    end
    return nil
end

---What kind of character a moving object is (ZOMBIE, ANIMAL, PERSON), or nil for anything else.
---IsoAnimal is an IsoPlayer, so it is checked first.
function GeometryScanner.characterKind(object)
    if instanceof(object, "IsoZombie") then
        return GeometryScanner.ZOMBIE
    elseif instanceof(object, "IsoAnimal") then
        return GeometryScanner.ANIMAL
    elseif instanceof(object, "IsoPlayer") then
        return GeometryScanner.PERSON
    end
    return nil
end

-- Exposed for unit tests only.
GeometryScanner._classifyEdge = classifyEdge

---@param player IsoGameCharacter|nil the scanning player, who is never a shape of their own scan, nor is anyone sitting
---  in the car they sit in: it goes with them, its passengers too (PlayerAvatar draws them, design D15)
---@return table grid adapter over the live game world
function GeometryScanner.gameGrid(player)
    local cell = getCell()
    local seated = player ~= nil and player:getVehicle() or nil
    local function eachCharacter(square, fn)
        local moving = square:getMovingObjects()
        for i = 0, moving:size() - 1 do
            local object = moving:get(i)
            local kind = GeometryScanner.characterKind(object)
            if kind ~= nil and object ~= player and not object:isDead()
                and (seated == nil or object:getVehicle() ~= seated) then
                fn(object:getX(), object:getY(), object:getZ(), object, kind)
            end
        end
    end
    return {
        square = function(x, y, z)
            return cell:getGridSquare(x, y, z)
        end,
        edge = classifyEdge,
        object = classifyObject,
        characters = eachCharacter,
    }
end

return GeometryScanner
