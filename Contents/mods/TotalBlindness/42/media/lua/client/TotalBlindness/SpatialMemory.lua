---Builds a blind character's spatial memory (MemoryMap; spec v2 §28–38) from what they do:
---  * every echolocation pulse strengthens the structure it reached: walls, doors, windows, fences, furniture by
---    kind, trees and stairs, and roads close by. Nearer things count more; automatic pulses count less.
---    Where the wave passed through a remembered wall or object that is no longer there, memory weakens.
---  * every square walked on strengthens the route through it, and the road if it is one.
---Memory lives in the character's modData, so it is saved and loaded with the character. It is loaded the first
---time the character is blind, so sighted characters carry none. It is per floor.
local Config = require("TotalBlindness/Config")
local Log = require("TotalBlindness/Log")
local Settings = require("TotalBlindness/Settings")
local BlindnessManager = require("TotalBlindness/BlindnessManager")
local GeometryScanner = require("TotalBlindness/GeometryScanner")
local ObjectKinds = require("TotalBlindness/ObjectKinds")
local MemoryMap = require("TotalBlindness/MemoryMap")

local SpatialMemory = {}

local MOD_DATA_KEY = "TotalBlindnessMemory"

local EDGE_KINDS = {
    [GeometryScanner.WALL] = "wall",
    [GeometryScanner.DOOR] = "door",
    [GeometryScanner.WINDOW] = "window",
    [GeometryScanner.FENCE] = "fence",
}
local OBJECT_KINDS = {
    [GeometryScanner.OBJECT] = "object",
    [GeometryScanner.TREE] = "tree",
    [GeometryScanner.STAIRS] = "stairs",
}

local maps = {}       -- playerIndex -> MemoryMap
local lastSquare = {} -- playerIndex -> { x, y, z } of the last square learned from walking
local changed = {}    -- playerIndex -> true when memory changed since it was last sent to the server
local failed = false

---Guards one learning step; the first failure is logged and switches learning off, memory stays drawn.
local function guarded(what, fn, ...)
    if failed then
        return
    end
    local ok, err = pcall(fn, ...)
    if not ok then
        failed = true
        Log.error("spatial memory (" .. what .. ") failed; learning is switched off: " .. tostring(err))
    end
end

---A road: asphalt or gravel street tiles (vanilla names them blends_street_*, ISShovelGroundCursor.lua:109),
---or the map's road zone ("Nav").
local function isRoad(square)
    local floor = square:getFloor()
    local sprite = floor and floor:getSprite()
    local name = sprite and sprite:getName()
    if name ~= nil and string.sub(name, 1, 13) == "blends_street" then
        return true
    end
    local zone = square:getZone()
    return zone ~= nil and zone:getType() == "Nav"
end

---The player's memory, loaded from (or started in) their modData.
---@param player IsoPlayer
---@return table MemoryMap
function SpatialMemory.load(playerIndex, player)
    local modData = player:getModData()
    local data = modData[MOD_DATA_KEY]
    if type(data) ~= "table" or data.version ~= MemoryMap.VERSION then
        if data ~= nil then
            Log.warn("spatial memory of player " .. tostring(playerIndex) .. " has an unknown format and starts empty")
        end
        data = {}
        modData[MOD_DATA_KEY] = data
    end
    local map = MemoryMap.new(data)
    maps[playerIndex] = map
    lastSquare[playerIndex] = nil
    Log.info("spatial memory for player " .. tostring(playerIndex) .. ": " .. tostring(map:count()) .. " entries")
    return map
end

---@return table|nil the player's MemoryMap
function SpatialMemory.map(playerIndex)
    return maps[playerIndex]
end

---Forgets the loaded map (the next player object at this index loads its own).
function SpatialMemory.reset(playerIndex)
    maps[playerIndex] = nil
    lastSquare[playerIndex] = nil
end

local function edgeOf(shape)
    -- An east-west edge (y1 == y2) is the north side of square (x1, y1); a north-south one the west side.
    return math.min(shape.x1, shape.x2), math.min(shape.y1, shape.y2), shape.x1 == shape.x2
end

-- Numeric keys for this pulse's sets (map coordinates stay far below 2^17): no strings per square.
local function squareKey(x, y)
    return x * 131072 + y
end

local function edgeKey(x, y, vertical)
    return squareKey(x, y) * 2 + (vertical and 1 or 0)
end

