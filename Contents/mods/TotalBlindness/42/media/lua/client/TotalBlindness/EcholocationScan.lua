---Captures one echolocation snapshot (spec v3): what a pulse detects at this moment, as data and never as a picture;
---the pulse is the player's click, or a sound they made (design D9). Structure comes from GeometryScanner, so walls and
---closed doors hide what is behind them;
---characters are kept with their pose, facing and size, vehicles as footprints. EchoShapes turns a snapshot into
---the abstract shapes the player sees. The world keeps running; a snapshot is never updated afterwards (§10, §65).
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local GeometryScanner = require("TotalBlindness/GeometryScanner")
local VehicleShape = require("TotalBlindness/VehicleShape")
local EchoShapes = require("TotalBlindness/EchoShapes")
local EchoFloor = require("TotalBlindness/EchoFloor")

local EcholocationScan = {}

local MAX_ENTITIES = 12  -- characters kept per snapshot, nearest first

local CHARACTER_KINDS = {
    [GeometryScanner.ZOMBIE] = true,
    [GeometryScanner.ANIMAL] = true,
    [GeometryScanner.PERSON] = true,
}

local frontFailed = false
local stateFailed = false
local staggerState, fallState -- the engine's states for reeling and going down, singletons: read once

---Tests only: forget that reading a side or a state failed, and the states read.
function EcholocationScan._resetFailures()
    frontFailed, stateFailed = false, false
    staggerState, fallState = nil, nil
end

local function fallenOnFront(object)
    return object:isFallOnFront()
end

-- Lying on the floor (knocked down, or lying still like the dead): on its back or front. isOnFloor has a vanilla Lua
-- caller (XpUpdate.lua); isFallOnFront only the bytecode (IsoGameCharacter), so it is read in pcall, and when it
-- cannot be, everyone lies on their back.
local function lying(object)
    if frontFailed then
        return EchoShapes.LIE_BACK
    end
    local ok, front = pcall(fallenOnFront, object)
    if not ok then
        frontFailed = true
        Log.warn("reading which side a character lies on failed; they are drawn on their back: " .. tostring(front))
        return EchoShapes.LIE_BACK
    end
    return front and EchoShapes.LIE_FRONT or EchoShapes.LIE_BACK
end

local function reactionOf(object)
    local state = object:getCurrentState()
    if state == nil then
        return nil
    end
    if staggerState == nil then
        staggerState, fallState = StaggerBackState.instance(), ZombieFallDownState.instance()
    end
    if state == staggerState then
        return EchoShapes.STAGGER
    elseif state == fallState then
        return EchoShapes.FALL
    end
    return nil
end

---A zombie reeling back from a blow (EchoShapes.STAGGER) or going down (FALL), else nil (design D15). The engine runs
---a zombie's action states as states of its own: staggerback (and its knocked-down and vehicle forms) is
---StaggerBackState, falldown and knockeddown-* are ZombieFallDownState (IsoZombie.initializeStates [bytecode]); both are
---exposed to Lua, and vanilla compares states the same way (getCurrentState() == ZombieOnGroundState.instance(),
---Tutorial/Steps.lua). Read in pcall all the same: when it cannot be, no one reels or falls.
function EcholocationScan.reaction(object)
    if stateFailed then
        return nil
    end
    local ok, reaction = pcall(reactionOf, object)
    if not ok then
        stateFailed = true
        Log.warn("reading whether a zombie reels or falls failed; they are drawn as before: " .. tostring(reaction))
        return nil
    end
    return reaction
end

