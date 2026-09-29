---Captures one echolocation snapshot (spec v2 §9, §64): what a pulse from the player reaches, at this moment.
---The world keeps running; a snapshot is never updated afterwards (§10, §65). Structure comes from
---GeometryScanner, so walls and closed doors hide what is behind them.
local GeometryScanner = require("TotalBlindness/GeometryScanner")
local VehicleShape = require("TotalBlindness/VehicleShape")

local EcholocationScan = {}

local MAX_ENTITIES = 12  -- frozen characters shown per snapshot, nearest first
local MAX_TILES = 2000   -- sprites kept for the tile-snapshot picture

local CHARACTER_KINDS = {
    [GeometryScanner.ZOMBIE] = true,
    [GeometryScanner.ANIMAL] = true,
    [GeometryScanner.PERSON] = true,
}

local function nearestFirst(a, b)
    return a.dist < b.dist
end

---Sprites standing on the reached squares, nearest first. The flood fill reaches squares in steps, not in
---straight-line distance, so they are sorted first: the picture then grows as a circle, and the cap keeps
---the nearest sprites.
local function collectTiles(squares)
    table.sort(squares, nearestFirst)
    local tiles = {}
    for i = 1, #squares do
        local reached = squares[i]
        local objects = reached.square:getObjects()
        for j = 0, objects:size() - 1 do
            local sprite = objects:get(j):getSprite()
            if sprite ~= nil then
                tiles[#tiles + 1] = { sprite = sprite, x = reached.x, y = reached.y, z = reached.z, dist = reached.dist }
                if #tiles >= MAX_TILES then
                    return tiles
                end
            end
        end
    end
    return tiles
end

---Vehicles standing on the reached squares, as footprints taken now (a tile snapshot shows only sprites, and
---vehicles are 3D models). Each once, however many squares it covers.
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
---@param withTiles boolean also capture tile sprites (tile-snapshot picture)
---@param now number ms timestamp
---@param automatic boolean
---@return table snapshot { time, x, y, z, radius, farthest, shapes, entities, tiles, vehicles, automatic },
---  table the squares the wave reached ({ x, y, z, square, dist }; for SpatialMemory, not kept)
function EcholocationScan.capture(player, radius, withTiles, now, automatic)
    local x, y, z = player:getX(), player:getY(), player:getZ()
    local shapes, farthest, squares = GeometryScanner.scan(GeometryScanner.gameGrid(player), x, y, z, radius,
        { objects = true, characters = true, squares = true })
    squares = squares or {}
    local entities = {}
    for i = 1, #shapes do
        local shape = shapes[i]
        if CHARACTER_KINDS[shape.kind] and shape.object ~= nil then
            entities[#entities + 1] = {
                kind = shape.kind,
                object = shape.object,
                x = shape.x,
                y = shape.y,
                z = shape.z,
                dir = shape.object:getDir(),
                dist = shape.dist,
            }
            if #entities >= MAX_ENTITIES then
                break
            end
        end
    end
    local snapshot = {
        time = now,
        x = x,
        y = y,
        z = z,
        radius = radius,
        farthest = farthest,
        shapes = shapes,
        entities = entities,
        tiles = withTiles and collectTiles(squares) or nil,
        vehicles = withTiles and collectVehicles(squares, x, y) or nil,
        automatic = automatic,
    }
    return snapshot, squares
end

return EcholocationScan
