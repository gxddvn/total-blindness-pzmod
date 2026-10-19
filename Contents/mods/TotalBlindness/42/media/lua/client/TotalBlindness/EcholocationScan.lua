---Captures one echolocation snapshot (spec v3): what a pulse from the player detects at this moment, as data and
---never as a picture. Structure comes from GeometryScanner, so walls and closed doors hide what is behind them;
---characters are kept with their pose, facing and size, vehicles as footprints. EchoShapes turns a snapshot into
---the abstract shapes the player sees. The world keeps running; a snapshot is never updated afterwards (§10, §65).
local Log = require("TotalBlindness/Log")
local GeometryScanner = require("TotalBlindness/GeometryScanner")
local VehicleShape = require("TotalBlindness/VehicleShape")
local EchoShapes = require("TotalBlindness/EchoShapes")

local EcholocationScan = {}

local MAX_ENTITIES = 12  -- characters kept per snapshot, nearest first

local CHARACTER_KINDS = {
    [GeometryScanner.ZOMBIE] = true,
    [GeometryScanner.ANIMAL] = true,
    [GeometryScanner.PERSON] = true,
}

---How a character stood at the pulse, for its silhouette (EchoPainter).
local function poseOf(object, kind)
    if kind == GeometryScanner.ZOMBIE then
        if object:isCrawling() then
            return EchoShapes.CRAWL
        elseif object:isAttacking() then
            return EchoShapes.ATTACK
        end
        return EchoShapes.WALK
    elseif kind == GeometryScanner.PERSON then
        if object:isSitOnGround() or object:isSittingOnFurniture() then
            return EchoShapes.SIT
        end
        return object:isPlayerMoving() and EchoShapes.WALK or EchoShapes.STAND
    end
    return EchoShapes.STAND
end

local poseFailed = false

---A character's record as a pulse or a heard sound catches it: where it was and how it faced, stood and measured
---(EchoShapes.figure draws from it). The object stays for the sandbox option that lets silhouettes follow the living
---character (FreezeMovingEntities off).
---@param kind string GeometryScanner.ZOMBIE, ANIMAL or PERSON
---@return table { kind, object, x, y, z, dist, fx, fy, pose, height }
function EcholocationScan.character(object, kind, x, y, z, dist)
    local dir = object:getDir()
    local entity = { kind = kind, object = object, x = x, y = y, z = z, dist = dist,
        fx = dir and dir:dx() or 0, fy = dir and dir:dy() or 1, pose = EchoShapes.STAND, height = nil }
    if not poseFailed then
        local ok, err = pcall(function()
            entity.pose = poseOf(object, kind)
            if kind == GeometryScanner.ANIMAL then
                entity.height = EchoShapes.animalHeight(object:getAnimalType(), object:isBaby())
            end
        end)
        if not ok then
            poseFailed = true
            Log.warn("reading characters' poses failed; silhouettes stand from now on: " .. tostring(err))
        end
    end
    return entity
end

---Vehicles standing on the reached squares, as footprints taken now (VehicleShape). Each once, however many
---squares it covers.
local function collectVehicles(squares, px, py)
    local seen, vehicles = {}, {}
    for i = 1, #squares do
        local vehicle = squares[i].square:getVehicleContainer()
        if vehicle ~= nil and not seen[vehicle] then
            seen[vehicle] = true
            local ok, shape = pcall(VehicleShape.footprint, vehicle)
            if ok then
                shape.cx, shape.cy = vehicle:getX(), vehicle:getY()
                local dx, dy = shape.cx - px, shape.cy - py
                shape.dist = math.sqrt(dx * dx + dy * dy)
                vehicles[#vehicles + 1] = shape
            end
        end
    end
    return vehicles
end

---@param player IsoPlayer
---@param radius number tiles the pulse reaches
---@param now number ms timestamp
---@param automatic boolean
---Pure: the key of square (x, y) in a snapshot's `reached` set.
function EcholocationScan.reachedKey(x, y)
    return x * 131072 + y
end

---@return table snapshot { time, x, y, z, radius, farthest, shapes, entities, vehicles, automatic, reached },
---  table the squares the wave reached ({ x, y, z, square, dist }; for SpatialMemory, not kept). The snapshot keeps
---  only their keys (reached, EcholocationScan.reachedKey): the front is drawn only where the wave went.
function EcholocationScan.capture(player, radius, now, automatic)
    local x, y, z = player:getX(), player:getY(), player:getZ()
    local shapes, farthest, squares = GeometryScanner.scan(GeometryScanner.gameGrid(player), x, y, z, radius,
        { objects = true, characters = true, squares = true })
    squares = squares or {}
    local entities = {}
    for i = 1, #shapes do
        local shape = shapes[i]
        if CHARACTER_KINDS[shape.kind] and shape.object ~= nil then
            entities[#entities + 1] = EcholocationScan.character(shape.object, shape.kind, shape.x, shape.y, shape.z,
                shape.dist)
            if #entities >= MAX_ENTITIES then
                break
            end
        end
    end
    local reached = {}
    for i = 1, #squares do
        reached[EcholocationScan.reachedKey(squares[i].x, squares[i].y)] = true
    end
    local snapshot = {
        reached = reached,
        time = now,
        x = x,
        y = y,
        z = z,
        radius = radius,
        farthest = farthest,
        shapes = shapes,
        entities = entities,
        vehicles = collectVehicles(squares, x, y),
        automatic = automatic,
    }
    return snapshot, squares
end

return EcholocationScan