---How a character stood (or lay) at the pulse, for its silhouette (EchoPainter).
local function poseOf(object, kind)
    if kind == GeometryScanner.ZOMBIE then
        if object:isCrawling() then
            return EchoShapes.CRAWL
        elseif object:isOnFloor() then
            return lying(object)
        end
        local reaction = EcholocationScan.reaction(object)
        if reaction ~= nil then
            return reaction
        elseif object:isAttacking() then
            return EchoShapes.ATTACK
        end
        return EchoShapes.WALK
    elseif kind == GeometryScanner.PERSON then
        if object:getVehicle() ~= nil then
            return EchoShapes.SIT -- in a car (design D15)
        elseif object:isOnFloor() then
            return lying(object)
        elseif object:isSitOnGround() or object:isSittingOnFurniture() then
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
---squares it covers; not `own`, the one the player sits in: it goes with them (PlayerAvatar draws it, design D15).
local function collectVehicles(squares, px, py, own)
    local seen, vehicles = {}, {}
    if own ~= nil then
        seen[own] = true
    end
    for i = 1, #squares do
        local vehicle = squares[i].square:getVehicleContainer()
        if vehicle ~= nil and not seen[vehicle] then
            seen[vehicle] = true
            local ok, shape = pcall(VehicleShape.footprint, vehicle)
            if ok then
                shape.vehicle = vehicle -- so a car the player gets into can be left out (EcholocationRenderer)
                shape.cx, shape.cy = vehicle:getX(), vehicle:getY()
                local dx, dy = shape.cx - px, shape.cy - py
                shape.dist = math.sqrt(dx * dx + dy * dy)
                vehicles[#vehicles + 1] = shape
            end
        end
    end
    return vehicles
end

---Pure: the key of square (x, y) in a snapshot's `reached` set.
function EcholocationScan.reachedKey(x, y)
    return x * 131072 + y
end

---A pulse sent from (x, y, z), the player's position unless given (a sound the player made sends one from where it
---was made, OwnSounds; a zombie reeling or falling, ZombieReactions). The player is who perceives it: walls on the
---camera's side of them are cut low.
---@param player IsoPlayer
---@param radius number tiles the pulse reaches
---@param now number ms timestamp
---@param automatic boolean
---@param source any|nil the character that made the sound: always caught, even one already dead as it falls (the scan
---  leaves the dead out)
---@return table snapshot { time, x, y, z, viewX, viewY, radius, farthest, shapes, entities, vehicles, automatic,
---  reached, floor, objects }, table the squares the wave reached ({ x, y, z, square, dist }; for SpatialMemory, not
---  kept). The snapshot keeps only their keys (reached, EcholocationScan.reachedKey), so the front is drawn only where
---  the wave went, and the floor's quads (EchoFloor); objects is the set of characters it caught.
function EcholocationScan.capture(player, radius, now, automatic, x, y, z, source)
    local viewX, viewY = player:getX(), player:getY()
    x, y, z = x or viewX, y or viewY, z or player:getZ()
    local shapes, farthest, squares = GeometryScanner.scan(GeometryScanner.gameGrid(player), x, y, z, radius,
        { objects = true, characters = true, squares = true })
    squares = squares or {}
    local entities, objects = {}, {}
    if source ~= nil then
        local kind = GeometryScanner.characterKind(source)
        if kind ~= nil then
            entities[1] = EcholocationScan.character(source, kind, source:getX(), source:getY(), source:getZ(), 0)
            objects[source] = true
        end
    end
    for i = 1, #shapes do
        local shape = shapes[i]
        if CHARACTER_KINDS[shape.kind] and shape.object ~= nil and not objects[shape.object] then
            entities[#entities + 1] = EcholocationScan.character(shape.object, shape.kind, shape.x, shape.y, shape.z,
                shape.dist)
            objects[shape.object] = true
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
        floor = EchoFloor.build(squares, Config.echo.maxFloorQuads),
        objects = objects,
        time = now,
        x = x,
        y = y,
        z = z,
        viewX = viewX,
        viewY = viewY,
        radius = radius,
        farthest = farthest,
        shapes = shapes,
        entities = entities,
        vehicles = collectVehicles(squares, x, y, player:getVehicle()),
        automatic = automatic,
    }
    return snapshot, squares
end

return EcholocationScan
