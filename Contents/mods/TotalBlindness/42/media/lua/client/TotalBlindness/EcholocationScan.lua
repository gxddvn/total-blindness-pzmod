---Captures one echolocation snapshot (spec v2 §9, §64): what a pulse from the player reaches, at this moment.
---The world keeps running; a snapshot is never updated afterwards (§10, §65). Structure comes from
---GeometryScanner, so walls and closed doors hide what is behind them.
local GeometryScanner = require("TotalBlindness/GeometryScanner")

local EcholocationScan = {}

local MAX_ENTITIES = 12  -- frozen characters shown per snapshot, nearest first
local MAX_TILES = 2000   -- sprites kept for the tile-snapshot picture

---Sprites standing on the reached squares, nearest first (the order the wave reached them).
local function collectTiles(squares)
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

---@param player IsoPlayer
---@param radius number tiles the pulse reaches
---@param withTiles boolean also capture tile sprites (tile-snapshot picture)
---@param now number ms timestamp
---@param automatic boolean
---@return table snapshot { time, x, y, z, radius, farthest, shapes, entities, tiles, automatic }
function EcholocationScan.capture(player, radius, withTiles, now, automatic)
    local x, y, z = player:getX(), player:getY(), player:getZ()
    local shapes, farthest, squares = GeometryScanner.scan(GeometryScanner.gameGrid(), x, y, z, radius,
        { objects = true, zombies = true, squares = withTiles })
    local entities = {}
    for i = 1, #shapes do
        local shape = shapes[i]
        if shape.kind == GeometryScanner.ZOMBIE and shape.object ~= nil then
            entities[#entities + 1] = {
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
    return {
        time = now,
        x = x,
        y = y,
        z = z,
        radius = radius,
        farthest = farthest,
        shapes = shapes,
        entities = entities,
        tiles = withTiles and collectTiles(squares) or nil,
        automatic = automatic,
    }
end

return EcholocationScan