local function learnPulse(map, snapshot, reached, automatic)
    local settings = Config.memory
    local radius = math.max(1, snapshot.radius)
    local learnRadius = settings.learnRadius
    local gainScale = (automatic and settings.automaticFactor or 1) * Settings.get("MemoryLearningRate")
    if gainScale <= 0 then
        return -- rate 0: memory is switched off, so it is neither taught nor corrected
    end
    local z = math.floor(snapshot.z)
    local seenEdges, seenObjects = {}, {}
    local shapes = snapshot.shapes
    for i = 1, #shapes do
        local shape = shapes[i]
        if shape.dist > learnRadius then
            break -- shapes are nearest first
        end
        local gain = settings.scanGain * gainScale * (1 - settings.distanceWeight * math.min(1, shape.dist / radius))
        local edgeKind = EDGE_KINDS[shape.kind]
        if edgeKind ~= nil then
            local x, y, vertical = edgeOf(shape)
            map:observeEdge(x, y, z, vertical, edgeKind, gain)
            seenEdges[edgeKey(x, y, vertical)] = true
        elseif OBJECT_KINDS[shape.kind] ~= nil and shape.category ~= ObjectKinds.LITTER then
            -- Trash on the ground is no landmark (design D16): not remembered, and what memory kept there fades.
            map:observeObject(shape.x, shape.y, z, MemoryMap.objectKindFor(OBJECT_KINDS[shape.kind], shape.category,
                shape.facing, shape.stairs, shape.piece), gain)
            seenObjects[squareKey(shape.x, shape.y)] = true
        elseif shape.kind == GeometryScanner.VEHICLE then
            seenObjects[squareKey(shape.x, shape.y)] = true -- a car hides what stands under it: no verdict
        end
    end
    -- The wave went through these squares: remembered structure it did not meet there is gone or moved.
    local roadRadius = settings.roadScanRadius
    -- Squares come in flood order, not strictly by distance, so far ones are skipped rather than ending the
    -- loop. Beyond learnRadius - 1 this pulse taught nothing (its shapes stop at learnRadius): no verdict there.
    local contradiction = settings.contradiction
    local snapX, snapY = math.floor(snapshot.x), math.floor(snapshot.y)
    for i = 1, #reached do
        local square = reached[i]
        if square.dist <= learnRadius - 1 then
            local x, y = square.x, square.y
            -- Each square owns its north and west edges; the wave also passed its east and south sides.
            if not seenEdges[edgeKey(x, y, false)] then
                map:contradictEdge(x, y, z, false, contradiction)
            end
            if not seenEdges[edgeKey(x, y, true)] then
                map:contradictEdge(x, y, z, true, contradiction)
            end
            if not seenEdges[edgeKey(x, y + 1, false)] then
                map:contradictEdge(x, y + 1, z, false, contradiction)
            end
            if not seenEdges[edgeKey(x + 1, y, true)] then
                map:contradictEdge(x + 1, y, z, true, contradiction)
            end
            if not seenObjects[squareKey(x, y)] and (x ~= snapX or y ~= snapY) then
                map:contradictObject(x, y, z, contradiction)
            end
            if square.dist <= roadRadius and isRoad(square.square) then
                map:observeSquare(MemoryMap.ROADS, x, y, z, settings.scanGain * gainScale * 0.5)
            end
        end
    end
end

---Events.EveryTenMinutes (game time), away from pulses so it never causes a hitch:
---  * keeps each memory within Config.memory.maxEntries (pruning sorts the whole memory);
---  * multiplayer: the character's modData lives on the server, so a client sends its memory there when it
---    changed (IsoObject.transmitModData, as vanilla does for players in ISWidgetTitleHeader.lua:519).
---    Single player saves it with the character anyway.
function SpatialMemory.everyTenMinutes()
    for playerIndex = 0, 3 do
        local map = maps[playerIndex]
        local player = getSpecificPlayer(playerIndex)
        if map ~= nil and player ~= nil then
            local forgotten = map:prune(Config.memory.maxEntries)
            if forgotten > 0 then
                changed[playerIndex] = true
                Log.debug("spatial memory full: forgot the " .. tostring(forgotten) .. " least familiar entries")
            end
            if isClient() and changed[playerIndex] then
                changed[playerIndex] = nil
                player:transmitModData()
            end
        end
    end
end

---Events.EveryDays: forgetting (sandbox MemoryDecayPerDay; 0, the default, never forgets; spec v2 §70).
function SpatialMemory.everyDay()
    local decay = Settings.get("MemoryDecayPerDay")
    if decay <= 0 then
        return
    end
    for playerIndex = 0, 3 do
        local map = maps[playerIndex]
        if map ~= nil then
            local forgotten = map:decay(1 - math.min(1, decay))
            changed[playerIndex] = true
            Log.debug("spatial memory of player " .. tostring(playerIndex) .. " faded; " .. tostring(forgotten)
                .. " entries forgotten")
        end
    end
end

---After a pulse (EcholocationController): learns what the wave reached.
---@param snapshot table from EcholocationScan.capture
---@param reached table the squares the wave reached ({ x, y, z, square, dist })
function SpatialMemory.learnFromPulse(player, snapshot, reached, automatic)
    local playerIndex = player:getPlayerNum()
    local map = maps[playerIndex]
    if map ~= nil then
        guarded("pulse", learnPulse, map, snapshot, reached or {}, automatic)
        changed[playerIndex] = true
    end
end

local function learnStep(map, player, playerIndex)
    local x, y, z = math.floor(player:getX()), math.floor(player:getY()), math.floor(player:getZ())
    local last = lastSquare[playerIndex]
    if last ~= nil and last[1] == x and last[2] == y and last[3] == z then
        return
    end
    lastSquare[playerIndex] = { x, y, z }
    local gain = Config.memory.walkGain * Settings.get("MemoryLearningRate")
    if gain <= 0 then
        return
    end
    changed[playerIndex] = true
    map:observeSquare(MemoryMap.ROUTES, x, y, z, gain)
    local square = player:getCurrentSquare()
    if square ~= nil and isRoad(square) then
        map:observeSquare(MemoryMap.ROADS, x, y, z, gain)
    end
end

---OnPlayerUpdate: loads a blind character's memory, then learns every square they step on while on foot.
---@param player IsoPlayer
function SpatialMemory.update(player)
    if not BlindnessManager.isActive(player) then
        return
    end
    local playerIndex = player:getPlayerNum()
    local map = maps[playerIndex] or SpatialMemory.load(playerIndex, player)
    if player:getVehicle() == nil then
        guarded("walking", learnStep, map, player, playerIndex)
    end
end

return SpatialMemory
